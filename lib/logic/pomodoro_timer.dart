import 'dart:async';

import 'package:flutter/widgets.dart';

import '../models/focus_session.dart';

enum PomodoroMode {
  focus('Focus', 25),
  shortBreak('Short Break', 5),
  longBreak('Long Break', 15);

  const PomodoroMode(this.label, this.defaultMinutes);

  final String label;
  final int defaultMinutes;
}

enum PomodoroPhase { ready, running, paused, completed }

const maxPomodoroMinutes = 180;

int? parsePomodoroMinutes(String text) {
  final minutes = int.tryParse(text.trim(), radix: 10);
  return minutes != null && minutes >= 1 && minutes <= maxPomodoroMinutes
      ? minutes
      : null;
}

class PomodoroTimer extends ChangeNotifier {
  PomodoroTimer({
    required this._newSessionId,
    required this._saveSession,
    required this._onCompleted,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now {
    _lifecycle = AppLifecycleListener(onResume: refresh, onShow: refresh);
  }

  final String Function() _newSessionId;
  final Future<void> Function(FocusSession) _saveSession;
  final void Function(PomodoroMode) _onCompleted;
  final DateTime Function() _now;
  late final AppLifecycleListener _lifecycle;
  final _minutes = <PomodoroMode, int>{};
  final _pending = <String, FocusSession>{};
  final _failed = <String>{};
  final _saving = <String>{};
  bool _disposed = false;

  PomodoroMode _mode = PomodoroMode.focus;
  PomodoroPhase _phase = PomodoroPhase.ready;
  DateTime? _endsAt;
  Duration _remaining = const Duration(minutes: 25);
  Timer? _ticker;

  PomodoroMode get mode => _mode;
  PomodoroPhase get phase => _phase;
  int get minutes => _minutes[_mode] ?? _mode.defaultMinutes;
  Duration get remaining => _remaining;
  bool get isRunning => _phase == PomodoroPhase.running;
  bool get isSaving => _saving.isNotEmpty;
  bool get hasSaveError => _failed.isNotEmpty;

  void startOrResume() {
    if (isRunning) return;
    if (_phase != PomodoroPhase.paused) {
      _remaining = Duration(minutes: minutes);
    }
    _endsAt = _now().add(_remaining);
    _phase = PomodoroPhase.running;
    _ticker = Timer.periodic(
      const Duration(milliseconds: 250),
      (_) => refresh(),
    );
    notifyListeners();
  }

  void pause() {
    refresh();
    if (!isRunning) return;
    _stopTicking();
    _phase = PomodoroPhase.paused;
    notifyListeners();
  }

  void selectMode(PomodoroMode mode) {
    if (mode == _mode) return;
    refresh();
    _mode = mode;
    _reset();
  }

  void setMinutes(int value) {
    if (value < 1 || value > maxPomodoroMinutes) {
      throw RangeError.range(value, 1, maxPomodoroMinutes, 'minutes');
    }
    refresh();
    _minutes[_mode] = value;
    _reset();
  }

  void reset() {
    refresh();
    _reset();
  }

  void _reset() {
    _stopTicking();
    _phase = PomodoroPhase.ready;
    _remaining = Duration(minutes: minutes);
    notifyListeners();
  }

  void _stopTicking() {
    _ticker?.cancel();
    _ticker = null;
    _endsAt = null;
  }

  void refresh() {
    final deadline = _endsAt;
    if (deadline == null) return;
    final remaining = deadline.difference(_now());
    if (remaining > Duration.zero) {
      final full = Duration(minutes: minutes);
      final bounded = remaining > full ? full : remaining;
      if (bounded != _remaining) {
        _remaining = bounded;
        notifyListeners();
      }
      return;
    }

    // Clear the deadline before callbacks, so lifecycle events and ticks
    // cannot complete the same run twice.
    _stopTicking();
    _remaining = Duration.zero;
    _phase = PomodoroPhase.completed;
    final mode = _mode;
    if (mode == PomodoroMode.focus) {
      final session = FocusSession(
        id: _newSessionId(),
        minutes: minutes,
        completedAt: deadline,
      );
      _pending[session.id] = session;
      unawaited(_persist(session));
    }
    notifyListeners();
    _onCompleted(mode);
  }

  void retryFailedSaves() {
    for (final id in _failed.toList()) {
      unawaited(_persist(_pending[id]!));
    }
  }

  Future<void> _persist(FocusSession session) async {
    if (!_saving.add(session.id)) return;
    _failed.remove(session.id);
    notifyListeners();
    try {
      await _saveSession(session);
      _pending.remove(session.id);
    } catch (_) {
      _failed.add(session.id);
    } finally {
      _saving.remove(session.id);
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _stopTicking();
    _lifecycle.dispose();
    super.dispose();
  }
}
