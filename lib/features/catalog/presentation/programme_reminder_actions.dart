import 'package:material_ui/material_ui.dart';
import 'package:streamora/features/catalog/domain/epg.dart';
import 'package:streamora/features/catalog/domain/epg_grid.dart';
import 'package:streamora/features/catalog/domain/media.dart';
import 'package:streamora/features/catalog/domain/programme_reminder.dart';
import 'package:streamora/features/catalog/presentation/programme_reminders.dart';

/// Adds a reminder of [programme] in [channel], asking for the permissions
/// its notices need. Returns it with the text that says when they come.
Future<({ProgrammeReminder reminder, String message})> addProgrammeReminder(
  BuildContext context, {
  required ProgrammeRemindersNotifier notifier,
  required ProgrammeReminderAlarms alarms,
  required LiveChannel channel,
  required EpgProgramme programme,
}) async {
  final reminder = await notifier.add(channel, programme);
  final allowed = await alarms.requestPermission();
  if (alarms.worksInBackground &&
      allowed &&
      await alarms.shouldAskExact() &&
      context.mounted) {
    await _explainExactAlarms(context, alarms);
  }
  final at = reminder.notifyAt.isBefore(reminder.start)
      ? 'Te avisaremos a las ${epgClock(reminder.notifyAt)} y al empezar'
      : 'Te avisaremos al empezar, a las ${epgClock(reminder.start)}';
  return (
    reminder: reminder,
    // Say it when the notice needs the app to be open.
    message: alarms.worksInBackground && allowed
        ? at
        : '$at si tienes Streamore abierta',
  );
}

/// Explains why the exact alarm permission helps and opens its settings.
Future<void> _explainExactAlarms(
  BuildContext context,
  ProgrammeReminderAlarms alarms,
) async {
  final open = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Avisos a su hora'),
      content: const Text(
        'Para avisarte justo 5 minutos antes y al empezar, Android '
        'necesita que permitas «Alarmas y recordatorios» a Streamore. '
        'Sin ese permiso los avisos pueden llegar tarde.',
      ),
      actions: [
        TextButton(
          clipBehavior: Clip.none,
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Ahora no'),
        ),
        TextButton(
          clipBehavior: Clip.none,
          key: const Key('exact-alarms-settings'),
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Abrir ajustes'),
        ),
      ],
    ),
  );
  if (open ?? false) await alarms.openExactSettings();
}
