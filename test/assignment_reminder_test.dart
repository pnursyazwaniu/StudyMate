import 'package:flutter_test/flutter_test.dart';
import 'package:studymate/logic/reminder_schedule.dart';
import 'package:studymate/models/assignment_model.dart';
import 'package:studymate/models/assignment_reminder.dart';

Assignment _task({
  String title = 'Lab report',
  DateTime? dueDate,
  bool completed = false,
  AssignmentReminder? setting = const AssignmentReminder(
    ReminderTiming.onDueDate,
  ),
}) => Assignment(
  id: 'assignment-a',
  title: title,
  subject: 'CSC661',
  description: '',
  dueDate: dueDate ?? DateTime(2026, 12, 20),
  priority: 'Medium',
  isCompleted: completed,
  reminder: setting,
);

void main() {
  final now = DateTime(2026, 12, 10);

  test('preset reminders use the target calendar date at 09:00 local time', () {
    final due = DateTime(2027, 1, 2, 23, 59);
    final expected = {
      ReminderTiming.onDueDate: DateTime(2027, 1, 2, 9),
      ReminderTiming.oneDayBefore: DateTime(2027, 1, 1, 9),
      ReminderTiming.threeDaysBefore: DateTime(2026, 12, 30, 9),
      ReminderTiming.oneWeekBefore: DateTime(2026, 12, 26, 9),
    };
    for (final entry in expected.entries) {
      expect(reminderTime(due, AssignmentReminder(entry.key)), entry.value);
    }
  });

  test(
    'custom time preserves the chosen instant and round-trips Firestore',
    () {
      final time = DateTime.utc(2026, 12, 12, 9, 45);
      final original = AssignmentReminder(
        ReminderTiming.custom,
        customTime: time,
      );
      final decoded = AssignmentReminder.fromFirestore(original.toFirestore())!;
      expect(
        reminderTime(DateTime(2030), decoded)!.isAtSameMomentAs(time),
        isTrue,
      );
      expect(AssignmentReminder.fromFirestore({'timing': 'custom'}), isNull);
      expect(AssignmentReminder.fromFirestore(null), isNull);
    },
  );

  test('disabled, completed and past reminders are not scheduled', () {
    final tasks = [
      _task(setting: null),
      _task(completed: true),
      _task(dueDate: DateTime(2026, 12, 9)),
      _task(
        setting: AssignmentReminder(ReminderTiming.custom, customTime: now),
      ),
    ];
    expect(planAssignmentReminders('u', tasks, now), isEmpty);
  });

  test(
    'an assignment edit cancels and reschedules the same notification ID',
    () {
      final original = planAssignmentReminders('u', [_task()], now);
      final first = reconcileReminders(
        pending: {},
        desired: original,
        exact: true,
      );
      final id = first.schedule.keys.single;
      final changed = planAssignmentReminders('u', [
        _task(title: 'Updated lab', dueDate: DateTime(2026, 12, 21)),
      ], now);
      final redo = reconcileReminders(
        pending: {id: original.single.payload(exact: true)},
        desired: changed,
        exact: true,
      );
      expect(redo.cancelIds, [id]);
      expect(redo.schedule.keys.single, id);
      expect(redo.schedule[id]!.title, 'Updated lab');
      expect(redo.schedule[id]!.time, DateTime(2026, 12, 21, 9));
    },
  );

  test('loading the same reminder twice only keeps its original schedule', () {
    final desired = planAssignmentReminders('u', [_task()], now);
    final payload = desired.single.payload(exact: false);
    final changes = reconcileReminders(
      pending: {10: payload, 11: payload, 12: 'another feature'},
      desired: desired,
      exact: false,
    );
    expect(changes.cancelIds, [11]);
    expect(changes.schedule, isEmpty);
  });

  test('completed and deleted assignments and previous users are cleared', () {
    final old = planAssignmentReminders('previous', [_task()], now).single;
    final own = planAssignmentReminders('current', [_task()], now).single;
    final changes = reconcileReminders(
      pending: {
        1: old.payload(exact: false),
        2: own.payload(exact: false),
        9: null,
      },
      desired: planAssignmentReminders('current', [
        _task(completed: true),
      ], now),
      exact: false,
    );
    expect(changes.cancelIds, [1, 2]);
    expect(changes.schedule, isEmpty);
  });

  test('a change in exact-alarm permission replaces the existing reminder', () {
    final desired = planAssignmentReminders('u', [_task()], now);
    final changes = reconcileReminders(
      pending: {14: desired.single.payload(exact: true)},
      desired: desired,
      exact: false,
    );
    expect(changes.cancelIds, [14]);
    expect(changes.schedule.values.single, same(desired.single));
  });

  test(
    'editing an assignment leaves the separately saved reminder field intact',
    () {
      expect(_task().toMap().containsKey('reminder'), isFalse);
    },
  );
}
