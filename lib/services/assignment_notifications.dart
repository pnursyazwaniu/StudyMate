import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../logic/reminder_schedule.dart';

class AssignmentNotifications {
  AssignmentNotifications._();

  static final instance = AssignmentNotifications._();

  static bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'assignment_reminders',
      'Assignment Reminders',
      channelDescription: 'StudyMate assignment deadline reminders',
      importance: Importance.high,
      priority: Priority.high,
    ),
  );

  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void> _queue = Future.value();
  bool _initialized = false;

  AndroidFlutterLocalNotificationsPlugin get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >()!;

  Future<void> _initialize() async {
    if (_initialized) return;
    tzdata.initializeTimeZones();
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_assignment_notification'),
      ),
    );
    _initialized = true;
  }

  Future<T> _run<T>(Future<T> Function() operation) {
    final result = _queue.then((_) async {
      await _initialize();
      return operation();
    });
    _queue = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  Future<({bool allowed, bool exact})> permission() => _run(
    () async => (
      allowed: await _android.areNotificationsEnabled() ?? false,
      exact: await _android.canScheduleExactNotifications() ?? false,
    ),
  );

  Future<void> requestPermission() => _run(() async {
    await _android.requestNotificationsPermission();
  });

  Future<void> requestExactPermission() => _run(() async {
    await _android.requestExactAlarmsPermission();
  });

  Future<tz.Location> _deviceLocation() async {
    try {
      final zone = await FlutterTimezone.getLocalTimezone();
      return tz.getLocation(zone.identifier);
    } catch (_) {
      // A UTC conversion keeps the chosen DateTime instant intact.
      return tz.UTC;
    }
  }

  Future<void> sync(
    String uid,
    List<ScheduledAssignmentReminder>? desired,
  ) => _run(() async {
    final pending = {
      for (final notification in await _plugin.pendingNotificationRequests())
        notification.id: notification.payload,
    };
    if (desired == null) {
      for (final entry in pending.entries) {
        final owner = reminderOwner(entry.value);
        if (owner != null && owner != uid) await _plugin.cancel(id: entry.key);
      }
      return;
    }
    final allowed = await _android.areNotificationsEnabled() ?? false;
    final exact = await _android.canScheduleExactNotifications() ?? false;
    final changes = reconcileReminders(
      pending: pending,
      desired: allowed ? desired : [],
      exact: exact,
    );
    for (final id in changes.cancelIds) {
      await _plugin.cancel(id: id);
    }

    if (changes.schedule.isEmpty) return;
    final zone = await _deviceLocation();
    for (final entry in changes.schedule.entries) {
      final reminder = entry.value;
      if (!reminder.time.isAfter(DateTime.now())) continue;
      await _plugin.zonedSchedule(
        id: entry.key,
        scheduledDate: tz.TZDateTime.from(reminder.time, zone),
        title: reminder.title,
        body: reminder.body,
        notificationDetails: _details,
        androidScheduleMode: exact
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
        payload: reminder.payload(exact: exact),
      );
    }
  });

  Future<void> cancelUser(String uid) => _run(() async {
    for (final notification in await _plugin.pendingNotificationRequests()) {
      if (reminderOwner(notification.payload) == uid) {
        await _plugin.cancel(id: notification.id);
      }
    }
    await _plugin.cancel(id: 0);
  });

  Future<void> testNotification() => _run(() async {
    if (await _android.areNotificationsEnabled() != true) {
      throw StateError('Notifications are disabled.');
    }
    final zone = await _deviceLocation();
    final exact = await _android.canScheduleExactNotifications() ?? false;
    await _plugin.cancel(id: 0);
    await _plugin.zonedSchedule(
      id: 0,
      scheduledDate: tz.TZDateTime.now(zone).add(const Duration(seconds: 10)),
      title: 'StudyMate Test Notification',
      body: 'This is a test assignment reminder.',
      notificationDetails: _details,
      androidScheduleMode: exact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
    );
  });
}
