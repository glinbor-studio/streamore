import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/features/catalog/domain/copies.dart';
import 'package:streamora/features/catalog/domain/media.dart';
import 'package:streamora/features/catalog/domain/programme_reminder.dart';
import 'package:streamora/features/catalog/presentation/catalog_providers.dart';
import 'package:streamora/features/catalog/presentation/channel_prefs.dart';
import 'package:streamora/features/catalog/presentation/playback_targets.dart';
import 'package:streamora/features/catalog/presentation/programme_reminders.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/layout.dart';

/// Announces programme reminders while the app is open and opens the
/// channel of a tapped notice.
///
/// It wraps the home shell, which stays alive under the player, so a
/// notice also shows over a video.
class ProgrammeReminderHost extends ConsumerStatefulWidget {
  /// Wraps [child].
  const new({required this.child, super.key});

  /// The home shell.
  final Widget child;

  @override
  ConsumerState<ProgrammeReminderHost> createState() =>
      _ProgrammeReminderHostState();
}

class _ProgrammeReminderHostState extends ConsumerState<ProgrammeReminderHost> {
  late final ProgrammeReminderAlarms _alarms;
  late final AppLifecycleListener _lifecycle;
  Timer? _next;

  /// Reminder ids whose channel is being opened right now. A cold
  /// start can deliver the same tap twice (the opened event and
  /// takeOpened), and two players would fight for the one stream
  /// connection the account allows: both stay black.
  final Set<String> _opening = {};

  @override
  void initState() {
    super.initState();
    _alarms = ref.read(programmeReminderAlarmsProvider)
      ..listenOpened((id) => unawaited(_open(id)));
    _lifecycle = AppLifecycleListener(onResume: () => unawaited(_announce()));
    unawaited(_start());
  }

  @override
  void dispose() {
    _next?.cancel();
    _lifecycle.dispose();
    _alarms.listenOpened(null);
    super.dispose();
  }

  Future<void> _start() async {
    // The tap that started the app goes first: opening its channel
    // must not wait behind the in-app announcement, and that same
    // reminder must not be announced again under the player.
    final opened = await _alarms.takeOpened();
    if (!mounted) return;
    if (opened != null) {
      await _open(opened);
      if (!mounted) return;
    } else {
      await _announce();
      if (!mounted) return;
    }
    // Loaded before this widget listened, when signing in again.
    _schedule(ref.read(programmeRemindersProvider).value ?? const []);
    await ref.read(programmeRemindersProvider.notifier).resync();
  }

  /// Waits for the soonest reminder.
  void _schedule(List<ProgrammeReminder> reminders) {
    _next?.cancel();
    _next = null;
    DateTime? soonest;
    for (final reminder in reminders) {
      if (soonest == null || reminder.notifyAt.isBefore(soonest)) {
        soonest = reminder.notifyAt;
      }
    }
    if (soonest == null) return;
    final wait = soonest.difference(DateTime.now());
    _next = Timer(
      wait.isNegative ? Duration.zero : wait,
      () => unawaited(_announce()),
    );
  }

  /// In the background the system notification does the job, where there
  /// is one; coming back to the app catches up.
  bool get _canAnnounce {
    if (!_alarms.worksInBackground) return true;
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    return lifecycle == null || lifecycle == AppLifecycleState.resumed;
  }

  Future<void> _announce() async {
    if (!mounted || !_canAnnounce) return;
    final now = DateTime.now();
    final due = await ref
        .read(programmeRemindersProvider.notifier)
        .takeDue(now);
    if (!mounted || due.isEmpty) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final wide = MediaQuery.sizeOf(context).width >= desktopBreakpoint;
    for (final reminder in due) {
      messenger?.showSnackBar(
        SnackBar(
          key: Key('reminder-notice-${reminder.id}'),
          // On a wide screen a full-width bar would look stretched.
          behavior: SnackBarBehavior.floating,
          width: wide ? 520 : null,
          showCloseIcon: true,
          content: _Notice(reminder: reminder, now: now),
          duration: const Duration(seconds: 12),
          persist: false,
          action: SnackBarAction(
            label: 'Ver canal',
            onPressed: () => unawaited(_open(reminder.id)),
          ),
        ),
      );
    }
  }

