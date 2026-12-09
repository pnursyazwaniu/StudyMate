import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymate/logic/pomodoro_timer.dart';
import 'package:studymate/models/focus_session.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  late DateTime now;
  late List<FocusSession> saves;
  late List<PomodoroMode> feedback;
  late PomodoroTimer timer;
  late bool failSave;

  setUp(() {
    now = DateTime.utc(2026, 12, 9, 14);
    saves = [];
    feedback = [];
    failSave = false;
    var nextId = 0;
    timer = PomodoroTimer(
      now: () => now,
      newSessionId: () => 'session-${++nextId}',
      saveSession: (session) async {
        saves.add(session);
        if (failSave) throw StateError('offline');
      },
      onCompleted: feedback.add,
    );
  });

  tearDown(() {
    timer.dispose();
  });

  test('uses timestamps when periodic ticks are delayed', () {
    timer.startOrResume();
    now = now.add(const Duration(minutes: 14, seconds: 49));
    timer.refresh();
    expect(timer.remaining, const Duration(minutes: 10, seconds: 11));
    expect(timer.phase, PomodoroPhase.running);
  });

  test('pause freezes time and resume counts the exact remaining duration', () {
    timer.startOrResume();
    now = now.add(const Duration(minutes: 5, milliseconds: 350));
    timer.pause();
    expect(timer.phase, PomodoroPhase.paused);
    final pausedAt = timer.remaining;
    expect(
      pausedAt,
      const Duration(minutes: 19, seconds: 59, milliseconds: 650),
    );
    now = now.add(const Duration(hours: 3));
    timer.refresh();
    expect(timer.remaining, pausedAt);
    timer.startOrResume();
    now = now.add(const Duration(seconds: 10));
    timer.refresh();
    expect(timer.remaining, pausedAt - const Duration(seconds: 10));
    expect(saves, isEmpty);
  });

  test('reset restores the chosen duration and cancels the old deadline', () {
    timer.setMinutes(40);
    timer.startOrResume();
    now = now.add(const Duration(minutes: 3));
    timer.reset();
    expect(timer.remaining, const Duration(minutes: 40));
    expect(timer.phase, PomodoroPhase.ready);
    now = now.add(const Duration(hours: 2));
    timer.refresh();
    expect(feedback, isEmpty);
    expect(saves, isEmpty);
  });

  test('mode defaults are 25, 5 and 15 minutes, with independent settings', () {
    expect(timer.minutes, 25);
    timer.startOrResume();
    timer.selectMode(PomodoroMode.shortBreak);
    expect(timer.phase, PomodoroPhase.ready);
    expect(timer.minutes, 5);
    timer.setMinutes(4);
    timer.selectMode(PomodoroMode.longBreak);
    expect(timer.minutes, 15);
    timer.selectMode(PomodoroMode.shortBreak);
    expect(timer.minutes, 4);
    timer.startOrResume();
    now = now.add(const Duration(minutes: 4));
    timer.refresh();
    expect(feedback, [PomodoroMode.shortBreak]);
    expect(saves, isEmpty);
  });

  test('focus completes once at its deadline even when time jumps ahead', () {
    timer.startOrResume();
    final deadline = now.add(const Duration(minutes: 25));
    now = deadline.add(const Duration(hours: 1));
    timer.refresh();
    timer.refresh();
    timer.pause();
    expect(timer.phase, PomodoroPhase.completed);
    expect(timer.remaining, Duration.zero);
    expect(feedback, [PomodoroMode.focus]);
    expect(saves.single.completedAt, deadline);
    expect(saves.single.minutes, 25);
  });

  test('foregrounding refreshes a timer without waiting for another tick', () {
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    try {
      timer.startOrResume();
      binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      now = now.add(const Duration(minutes: 25));
      binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      expect(timer.phase, PomodoroPhase.completed);
      expect(saves, hasLength(1));
    } finally {
      binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    }
  });

  test(
    'retries save with the same session and keeps feedback single',
    () async {
      failSave = true;
      timer.startOrResume();
      now = now.add(const Duration(minutes: 25));
      timer.refresh();
      await Future<void>.delayed(Duration.zero);
      expect(timer.hasSaveError, isTrue);
      failSave = false;
      timer.retryFailedSaves();
      timer.retryFailedSaves();
      await Future<void>.delayed(Duration.zero);
      expect(timer.hasSaveError, isFalse);
      expect(saves, hasLength(2));
      expect(saves.last, same(saves.first));
      expect(feedback, [PomodoroMode.focus]);
    },
  );

  test('duration must be a whole number from 1 to 180 minutes', () {
    for (final invalid in ['', '-5', '0', '2.5', '0x10', '181', 'abc']) {
      expect(parsePomodoroMinutes(invalid), isNull, reason: invalid);
    }
    expect(parsePomodoroMinutes(' 25 '), 25);
    expect(parsePomodoroMinutes('180'), 180);
    expect(() => timer.setMinutes(0), throwsRangeError);
  });
}
