import 'dart:async';
import 'dart:io';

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
    'Poppins-SemiBold.ttf',
    'Quicksand-Regular.ttf',
    'Quicksand-Bold.ttf',
  ];
  const logoAsset = 'assets/images/studymate_logo.png';
  final logoBytes = File(logoAsset).readAsBytesSync();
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
          if (asset == logoAsset) return ByteData.sublistView(logoBytes);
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
          body: StreamBuilder<List<Assignment>>(
            stream: assignments.stream,
            builder: (context, snapshot) =>
                AssignmentProgressCard(snapshot: snapshot),
          ),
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
      final splashLogo = tester.widget<Image>(
        find.descendant(
          of: find.byType(SplashScreen),
          matching: find.byType(Image),
        ),
      );
      expect((splashLogo.image as AssetImage).assetName, logoAsset);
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
      final loginLogo = tester.widget<Image>(
        find.descendant(
          of: find.byType(LoginScreen),
          matching: find.byType(Image),
        ),
      );
      expect((loginLogo.image as AssetImage).assetName, logoAsset);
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

  testWidgets('Deadlines and progress follow one ordered assignment stream', (
    tester,
  ) async {
    final assignments = StreamController<List<Assignment>>(sync: true);
    addTearDown(assignments.close);
    int? selectedTab;
    var subscriptions = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DashboardHome(
            name: 'Student',
            onNavigate: (index) => selectedTab = index,
            watchAssignments: () {
              subscriptions++;
              return assignments.stream;
            },
          ),
        ),
      ),
    );

    expect(find.bySemanticsLabel('Loading upcoming deadlines'), findsOneWidget);
    final today = DateTime.now();
    Assignment due(String title, int days, {bool completed = false}) =>
        Assignment(
          id: title,
          title: title,
          subject: 'CSC661',
          description: '',
          dueDate: DateTime(today.year, today.month, today.day + days),
          priority: 'Medium',
          isCompleted: completed,
        );

    final overdue = due('Lab report', -1);
    final dueToday = due('Prototype', 0);
    final tomorrow = due('Demo', 1);
    final later = due('Reflection', 3);
    final completed = due('Finished quiz', -2, completed: true);

    assignments.add([completed, overdue, dueToday, tomorrow, later]);
    await tester.pump();
    expect(find.text('Finished quiz'), findsNothing);
    expect(find.text('Reflection'), findsNothing);
    expect(find.text('20%'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Lab report')).dy,
      lessThan(tester.getTopLeft(find.text('Prototype')).dy),
    );
    expect(
      tester.getTopLeft(find.text('Prototype')).dy,
      lessThan(tester.getTopLeft(find.text('Demo')).dy),
    );
    final dueDate = MaterialLocalizations.of(
      tester.element(find.text('Prototype')),
    ).formatShortDate(dueToday.dueDate);
    expect(find.text('CSC661\nDue $dueDate\nToday'), findsOneWidget);
    expect(find.textContaining('\nOverdue'), findsOneWidget);
    expect(find.textContaining('\nTomorrow'), findsOneWidget);

    // The earliest item is completed, the next item is edited, and a new due
    // date enters the first three. An existing item is then deleted.
    final edited = due('Revised prototype', 0);
    final added = due('Worksheet', 2);
    assignments.add([
      completed,
      due('Lab report', -1, completed: true),
      edited,
      tomorrow,
      added,
      later,
    ]);
    await tester.pump();
    expect(find.text('Lab report'), findsNothing);
    expect(find.text('Prototype'), findsNothing);
    expect(find.text('Revised prototype'), findsOneWidget);
    expect(find.text('Worksheet'), findsOneWidget);
    expect(find.text('2 assignments completed'), findsOneWidget);
    assignments.add([completed, edited, added, later]);
    await tester.pump();
    expect(find.text('Demo'), findsNothing);
    expect(find.text('Reflection'), findsOneWidget);
    expect(find.textContaining('\n3 days left'), findsOneWidget);

    final viewAll = find.text('View All');
    await tester.ensureVisible(viewAll);
    await tester.pump();
    await tester.tap(viewAll);
    expect(selectedTab, 1);
    expect(subscriptions, 1);
  });

  testWidgets('Deadlines retry the stream and show the empty state', (
    tester,
  ) async {
    final first = StreamController<List<Assignment>>(sync: true);
    final retry = StreamController<List<Assignment>>(sync: true);
    addTearDown(first.close);
    addTearDown(retry.close);
    var attempts = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DashboardHome(
            name: 'Student',
            onNavigate: (_) {},
            watchAssignments: () =>
                attempts++ == 0 ? first.stream : retry.stream,
          ),
        ),
      ),
    );

    first.addError(StateError('offline'));
    await tester.pump();
    expect(find.text('Unable to load upcoming assignments.'), findsOneWidget);
    final retryButton = find.text('Retry');
    await tester.ensureVisible(retryButton);
    await tester.pump();
    await tester.tap(retryButton);
    await tester.pump();
    expect(attempts, 2);
    expect(find.bySemanticsLabel('Loading upcoming deadlines'), findsOneWidget);
    retry.add([_assignment('Completed report', completed: true)]);
    await tester.pump();
    expect(find.text('No upcoming assignments yet.'), findsOneWidget);
    expect(find.text('Completed report'), findsNothing);
    expect(find.text('100%'), findsOneWidget);
  });

  testWidgets('splash and login fit a short display with large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 360);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final screen in [const SplashScreen(), const LoginScreen()]) {
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.8)),
            child: child!,
          ),
          home: screen,
        ),
      );
      await tester.pump();
      expect(find.text('Plan. Study. Achieve.'), findsOneWidget);
      expect(tester.takeException(), isNull);
      if (screen is LoginScreen) {
        final google = find.text('Continue with Google');
        await tester.ensureVisible(google);
        await tester.pump();
        expect(google.hitTestable(), findsOneWidget);
      }
    }
  });

  testWidgets('dashboard shortcuts fit narrow screens at large text scale', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final assignments = StreamController<List<Assignment>>(sync: true);
    addTearDown(assignments.close);
    var opens = 0;
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(1.8)),
          child: child!,
        ),
        home: Scaffold(
          body: DashboardHome(
            name: 'Student with a longer display name',
            onNavigate: (_) {},
            onOpenReminders: () => opens++,
            watchAssignments: () => assignments.stream,
          ),
        ),
      ),
    );
    assignments.add([]);
    await tester.pump();
    final reminders = find.text('Reminders');
    await tester.ensureVisible(reminders);
    await tester.pump();
    await tester.tap(reminders);
    expect(opens, 1);
    expect(tester.takeException(), isNull);
  });
}
