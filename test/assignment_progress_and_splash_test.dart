import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studymate/models/assignment_model.dart';
import 'package:studymate/screens/auth_gate.dart';
import 'package:studymate/screens/dashboard_screen.dart';
import 'package:studymate/screens/login_screen.dart';
import 'package:studymate/screens/splash_screen.dart';

class _SignedInUser extends Fake implements User {}

Assignment _assignment(String title, {bool completed = false}) => Assignment(
  id: title,
  title: title,
  subject: 'CSC661',
  description: '',
  dueDate: DateTime(2026, 12, 31),
  priority: 'Medium',
  isCompleted: completed,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // The real screens use Google Fonts. Stub font assets for offline tests.
  const fontAssets = [
    'Pacifico-Regular.ttf',
    'Poppins-Regular.ttf',
    'Poppins-Medium.ttf',
    'Poppins-Bold.ttf',
    'Quicksand-Regular.ttf',
    'Quicksand-Bold.ttf',
  ];
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMessageHandler('flutter/assets', (message) async {
          final asset = const StringCodec().decodeMessage(message);
          if (asset == 'AssetManifest.bin') {
            return const StandardMessageCodec().encodeMessage({
              for (final font in fontAssets)
                font: [
                  {'asset': font},
                ],
            });
          }
          if (fontAssets.contains(asset)) return ByteData(0);
          return null;
        });
  });

  testWidgets('Progress follows assignment snapshots after each change', (
    tester,
  ) async {
    final assignments = StreamController<List<Assignment>>(sync: true);
    addTearDown(assignments.close);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AssignmentProgressCard(assignments: assignments.stream),
        ),
      ),
    );
    expect(find.text('Loading assignments…'), findsOneWidget);

    Future<void> check(
      List<Assignment> items,
      String percentage,
      int count,
      double ratio,
    ) async {
      assignments.add(items);
      await tester.pump();
      expect(find.text(percentage), findsOneWidget);
      expect(find.text('$count assignments completed'), findsOneWidget);
      expect(
        tester
            .widget<LinearProgressIndicator>(
              find.byType(LinearProgressIndicator),
            )
            .value,
        ratio,
      );
    }

    final first = _assignment('Report');
    final completed = _assignment('Report', completed: true);
    final second = _assignment('Slides');
    await check([], '0%', 0, 0);
    await check([first], '0%', 0, 0); // Add.
    await check([completed], '100%', 1, 1); // Tick.
    await check([completed, second], '50%', 1, 0.5); // Add another.
    await check([completed, _assignment('Edited slides')], '50%', 1, 0.5);
    await check([first, second], '0%', 0, 0); // Untick.
    await check([completed, second], '50%', 1, 0.5);
    await check([second], '0%', 0, 0); // Delete completed.
    await check([], '0%', 0, 0); // Delete last.
    assignments.addError(StateError('offline'));
    await tester.pump();
    expect(find.text('Unable to load assignment progress'), findsOneWidget);
  });

  for (final signedIn in [true, false]) {
    testWidgets('Launch splash lasts two seconds (signed in: $signedIn)', (
      tester,
    ) async {
      final auth = StreamController<User?>();
      addTearDown(auth.close);
      await tester.pumpWidget(
        MaterialApp(
          home: AuthGate(
            authStates: auth.stream,
            signedInBuilder: (_) => const Text('Signed in'),
          ),
        ),
      );
      auth.add(signedIn ? _SignedInUser() : null);
      await tester.pump();
      expect(find.byType(SplashScreen), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 1999));
      expect(find.byType(SplashScreen), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 1));
      expect(find.byType(SplashScreen), findsNothing);
      if (signedIn) {
        expect(find.text('Signed in'), findsOneWidget);
        auth.add(null);
        await tester.pump();
      }
      expect(find.byType(LoginScreen), findsOneWidget);
    });
  }

  testWidgets('Launch splash ends on time when auth is still loading', (
    tester,
  ) async {
    final auth = StreamController<User?>(sync: true);
    addTearDown(auth.close);
    await tester.pumpWidget(
      MaterialApp(home: AuthGate(authStates: auth.stream)),
    );
    await tester.pump(const Duration(seconds: 2));
    expect(find.byType(SplashScreen), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    auth.add(null);
    await tester.pump();
    expect(find.byType(LoginScreen), findsOneWidget);
  });
}
