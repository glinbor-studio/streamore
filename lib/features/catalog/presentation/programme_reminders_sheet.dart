import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streamora/features/catalog/domain/epg_grid.dart';
import 'package:streamora/features/catalog/domain/programme_reminder.dart';
import 'package:streamora/features/catalog/presentation/programme_reminders.dart';
import 'package:streamora/shared/theme/app_theme.dart';
import 'package:streamora/shared/widgets/adaptive_sheet.dart';
import 'package:streamora/shared/widgets/selector_tile.dart';

/// Lists the pending reminders so any of them can be removed.
Future<void> showProgrammeRemindersSheet(BuildContext context) =>
    showAdaptiveSheet(context, builder: (_) => const _RemindersSheet());

class _RemindersSheet extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reminders =
        ref.watch(programmeRemindersProvider).value ??
        const <ProgrammeReminder>[];
    final now = clock.now();
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SelectorSheetHeader(title: 'Recordatorios'),
          if (reminders.isEmpty)
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 28),
              child: Text(
                'No tienes recordatorios pendientes.',
                style: TextStyle(color: AppColors.textMuted),
              ),
            )
          else
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                itemCount: reminders.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (_, i) => _ReminderTile(
                  reminder: reminders[i],
                  now: now,
                  autofocus: i == 0,
                  onRemove: () => unawaited(
                    ref
                        .read(programmeRemindersProvider.notifier)
                        .remove(reminders[i]),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// One reminder, drawn like a [SelectorTile] with a remove button.
class _ReminderTile extends StatelessWidget {
  const new({
    required this.reminder,
    required this.now,
    required this.autofocus,
    required this.onRemove,
  });

  final ProgrammeReminder reminder;
  final DateTime now;
  final bool autofocus;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: AppColors.surfaceHigh,
      borderRadius: BorderRadius.circular(AppRadii.medium),
      border: Border.all(color: AppColors.text.withValues(alpha: 0.08)),
    ),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
      child: Row(
        children: [
          const Icon(
            Icons.notifications_active,
            size: 20,
            color: AppColors.accent,
          ),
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
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                Text(
                  '${epgGridDayLabel(reminder.start, now)} · '
                  '${epgClock(reminder.start)} · ${reminder.channelTitle}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          Material(
            type: MaterialType.transparency,
            child: IconButton(
              key: Key('reminder-remove-${reminder.id}'),
              autofocus: autofocus,
              tooltip: 'Quitar recordatorio',
              icon: const Icon(Icons.close, size: 20),
              onPressed: onRemove,
            ),
          ),
        ],
      ),
    ),
  );
}
