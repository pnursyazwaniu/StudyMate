import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../logic/pomodoro_timer.dart';
import '../models/focus_session.dart';
import '../services/focus_session_service.dart';

const _blue = Color(0xFF8EBAD8);
const _ink = Color(0xFF304C66);

class FocusTimerScreen extends StatelessWidget {
  const FocusTimerScreen({
    super.key,
    required this.timer,
    required this.sessions,
  });

  final PomodoroTimer timer;
  final FocusSessionService sessions;

  Future<bool> _confirm(BuildContext context, String action) async {
    timer.refresh();
    if (!timer.isRunning) return true;
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(action),
            content: const Text(
              'This will stop the current countdown. Continue?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Continue'),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _customize(BuildContext context) async {
    if (!await _confirm(context, 'Change duration?') || !context.mounted) {
      return;
    }
    final minutes = await showDialog<int>(
      context: context,
      builder: (context) => _DurationDialog(initialMinutes: timer.minutes),
    );
    if (context.mounted && minutes != null) timer.setMinutes(minutes);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F9FC),
      appBar: AppBar(
        backgroundColor: _blue,
        title: Text(
          'Focus Timer',
          style: GoogleFonts.quicksand(
            color: _ink,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            ListenableBuilder(
              listenable: timer,
              builder: (context, _) {
                final phase = timer.phase;
                final seconds = (timer.remaining.inMilliseconds / 1000).ceil();
                final clock =
                    '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';
                final progress =
                    1 -
                    timer.remaining.inMilliseconds / (timer.minutes * 60000);
                final state = switch (phase) {
                  PomodoroPhase.ready => 'Ready',
                  PomodoroPhase.running => 'In progress',
                  PomodoroPhase.paused => 'Paused',
                  PomodoroPhase.completed => '${timer.mode.label} complete!',
                };

                return Column(
                  children: [
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 8,
                      children: [
                        for (final mode in PomodoroMode.values)
                          ChoiceChip(
                            label: Text(mode.label),
                            selected: mode == timer.mode,
                            selectedColor: _blue,
                            onSelected: (selected) async {
                              if (!selected || mode == timer.mode) return;
                              if (await _confirm(
                                    context,
                                    'Switch to ${mode.label}?',
                                  ) &&
                                  context.mounted) {
                                timer.selectMode(mode);
                              }
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    SizedBox.square(
                      dimension: 200,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          CircularProgressIndicator(
                            value: progress,
                            strokeWidth: 10,
                            color: _blue,
                            backgroundColor: const Color(0xFFD6E8F5),
                            semanticsLabel: 'Timer progress',
                          ),
                          Center(
                            child: Text(
                              clock,
                              semanticsLabel:
                                  '${seconds ~/ 60} minutes ${seconds % 60} seconds remaining',
                              style: GoogleFonts.poppins(
                                color: _ink,
                                fontSize: 38,
                                fontWeight: FontWeight.bold,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        state,
                        style: GoogleFonts.quicksand(
                          color: _ink,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton(
                          style: FilledButton.styleFrom(backgroundColor: _ink),
                          onPressed: timer.isRunning
                              ? timer.pause
                              : timer.startOrResume,
                          child: Text(switch (phase) {
                            PomodoroPhase.running => 'Pause',
                            PomodoroPhase.paused => 'Resume',
                            _ => 'Start',
                          }),
                        ),
                        OutlinedButton(
                          onPressed: () async {
                            if (await _confirm(context, 'Reset timer?') &&
                                context.mounted) {
                              timer.reset();
                            }
                          },
                          child: const Text('Reset'),
                        ),
                        TextButton(
                          onPressed: () => _customize(context),
                          child: const Text('Custom Duration'),
                        ),
                      ],
                    ),
                    if (timer.isSaving)
                      const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: Text('Saving completed focus session…'),
                      ),
                    if (timer.hasSaveError)
                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          const Text('Unable to save focus session.'),
                          TextButton(
                            onPressed: timer.retryFailedSaves,
                            child: const Text('Retry Save'),
                          ),
                        ],
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 24),
            _TodayStatistics(sessions: sessions),
          ],
        ),
      ),
    );
  }
}

class _TodayStatistics extends StatefulWidget {
  const _TodayStatistics({required this.sessions});

  final FocusSessionService sessions;

  @override
  State<_TodayStatistics> createState() => _TodayStatisticsState();
}

class _TodayStatisticsState extends State<_TodayStatistics> {
  late DateTime _day;
  late Stream<List<FocusSession>> _sessions;
  late final AppLifecycleListener _lifecycle;
  Timer? _midnight;

  @override
  void initState() {
    super.initState();
    _day = DateUtils.dateOnly(DateTime.now());
    _sessions = widget.sessions.watchDay(_day);
    _scheduleMidnight();
    _lifecycle = AppLifecycleListener(
      onResume: _refreshDay,
      onShow: _refreshDay,
    );
  }

  void _scheduleMidnight() {
    _midnight?.cancel();
    final tomorrow = DateTime(_day.year, _day.month, _day.day + 1);
    _midnight = Timer(tomorrow.difference(DateTime.now()), _refreshDay);
  }

  void _refreshDay() {
    final day = DateUtils.dateOnly(DateTime.now());
    if (day != _day) {
      setState(() {
        _day = day;
        _sessions = widget.sessions.watchDay(day);
      });
    }
    _scheduleMidnight();
  }

  @override
  void dispose() {
    _midnight?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      color: const Color(0xFFD6E8F5),
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "Today's Statistics",
              style: GoogleFonts.quicksand(
                color: _ink,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            StreamBuilder<List<FocusSession>>(
              key: ObjectKey(_sessions),
              stream: _sessions,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const Text('Unable to load focus statistics.'),
                      TextButton(
                        onPressed: () => setState(
                          () => _sessions = widget.sessions.watchDay(_day),
                        ),
                        child: const Text('Retry Statistics'),
                      ),
                    ],
                  );
                }
                if (!snapshot.hasData) {
                  return const LinearProgressIndicator(
                    color: _blue,
                    semanticsLabel: 'Loading focus statistics',
                  );
                }
                final sessions = snapshot.requireData;
                final minutes = sessions.fold(
                  0,
                  (total, session) => total + session.minutes,
                );
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Completed focus sessions: ${sessions.length}'),
                    Text('Total focus minutes: $minutes'),
                    if (sessions.isEmpty)
                      const Text('No completed focus sessions today.'),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _DurationDialog extends StatefulWidget {
  const _DurationDialog({required this.initialMinutes});

  final int initialMinutes;

  @override
  State<_DurationDialog> createState() => _DurationDialogState();
}

class _DurationDialogState extends State<_DurationDialog> {
  final _form = GlobalKey<FormState>();
  late final _minutes = TextEditingController(
    text: widget.initialMinutes.toString(),
  );

  @override
  void dispose() {
    _minutes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Custom Duration'),
      scrollable: true,
      content: Form(
        key: _form,
        child: TextFormField(
          controller: _minutes,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Minutes'),
          validator: (value) => parsePomodoroMinutes(value ?? '') == null
              ? 'Enter 1–$maxPomodoroMinutes whole minutes.'
              : null,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if (_form.currentState!.validate()) {
              Navigator.pop(context, parsePomodoroMinutes(_minutes.text));
            }
          },
          child: const Text('Apply'),
        ),
      ],
    );
  }
}
