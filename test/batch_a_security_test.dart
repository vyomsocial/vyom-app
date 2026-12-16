import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vyom/core/services/auth_service.dart';
import 'package:vyom/core/services/billing_service.dart';
import 'package:vyom/core/services/profile_service.dart';
import 'package:vyom/core/services/secure_local_storage.dart';

class _InMemorySecureStorage extends FlutterSecureStorage {
  _InMemorySecureStorage({this.failWrite = false});

  final bool failWrite;
  final Map<String, String> _store = <String, String>{};

  @override
  Future<void> write({
    required String key,
    required String? value,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (failWrite) {
      throw PlatformException(
        code: 'write_failed',
        message: 'Simulated write error',
      );
    }
    if (value == null) {
      _store.remove(key);
    } else {
      _store[key] = value;
    }
  }

  @override
  Future<String?> read({
    required String key,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    return _store[key];
  }

  @override
  Future<void> delete({
    required String key,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    _store.remove(key);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Batch A Security & Storage', () {
    test('SecureLocalStorage persists, reads, and removes sessions', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final secure = _InMemorySecureStorage();
      final storage = SecureLocalStorage(secureStorage: secure);

      await storage.initialize();
      expect(await storage.hasAccessToken(), isFalse);
      expect(await storage.accessToken(), isNull);

      await storage.persistSession('{"access_token":"tok_123"}');
      expect(await storage.hasAccessToken(), isTrue);
      expect(await storage.accessToken(), '{"access_token":"tok_123"}');

      await storage.removePersistedSession();
      expect(await storage.hasAccessToken(), isFalse);
      expect(await storage.accessToken(), isNull);
    });

    test('SecureLocalStorage migrates legacy SharedPreferences session and removes plaintext key', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        SecureLocalStorage.defaultPersistSessionKey:
            '{"access_token":"legacy_tok"}',
      });
      final secure = _InMemorySecureStorage();
      final storage = SecureLocalStorage(secureStorage: secure);

      await storage.initialize();

      expect(await storage.hasAccessToken(), isTrue);
      expect(await storage.accessToken(), '{"access_token":"legacy_tok"}');

      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.containsKey(SecureLocalStorage.defaultPersistSessionKey),
        isFalse,
      );
    });

    test(
      'SecureLocalStorage preserves legacy key if secure write fails',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{
          SecureLocalStorage.defaultPersistSessionKey:
              '{"access_token":"legacy_tok"}',
        });
        final secure = _InMemorySecureStorage(failWrite: true);
        final storage = SecureLocalStorage(secureStorage: secure);

        await storage.initialize();

        final prefs = await SharedPreferences.getInstance();
        expect(
          prefs.getString(SecureLocalStorage.defaultPersistSessionKey),
          '{"access_token":"legacy_tok"}',
        );
      },
    );

    test('AndroidManifest disables allowBackup', () {
      final manifest = File('android/app/src/main/AndroidManifest.xml')
          .readAsStringSync();
      expect(manifest.contains('android:allowBackup="false"'), isTrue);
    });

    test('AuthService.resetUserSessionCaches clears User A profile and entitlement state before User B', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      await ProfileService.instance.loadCompleteProfile('user-a');
      expect(ProfileService.instance.cachedProfile, isNotNull);

      AuthService.resetUserSessionCaches();

      expect(ProfileService.instance.cachedProfile, isNull);
      expect(ProfileService.instance.cachedProgress, isNull);
      expect(BillingService.instance.isPremium, isFalse);
      expect(BillingService.instance.entitlement.tier, 'free');
    });
  });
}
