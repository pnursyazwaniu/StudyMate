import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../logic/app_lock.dart';
import '../services/assignment_notifications.dart';
import 'app_lock_gate.dart';
import 'dashboard_screen.dart';
import 'login_screen.dart';
import 'splash_screen.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key, this.authStates, this.signedInBuilder});

  final Stream<User?>? authStates;
  final Widget Function(User user)? signedInBuilder;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late final Stream<User?> _authStates;
  late final Timer _splashTimer;
  bool _showLaunchSplash = true;
  late final _appLock = AppLock();

  @override
  void initState() {
    super.initState();
    _authStates = widget.authStates ?? FirebaseAuth.instance.authStateChanges();
    _splashTimer = Timer(const Duration(seconds: 2), () {
      setState(() => _showLaunchSplash = false);
    });
  }

  @override
  void dispose() {
    _splashTimer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: _authStates,
      builder: (context, snapshot) {
        if (_showLaunchSplash) {
          return const SplashScreen();
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (snapshot.hasError) {
          return const Scaffold(
            body: Center(child: Text('Unable to check login status.')),
          );
        }

        final user = snapshot.data;
        if (user != null) {
          return widget.signedInBuilder?.call(user) ??
              AppLockGate(
                key: ValueKey(user.uid),
                isEnabled: () => _appLock.isEnabled(user.uid),
                authenticate: () => _appLock.authenticate('Unlock StudyMate'),
                onLogout: () async {
                  if (AssignmentNotifications.supported) {
                    await AssignmentNotifications.instance.cancelUser(user.uid);
                  }
                  await FirebaseAuth.instance.signOut();
                },
                dashboard: DashboardScreen(key: ValueKey(user.uid)),
              );
        }

        return const LoginScreen();
      },
    );
  }
}
