import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/features/catalog/domain/epg.dart';
import 'package:streamora/features/catalog/domain/epg_grid.dart';
import 'package:streamora/features/catalog/domain/programme_reminder.dart';
import 'package:streamora/features/player/domain/playback.dart';
import 'package:streamora/features/player/presentation/player_providers.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/adaptive_sheet.dart';
import 'package:streamora/shared/widgets/selector_tile.dart';
import 'package:streamora/shared/widgets/side_panel.dart';

/// Opens the guide of the watched channel: now, next and upcoming.
///
/// Same panel as the channel list and the track picker: docked right
/// on phones, centred dialog on Windows. Rows follow the selector
/// style of the app (blue, bordered card, check on the programme
/// running now, with its progress under the description).
///
/// With [channel], picking a future programme adds its reminder, or
/// removes the one it has.
Future<void> showEpgGuide(
  BuildContext context, {
  required String channelTitle,
  required List<EpgProgramme> schedule,
  required DateTime now,
  PlaybackTarget? channel,
}) {
  // The reminder may belong to another copy of the same channel.
  final copyIds = {
    ?channel?.id,
    for (final copy in channel?.sourceCopies ?? const <PlaybackTarget>[])
      copy.id,
  };
  Widget content(BuildContext panelContext) => channel == null
      ? EpgGuidePanel(channelTitle: channelTitle, schedule: schedule, now: now)
      : Consumer(
          builder: (context, ref, _) {
            final toggle = ref.watch(reminderToggleProvider);
            return EpgGuidePanel(
              channelTitle: channelTitle,
              schedule: schedule,
              now: now,
              reminders: [
                for (final reminder in ref.watch(playerRemindersProvider))
                  if (copyIds.contains(reminder.channelId)) reminder,
              ],
              onToggleReminder: toggle == null
                  ? null
                  : (programme, existing) =>
                        toggle(context, channel, programme, existing),
            );
          },
        );
  return defaultTargetPlatform == TargetPlatform.windows
      ? showAdaptiveSheet(context, maxHeightFactor: 0.8, builder: content)
      : showSidePanel(context, builder: content);
}

/// The guide rows themselves, split out so screenshots can render the
/// panel without a live player.
class EpgGuidePanel extends StatefulWidget {
  /// Creates the panel for [channelTitle] from its [schedule] (now,
  /// next and upcoming, in start order) painted against [now].
  const new({
    required this.channelTitle,
    required this.schedule,
    required this.now,
    this.reminders = const [],
    this.onToggleReminder,
    super.key,
  });

  /// Clean name of the watched channel.
  final String channelTitle;

  /// Now, next and upcoming programmes; empty without guide data.
  final List<EpgProgramme> schedule;

  /// Instant the current programme and its progress paint against.
  final DateTime now;

  /// Pending reminders of this channel.
  final List<ProgrammeReminder> reminders;

  /// Adds the reminder of a future programme, or removes the existing one.
  /// Returns the text that says when the notice comes. Null hides the bells.
  final Future<String?> Function(
    EpgProgramme programme,
    ProgrammeReminder? existing,
  )?
  onToggleReminder;

  @override
  State<EpgGuidePanel> createState() => _EpgGuidePanelState();
}

class _EpgGuidePanelState extends State<EpgGuidePanel> {
  /// Full text of the reminder added last, on its own row.
  ({DateTime start, String text})? _added;

  ProgrammeReminder? _reminderOf(EpgProgramme programme) {
    for (final reminder in widget.reminders) {
      if (reminder.start.isAtSameMomentAs(programme.start)) return reminder;
    }
    return null;
  }

  Future<void> _toggle(
    EpgProgramme programme,
    ProgrammeReminder? existing,
  ) async {
    final text = await widget.onToggleReminder!(programme, existing);
    if (!mounted) return;
    setState(
      () => _added = text == null ? null : (start: programme.start, text: text),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Now, next and a handful of upcoming: the whole 48 hours of the
    // XMLTV guide would bury the programmes that matter tonight.
    final rows = widget.schedule.take(9).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SelectorSheetHeader(title: 'Guía · ${widget.channelTitle}'),
        Flexible(
          child: ListView.separated(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            itemCount: rows.isEmpty ? 1 : rows.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (_, i) =>
                rows.isEmpty ? _emptyRow() : _row(rows[i], i),
          ),
        ),
      ],
    );
  }

  Widget _emptyRow() => SelectorTile(
    label: 'Sin guía para este canal',
    enabled: false,
    onTap: () {},
  );

  Widget _row(EpgProgramme programme, int index) {
    final now = widget.now;
    final isCurrent = programme.isOnAt(now);
    final canRemind =
        widget.onToggleReminder != null && programme.start.isAfter(now);
    final reminder = canRemind ? _reminderOf(programme) : null;
    final added = _added;
    final notice = reminder == null
        ? null
        : added != null && added.start.isAtSameMomentAs(programme.start)
        ? added.text
        : 'Te avisaremos a las ${epgClock(reminder.notifyAt)}';
    final when = isCurrent
        ? 'Ahora · ${programme.rangeLine}'
        : index == 0 || widget.schedule[index - 1].isOnAt(now)
        ? 'Después · ${programme.rangeLine}'
        : programme.rangeLine;
    // The description rides on now and next; upcoming rows stay one
    // line each so the list keeps scanning like the other selectors.
    final description = index < 2 ? programme.description?.trim() : null;
    return SelectorTile(
      autofocus: isCurrent || index == 0,
      key: Key('epg-guide-$index'),
      label: programme.title,
      subtitle: [
        when,
        // Before the description, so a long one never hides it.
        ?notice,
        if (description != null && description.isNotEmpty) description,
      ].join('\n'),
      subtitleMaxLines: 4,
      selected: isCurrent,
      // Already on that programme: back to the video.
      onTap: isCurrent
          ? () => Navigator.of(context).maybePop()
          : canRemind
          ? () => unawaited(_toggle(programme, reminder))
          : () {},
      trailing: canRemind
          ? Icon(
              reminder == null
                  ? Icons.notifications_outlined
                  : Icons.notifications_active,
              size: 20,
              color: reminder == null ? AppColors.textMuted : AppColors.accent,
              semanticLabel: reminder == null
                  ? 'Recordar'
                  : 'Quitar recordatorio',
            )
          : null,
      footer: isCurrent
          ? LinearProgressIndicator(
              key: const Key('epg-guide-progress'),
              value: programme.progressAt(now),
              minHeight: 3,
              borderRadius: BorderRadius.circular(2),
              backgroundColor: AppColors.text.withValues(alpha: 0.12),
              valueColor: const AlwaysStoppedAnimation(AppColors.accent),
            )
          : null,
    );
  }
}