  Future<void> _open(String id) async {
    if (!_opening.add(id)) return;
    try {
      await _openOnce(id);
    } finally {
      _opening.remove(id);
    }
  }

  Future<void> _openOnce(String id) async {
    final target = parseReminderId(id);
    if (target == null) return;
    // The notification may be from an account that is no longer active.
    if (target.accountKey != ref.read(hiddenLiveCategoriesAccountKeyProvider)) {
      return;
    }
    LiveChannel? channel;
    var channels = const <LiveChannel>[];
    try {
      channels = await ref.read(liveChannelsProvider.future);
    } on Object {
      // Reported below, like a channel that is gone.
    }
    for (final candidate in channels) {
      if (candidate.id == target.channelId) channel = candidate;
    }
    if (!mounted) return;
    if (channel == null) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('No se pudo abrir el canal.')),
      );
      return;
    }
    // Channel preferences land after the channels on a cold start.
    // Wait for them: without the remembered copy this path played
    // the stored copy blind, while entering from Live plays the
    // copy that last worked, and a dead stored copy left the
    // player black even though the channel itself was fine.
    var rememberedCopyIds = const <int, int>{};
    try {
      rememberedCopyIds = Map.of(
        (await ref.read(channelPrefsProvider.future)).rememberedCopyIds(),
      );
    } on Object {
      // No preferences: the best copy stands in, as in Live.
    }
    if (!mounted) return;
    // Leave the current player first, and let it finish closing, so two
    // of them never overlap.
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.popUntil((route) => route.isFirst);
      await Future<void>.delayed(const Duration(milliseconds: 500));
      if (!mounted) return;
    }
    // Let the home finish its first frames before the player is
    // created on top of it: on a cold start the shell, the guide
    // and the catalog refresh are all landing at once.
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    _watch(channel, channels, rememberedCopyIds);
  }

  void _watch(
    LiveChannel channel,
    List<LiveChannel> channels,
    Map<int, int> rememberedCopyIds,
  ) {
    // Grouped once by the provider while Live is alive underneath;
    // regrouping every channel here would land on the main thread
    // in the middle of the cold start.
    final groups =
        ref.read(liveGroupsProvider).value ??
        groupChannelCopies(channels, titleOf: (c) => c.title);
    final prefs = ref.read(channelPrefsProvider.notifier);
    // The same copy a tap in Live plays: the remembered one when
    // there is one, otherwise the best. The stored copy only says
    // which channel group the reminder belongs to.
    var representative = channel;
    for (final group in groups) {
      if (!group.copies.any((copy) => copy.id == channel.id)) continue;
      representative = group.best;
      final rememberedId = rememberedCopyIds[group.best.id];
      for (final copy in group.copies) {
        if (copy.id == rememberedId) representative = copy;
      }
    }
    void markWatched(LiveChannel played) {
      final group = groups.firstWhere(
        (group) => group.copies.any((copy) => copy.id == played.id),
      );
      unawaited(
        prefs.markWatchedGroup(played.id, [
          for (final copy in group.copies) copy.id,
        ]),
      );
    }

    markWatched(representative);
    play(
      context,
      liveTarget(
        ref.read(catalogRepositoryProvider),
        representative,
        groups: groups,
        onPlayed: markWatched,
        rememberedCopyIds: rememberedCopyIds,
        onSourceConfirmed: (groupId, copyId) {
          rememberedCopyIds[groupId] = copyId;
          unawaited(prefs.rememberCopy(groupId, copyId));
        },
        onSourceForgotten: (groupId, copyId) {
          if (rememberedCopyIds[groupId] == copyId) {
            rememberedCopyIds.remove(groupId);
          }
          unawaited(prefs.forgetCopy(groupId, copyId));
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(programmeRemindersProvider, (_, next) {
      final reminders = next.value;
      if (reminders != null) _schedule(reminders);
    });
    return widget.child;
  }
}

/// Content of the notice: the programme, and when and where it is on.
class _Notice extends StatelessWidget {
  const new({required this.reminder, required this.now});

  final ProgrammeReminder reminder;
  final DateTime now;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const Icon(Icons.notifications_active, color: AppColors.accent),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              reminder.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.text,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              reminder.noticeLineAt(now),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
            ),
          ],
        ),
      ),
    ],
  );
}
