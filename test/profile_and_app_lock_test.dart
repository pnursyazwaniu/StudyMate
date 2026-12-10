import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:studymate/logic/app_lock.dart';
import 'package:studymate/models/study_profile.dart';
import 'package:studymate/screens/app_lock_gate.dart';

class _FakePreferences extends Fake implements SharedPreferencesAsync {
  final values = <String, bool>{};

  @override
  Future<bool?> getBool(String key) async => values[key];

  @override
  Future<void> setBool(String key, bool value) async {
    values[key] = value;
  }
}

class _FakeAuthentication extends Fake implements LocalAuthentication {
  bool verified = false;

  @override
  Future<bool> isDeviceSupported() async => true;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #authenticate) return Future.value(verified);
    return super.noSuchMethod(invocation);
  }
}

void main() {
  test(
    'profile persists only trimmed StudyMate name and an allowed semester',
    () {
      const profile = StudyProfile(
        displayName: '   Aina  ',
        currentSemester: 6,
      );
      expect(profile.toMap(), {'displayName': 'Aina', 'currentSemester': 6});
      expect(StudyProfile.fromMap(profile.toMap())?.displayName, 'Aina');
      expect(
        StudyProfile.fromMap({'displayName': 'Aina', 'currentSemester': 8}),
        isNull,
      );
      expect(StudyProfile.validateName('   '), isNotNull);
      expect(StudyProfile.validateName('x' * 61), isNotNull);
      expect(StudyProfile.isValidSemester(1), isTrue);
      expect(StudyProfile.isValidSemester(7), isTrue);
      expect(StudyProfile.isValidSemester(null), isFalse);
    },
  );

  test('App Lock is off by default and changes only after verification for the UID', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final auth = _FakeAuthentication();
    final prefs = _FakePreferences();
    final lock = AppLock(auth: auth, preferences: prefs);

    expect(await lock.isEnabled('first'), isFalse);
    expect(await lock.setEnabled('first', true), isNotNull);
    expect(prefs.values, isEmpty);
    auth.verified = true;
    expect(await lock.setEnabled('first', true), isNull);
    expect(await lock.isEnabled('first'), isTrue);
    expect(await lock.isEnabled('second'), isFalse);
    auth.verified = false;
    expect(await lock.setEnabled('first', false), isNotNull);
    expect(await lock.isEnabled('first'), isTrue);
    auth.verified = true;
    expect(await lock.setEnabled('first', false), isNull);
    expect(await lock.isEnabled('first'), isFalse);
  });

  testWidgets(
    'a cancelled unlock blocks Dashboard, offers Logout and can retry',
    (tester) async {
      var attempts = 0;
      var loggedOut = false;
      await tester.pumpWidget(
        MaterialApp(
          home: AppLockGate(
            isEnabled: () async => true,
            authenticate: () async =>
                ++attempts == 1 ? 'Authentication was cancelled.' : null,
            onLogout: () async {
              loggedOut = true;
            },
            dashboard: const Text('Dashboard'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Authentication was cancelled.'), findsOneWidget);
      expect(find.text('Dashboard'), findsNothing);
      await tester.tap(find.text('Logout'));
      await tester.pumpAndSettle();
      expect(loggedOut, isTrue);
      expect(find.text('Dashboard'), findsNothing);
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Dashboard'), findsOneWidget);
      expect(attempts, 2);
    },
  );

  testWidgets('failed preference read stays locked', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: AppLockGate(
          isEnabled: () async => throw StateError('unavailable'),
          authenticate: () async => null,
          onLogout: () async {},
          dashboard: const Text('Dashboard'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Dashboard'), findsNothing);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Logout'), findsOneWidget);
  });

  testWidgets('App Lock off opens Dashboard without prompting', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: AppLockGate(
          isEnabled: () async => false,
          authenticate: () async => throw StateError('unexpected prompt'),
          onLogout: () async {},
          dashboard: const Text('Dashboard'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Dashboard'), findsOneWidget);
  });
}
