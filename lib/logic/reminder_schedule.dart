import 'dart:convert';

import '../models/assignment_model.dart';
import '../models/assignment_reminder.dart';

DateTime? reminderTime(DateTime dueDate, AssignmentReminder reminder) {
  final offset = reminder.timing.daysBefore;
  if (offset == null) return reminder.customTime?.toLocal();
  final local = dueDate.toLocal();
  // Day offsets follow the calendar rather than fixed 24-hour increments.
  return DateTime(local.year, local.month, local.day - offset, 9);
}

class ScheduledAssignmentReminder {
  const ScheduledAssignmentReminder({
    required this.uid,
    required this.assignmentId,
    required this.title,
    required this.body,
    required this.time,
  });

  final String uid;
  final String assignmentId;
  final String title;
  final String body;
  final DateTime time;

  String payload({required bool exact}) =>
      'studymate-reminder:${jsonEncode([uid, assignmentId, time.millisecondsSinceEpoch, title, body, exact])}';
}

String? reminderOwner(String? payload) {
  const prefix = 'studymate-reminder:';
  if (payload == null || !payload.startsWith(prefix)) return null;
  try {
    final data = jsonDecode(payload.substring(prefix.length));
    return data is List && data.isNotEmpty && data.first is String
        ? data.first as String
        : null;
  } on FormatException {
    return null;
  }
}

List<ScheduledAssignmentReminder> planAssignmentReminders(
  String uid,
  List<Assignment> assignments,
  DateTime now,
) {
  final result = <ScheduledAssignmentReminder>[];
  for (final assignment in assignments) {
    final setting = assignment.reminder;
    if (setting == null || assignment.isCompleted) continue;
    final time = reminderTime(assignment.dueDate, setting);
    if (time == null || !time.isAfter(now)) continue;
    result.add(
      ScheduledAssignmentReminder(
        uid: uid,
        assignmentId: assignment.id,
        title: assignment.title,
        body: '${assignment.subject} · Assignment reminder',
        time: time,
      ),
    );
  }
  return result;
}

class ReminderChanges {
  const ReminderChanges(this.cancelIds, this.schedule);

  final List<int> cancelIds;
  final Map<int, ScheduledAssignmentReminder> schedule;
}

ReminderChanges reconcileReminders({
  required Map<int, String?> pending,
  required List<ScheduledAssignmentReminder> desired,
  required bool exact,
}) {
  final remaining = {
    for (final reminder in desired) reminder.payload(exact: exact): reminder,
  };
  final cancel = <int>[];
  for (final entry in pending.entries) {
    if (reminderOwner(entry.value) == null) continue;
    if (remaining.remove(entry.value) == null) cancel.add(entry.key);
  }

  final inUse = pending.keys.toSet()..removeAll(cancel);
  final schedule = <int, ScheduledAssignmentReminder>{};
  for (final reminder in remaining.values) {
    var id = 0;
    for (final unit in '${reminder.uid}/${reminder.assignmentId}'.codeUnits) {
      id = (id * 31 + unit) & 0x7fffffff;
    }
    while (id == 0 || inUse.contains(id)) {
      id = (id + 1) & 0x7fffffff;
    }
    inUse.add(id);
    schedule[id] = reminder;
  }
  return ReminderChanges(cancel, schedule);
}
