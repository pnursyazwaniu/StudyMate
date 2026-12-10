import 'package:flutter/foundation.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppLock {
  AppLock({LocalAuthentication? auth, SharedPreferencesAsync? preferences})
    : _auth = auth ?? LocalAuthentication(),
      _preferences = preferences ?? SharedPreferencesAsync();

  final LocalAuthentication _auth;
  final SharedPreferencesAsync _preferences;

  static bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  String _key(String uid) => 'studymate.app_lock.$uid';

  Future<bool> isEnabled(String uid) async =>
      supported && (await _preferences.getBool(_key(uid)) ?? false);

  /// Returns an explanation on failure or cancellation, and null on success.
  Future<String?> authenticate(String reason) async {
    if (!supported) {
      return 'App Lock is available on supported Android devices.';
    }
    try {
      if (!await _auth.isDeviceSupported()) {
        return await _auth.canCheckBiometrics
            ? 'Set up a screen lock or enrol a fingerprint in Android Settings.'
            : 'This device does not support secure device authentication.';
      }
      final verified = await _auth.authenticate(
        localizedReason: reason,
        biometricOnly: false,
      );
      return verified ? null : 'Authentication was not completed.';
    } on LocalAuthException catch (error) {
      return switch (error.code) {
        LocalAuthExceptionCode.noBiometricsEnrolled ||
        LocalAuthExceptionCode.noCredentialsSet =>
          'Set up a screen lock or enrol a fingerprint in Android Settings.',
        LocalAuthExceptionCode.userCanceled ||
        LocalAuthExceptionCode.systemCanceled =>
          'Authentication was cancelled.',
        _ => 'Device authentication is unavailable. Please try again.',
      };
    } catch (_) {
      return 'Device authentication is unavailable. Please try again.';
    }
  }

  Future<String?> setEnabled(String uid, bool enabled) async {
    final error = await authenticate(
      enabled
          ? 'Verify to enable StudyMate App Lock'
          : 'Verify to disable StudyMate App Lock',
    );
    if (error != null) return error;
    try {
      await _preferences.setBool(_key(uid), enabled);
      return null;
    } catch (_) {
      return 'Unable to save the App Lock setting. Please try again.';
    }
  }
}
