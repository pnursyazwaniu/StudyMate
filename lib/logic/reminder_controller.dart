import 'dart:async';

import 'package:flutter/widgets.dart';

import '../models/assignment_model.dart';
import '../models/assignment_reminder.dart';
import '../services/assignment_notifications.dart';
import '../services/assignment_service.dart';
import 'reminder_schedule.dart';

class ReminderController extends ChangeNotifier {
  ReminderController(this.uid) {
    _lifecycle = AppLifecycleListener(onResume: () => unawaited(synchronize()));
    start();
  }

  final String uid;
  final _service = AssignmentService();
  final _notifications = AssignmentNotifications.instance;
  late final AppLifecycleListener _lifecycle;
  StreamSubscription<({List<Assignment> assignments, bool fromCache})>? _feed;
  Future<void>? _stopping;
  bool _active = false;
  bool _disposed = false;
  bool _serverSnapshotSeen = false;
  bool _syncing = false;
  bool _syncAgain = false;

  List<Assignment>? assignments;
  bool loadError = false;
  bool syncError = false;
  bool? permissionGranted;
  bool exact = false;

  bool get supported => AssignmentNotifications.supported;

  void start() {
    if (_active || _disposed) return;
    _active = true;
    _stopping = null;
    _listen();
    unawaited(synchronize());
  }

  void _listen() {
    loadError = false;
    _feed = _service.watchReminders().listen(
      (event) {
        assignments = event.assignments;
        // Keep native schedules from the previous app session when the first
        // local-cache snapshot might be incomplete.
        if (!event.fromCache) _serverSnapshotSeen = true;
        notifyListeners();
        unawaited(synchronize());
      },
      onError: (Object _) {
        loadError = true;
        notifyListeners();
      },
    );
  }

  Future<void> retry() async {
    if (!_active) return;
    if (loadError) {
      await _feed?.cancel();
      if (!_active) return;
      _listen();
      notifyListeners();
    }
    await synchronize();
  }

  Future<void> synchronize() async {
    if (!supported || !_active) return;
    if (_syncing) {
      _syncAgain = true;
      return;
    }
    _syncing = true;
    try {
      do {
        _syncAgain = false;
        final permission = await _notifications.permission();
        if (!_active) return;
        permissionGranted = permission.allowed;
        exact = permission.exact;
        final current = assignments;
        final desired = current != null && _serverSnapshotSeen && !loadError
            ? planAssignmentReminders(uid, current, DateTime.now())
            : null;
        await _notifications.sync(uid, desired);
        syncError = false;
      } while (_active && _syncAgain);
    } catch (_) {
      syncError = true;
    } finally {
      _syncing = false;
      if (!_disposed && _active) notifyListeners();
    }
  }

  Future<void> changeReminder(String id, AssignmentReminder? setting) =>
      _service.setReminder(id, setting);

  Future<void> requestPermission({bool precise = false}) async {
    if (precise) {
      await _notifications.requestExactPermission();
    } else {
      await _notifications.requestPermission();
    }
    await synchronize();
  }

  Future<void> testNotification() => _notifications.testNotification();

  Future<void> stop() => _stopping ??= _stop();

  Future<void> _stop() async {
    _active = false;
    await _feed?.cancel();
    _feed = null;
    if (supported) await _notifications.cancelUser(uid);
  }

  @override
  void dispose() {
    _disposed = true;
    _lifecycle.dispose();
    unawaited(stop().catchError((Object _) {}));
    super.dispose();
  }
}
