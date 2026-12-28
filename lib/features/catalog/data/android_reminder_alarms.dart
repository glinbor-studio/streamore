import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:streamora/features/catalog/domain/programme_reminder.dart';

const _askedExactKey = 'programme_reminders_asked_exact';

/// Talks to the reminder alarms in `ProgrammeReminders.kt`.
///
/// Every call degrades quietly: without the native side the notice
/// inside the app still works.
class AndroidReminderAlarms implements ProgrammeReminderAlarms {
  /// Creates the channel; the argument exists for tests.
  const new([
    this._channel = const MethodChannel(
      'dev.streamora.streamora/programme_reminders',
    ),
  ]);

  final MethodChannel _channel;

  @override
  bool get worksInBackground => true;

  @override
  Future<void> sync(List<ProgrammeReminder> reminders) async {
    try {
      await _channel.invokeMethod<void>(
        'sync',
        jsonEncode([
          for (final reminder in reminders)
            {
              'id': reminder.id,
              'title': reminder.title,
              'channel': reminder.channelTitle,
              'start': reminder.start.millisecondsSinceEpoch,
              'end': reminder.end.millisecondsSinceEpoch,
              'notifyAt': reminder.notifyAt.millisecondsSinceEpoch,
            },
        ]),
      );
    } on Object {
      // No background notice on this device.
    }
  }

  @override
  Future<Map<String, DateTime>?> pending() async {
    try {
      final waiting = await _channel.invokeMapMethod<String, int>('pending');
      return waiting?.map(
        (id, ms) => MapEntry(id, DateTime.fromMillisecondsSinceEpoch(ms)),
      );
    } on Object {
      return null;
    }
  }

  @override
  Future<bool> requestPermission() async {
    try {
      final current = await FlutterForegroundTask.checkNotificationPermission();
      if (current == NotificationPermission.granted) return true;
      return await FlutterForegroundTask.requestNotificationPermission() ==
          NotificationPermission.granted;
    } on Object {
      return false;
    }
  }

  @override
  Future<bool> shouldAskExact() async {
    try {
      if (await FlutterForegroundTask.canScheduleExactAlarms) return false;
      final prefs = SharedPreferencesAsync();
      if (await prefs.getBool(_askedExactKey) ?? false) return false;
      await prefs.setBool(_askedExactKey, true);
      return true;
    } on Object {
      return false;
    }
  }

  @override
  Future<void> openExactSettings() async {
    try {
      await FlutterForegroundTask.openAlarmsAndRemindersSettings();
    } on Object {
      // No such settings here (some televisions): notices stay inexact.
    }
  }

  @override
  Future<String?> takeOpened() async {
    try {
      return await _channel.invokeMethod<String>('takeOpened');
    } on Object {
      return null;
    }
  }

  @override
  void listenOpened(void Function(String id)? handler) {
    _channel.setMethodCallHandler(
      handler == null
          ? null
          : (call) async {
              final id = call.arguments;
              if (call.method == 'opened' && id is String) handler(id);
            },
    );
  }
}
