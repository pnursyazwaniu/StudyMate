import 'package:flutter/material.dart';

class AppLockGate extends StatefulWidget {
  const AppLockGate({
    super.key,
    required this.isEnabled,
    required this.authenticate,
    required this.onLogout,
    required this.dashboard,
  });

  final Future<bool> Function() isEnabled;
  final Future<String?> Function() authenticate;
  final Future<void> Function() onLogout;
  final Widget dashboard;

  @override
  State<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends State<AppLockGate> {
  bool _unlocked = false;
  bool _busy = true;
  bool _loggingOut = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _unlock();
    });
  }

  Future<void> _unlock() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    String? error;
    try {
      final enabled = await widget.isEnabled();
      if (!mounted) return;
      if (enabled) error = await widget.authenticate();
    } catch (_) {
      error = 'Unable to verify App Lock. Please try again.';
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _unlocked = error == null;
      _error = error;
    });
  }

  Future<void> _logout() async {
    setState(() => _loggingOut = true);
    try {
      await widget.onLogout();
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Unable to log out. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _loggingOut = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_unlocked) return widget.dashboard;
    return Scaffold(
      backgroundColor: const Color(0xFFF5F9FC),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.lock_outline,
                  size: 42,
                  color: Color(0xFF304C66),
                ),
                const SizedBox(height: 12),
                Text(
                  'StudyMate is locked',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: const Color(0xFF304C66),
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (_busy || _loggingOut)
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: CircularProgressIndicator(
                      color: Color(0xFF8EBAD8),
                      semanticsLabel: "Checking App Lock",
                    ),
                  )
                else ...[
                  Text(
                    _error ?? 'Unlock to continue.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton(
                        onPressed: _unlock,
                        child: const Text('Retry'),
                      ),
                      OutlinedButton(
                        onPressed: _logout,
                        child: const Text('Logout'),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
