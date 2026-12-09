import 'package:cloud_firestore/cloud_firestore.dart';

enum ReminderTiming {
  onDueDate('On Due Date', 0),
  oneDayBefore('1 Day Before', 1),
  threeDaysBefore('3 Days Before', 3),
  oneWeekBefore('1 Week Before', 7),
  custom('Custom Date & Time', null);

  const ReminderTiming(this.label, this.daysBefore);

  final String label;
  final int? daysBefore;
}

class AssignmentReminder {
  const AssignmentReminder(this.timing, {this.customTime});

  final ReminderTiming timing;
  final DateTime? customTime;

  static AssignmentReminder? fromFirestore(Object? value) {
    if (value is! Map) return null;
    for (final timing in ReminderTiming.values) {
      if (timing.name != value['timing']) continue;
      final time = value['customTime'];
      if (timing == ReminderTiming.custom) {
        if (time is! Timestamp) return null;
        return AssignmentReminder(timing, customTime: time.toDate());
      }
      return AssignmentReminder(timing);
    }
    return null;
  }

  Map<String, Object?> toFirestore() => {
    'timing': timing.name,
    if (customTime case final time?) 'customTime': Timestamp.fromDate(time),
  };
}
