import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../logic/reminder_controller.dart';
import '../logic/reminder_schedule.dart';
import '../models/assignment_model.dart';
import '../models/assignment_reminder.dart';

const _blue = Color(0xFF8EBAD8);
const _ink = Color(0xFF304C66);

String _formattedTime(BuildContext context, DateTime time) {
  final locale = MaterialLocalizations.of(context);
  return '${locale.formatMediumDate(time)} · ${locale.formatTimeOfDay(TimeOfDay.fromDateTime(time))}';
}

class ReminderScreen extends StatefulWidget {
  const ReminderScreen({super.key, required this.controller});

  final ReminderController controller;

  @override
  State<ReminderScreen> createState() => _ReminderScreenState();
}

class _ReminderScreenState extends State<ReminderScreen> {
  final _saving = <String>{};
  bool _working = false;

  ReminderController get _controller => widget.controller;

  void _message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _perform(
    Future<void> Function() action, {
    String? success,
  }) async {
    if (_working) return;
    setState(() => _working = true);
    try {
      await action();
      if (mounted && success != null) _message(success);
    } catch (_) {
      if (mounted) {
        _message('Unable to complete this action. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _edit(Assignment assignment, bool enabled) async {
    AssignmentReminder? setting;
    if (enabled) {
      setting = await showDialog<AssignmentReminder>(
        context: context,
        builder: (context) => _ReminderDialog(assignment: assignment),
      );
      if (!mounted || setting == null) return;
    }
    setState(() => _saving.add(assignment.id));
    try {
      await _controller.changeReminder(assignment.id, setting);
      if (mounted) {
        _message(enabled ? 'Reminder setting saved.' : 'Reminder disabled.');
      }
    } catch (_) {
      if (mounted) _message('Unable to save reminder. Please try again.');
    } finally {
      if (mounted) setState(() => _saving.remove(assignment.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F9FC),
      appBar: AppBar(
        backgroundColor: _blue,
        title: Text(
          'Assignment Reminders',
          style: GoogleFonts.quicksand(
            color: _ink,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) {
          final assignments = _controller.assignments;
          return SafeArea(
            top: false,
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                if (!_controller.supported)
                  const Text(
                    'This device can edit reminder settings. Scheduled local notifications are available in the Android app.',
                  ),
                if (_controller.supported) ...[
                  if (_controller.permissionGranted == false) ...[
                    const Text(
                      'Android notifications are disabled. Allow them in the app or in Android Settings.',
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: _working
                            ? null
                            : () => _perform(_controller.requestPermission),
                        child: const Text('Allow Notifications'),
                      ),
                    ),
                  ],
                  if (_controller.permissionGranted == true &&
                      !_controller.exact) ...[
                    const Text(
                      'Android may delay reminders. Allow exact alarms for more precise timing.',
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: _working
                            ? null
                            : () => _perform(
                                () => _controller.requestPermission(
                                  precise: true,
                                ),
                              ),
                        child: const Text('Allow Exact Alarms'),
                      ),
                    ),
                  ],
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      onPressed:
                          _working || _controller.permissionGranted != true
                          ? null
                          : () => _perform(
                              _controller.testNotification,
                              success: 'Test notification scheduled for about 10 seconds from now.',
                            ),
                      icon: const Icon(Icons.notifications_active_outlined),
                      label: const Text('Test Notification'),
                    ),
                  ),
                ],
                if (_controller.syncError || _controller.loadError) ...[
                  Text(
                    _controller.loadError
                        ? 'Unable to load assignments.'
                        : 'Unable to sync notifications on this device.',
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: _working
                          ? null
                          : () => _perform(_controller.retry),
                      child: const Text('Retry'),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                if (assignments == null && !_controller.loadError)
                  const LinearProgressIndicator(color: _blue),
                if (assignments != null && !_controller.loadError) ...[
                  if (assignments.isEmpty)
                    const Text('No assignments yet. Add one in Tasks.'),
                  for (final assignment in assignments)
                    _assignmentTile(assignment),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _assignmentTile(Assignment assignment) {
    final setting = assignment.reminder;
    final time = setting == null
        ? null
        : reminderTime(assignment.dueDate, setting);
    final busy = _saving.contains(assignment.id);
    final status = assignment.isCompleted
        ? 'Completed · no notification scheduled'
        : setting == null
        ? 'Reminder off'
        : time == null || !time.isAfter(DateTime.now())
        ? 'Reminder time has passed'
        : '${setting.timing.label} · ${_formattedTime(context, time)}';
    return Card(
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ListTile(
        title: Text(assignment.title, style: GoogleFonts.poppins(color: _ink)),
        subtitle: Text('${assignment.subject}\n$status'),
        onTap: busy || assignment.isCompleted
            ? null
            : () => _edit(assignment, true),
        trailing: busy
            ? const SizedBox.square(
                dimension: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  semanticsLabel: 'Saving reminder',
                ),
              )
            : Switch(
                value: setting != null,
                activeThumbColor: _ink,
                activeTrackColor: _blue,
                onChanged: busy || (assignment.isCompleted && setting == null)
                    ? null
                    : (enabled) => _edit(assignment, enabled),
              ),
      ),
    );
  }
}

class _ReminderDialog extends StatefulWidget {
  const _ReminderDialog({required this.assignment});

  final Assignment assignment;

  @override
  State<_ReminderDialog> createState() => _ReminderDialogState();
}

class _ReminderDialogState extends State<_ReminderDialog> {
  late var _timing =
      widget.assignment.reminder?.timing ?? ReminderTiming.onDueDate;
  late var _custom = widget.assignment.reminder?.customTime?.toLocal();

  Future<void> _pickTime() async {
    final now = DateTime.now();
    final current = _custom;
    final initial = current != null && current.isAfter(now) ? current : now;
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateUtils.dateOnly(now),
      lastDate: DateTime(now.year + 100),
    );
    if (!mounted || date == null) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (!mounted || time == null) return;
    setState(
      () => _custom = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final setting = AssignmentReminder(_timing, customTime: _custom);
    final time = reminderTime(widget.assignment.dueDate, setting);
    final valid = time != null && time.isAfter(DateTime.now());
    return AlertDialog(
      title: const Text('Set Reminder'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DropdownButtonFormField<ReminderTiming>(
              initialValue: _timing,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Remind me'),
              items: [
                for (final timing in ReminderTiming.values)
                  DropdownMenuItem(value: timing, child: Text(timing.label)),
              ],
              onChanged: (value) {
                if (value != null) setState(() => _timing = value);
              },
            ),
            const SizedBox(height: 12),
            if (_timing == ReminderTiming.custom)
              OutlinedButton(
                onPressed: _pickTime,
                child: const Text('Pick Date & Time'),
              )
            else
              const Text('Preset reminders are set for 9:00 AM local time.'),
            if (time != null) Text(_formattedTime(context, time)),
            if (time != null && !valid)
              const Text('Choose a reminder time in the future.'),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: !valid
              ? null
              : () {
                  if (time.isAfter(DateTime.now())) {
                    Navigator.pop(context, setting);
                  } else {
                    setState(() {});
                  }
                },
          child: const Text('Save Reminder'),
        ),
      ],
    );
  }
}
