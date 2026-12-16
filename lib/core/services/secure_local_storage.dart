import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Secure [LocalStorage] implementation for Supabase Auth sessions.
///
/// Stores the serialized session token in [FlutterSecureStorage] (Android
/// EncryptedSharedPreferences / Keystore) instead of plaintext
/// [SharedPreferences]. On first access, migrates any legacy session stored in
/// [SharedPreferences] under [persistSessionKey] and removes the plaintext copy
/// only after the secure write succeeds.
class SecureLocalStorage extends LocalStorage {
  SecureLocalStorage({
    FlutterSecureStorage? secureStorage,
    Future<SharedPreferences> Function()? sharedPreferencesProvider,
  }) : _secureStorage =
           secureStorage ??
           const FlutterSecureStorage(
             aOptions: AndroidOptions(encryptedSharedPreferences: true),
           ),
       _sharedPreferencesProvider =
           sharedPreferencesProvider ?? SharedPreferences.getInstance;

  final FlutterSecureStorage _secureStorage;
  final Future<SharedPreferences> Function() _sharedPreferencesProvider;

  /// Default Supabase session persistence key used by `supabase_flutter`.
  static const String defaultPersistSessionKey = 'supabase.auth.token';

  bool _migrated = false;

  @override
  Future<void> initialize() async {
    await _migrateLegacySessionIfNeeded();
  }

  @override
  Future<bool> hasAccessToken() async {
    await _migrateLegacySessionIfNeeded();
    final value = await _secureStorage.read(key: defaultPersistSessionKey);
    return value != null && value.isNotEmpty;
  }

  @override
  Future<String?> accessToken() async {
    await _migrateLegacySessionIfNeeded();
    return _secureStorage.read(key: defaultPersistSessionKey);
  }

  @override
  Future<void> persistSession(String persistSessionString) async {
    await _secureStorage.write(
      key: defaultPersistSessionKey,
      value: persistSessionString,
    );
    // Ensure no stale plaintext copy remains if a prior migration didn't run.
    try {
      final prefs = await _sharedPreferencesProvider();
      if (prefs.containsKey(defaultPersistSessionKey)) {
        await prefs.remove(defaultPersistSessionKey);
      }
    } catch (e) {
      debugPrint('SecureLocalStorage: failed to clean legacy prefs key: $e');
    }
  }

  @override
  Future<void> removePersistedSession() async {
    await _secureStorage.delete(key: defaultPersistSessionKey);
    try {
      final prefs = await _sharedPreferencesProvider();
      if (prefs.containsKey(defaultPersistSessionKey)) {
        await prefs.remove(defaultPersistSessionKey);
      }
    } catch (e) {
      debugPrint('SecureLocalStorage: failed to remove legacy prefs key: $e');
    }
  }

  Future<void> _migrateLegacySessionIfNeeded() async {
    if (_migrated) return;
    _migrated = true;

    try {
      final existingSecure = await _secureStorage.read(
        key: defaultPersistSessionKey,
      );
      final prefs = await _sharedPreferencesProvider();
      final legacyValue = prefs.getString(defaultPersistSessionKey);

      if (legacyValue != null && legacyValue.isNotEmpty) {
        if (existingSecure == null || existingSecure.isEmpty) {
          await _secureStorage.write(
            key: defaultPersistSessionKey,
            value: legacyValue,
          );
        }
        // Only remove legacy plaintext key after confirming secure write succeeded.
        final verified = await _secureStorage.read(
          key: defaultPersistSessionKey,
        );
        if (verified != null && verified.isNotEmpty) {
          await prefs.remove(defaultPersistSessionKey);
        }
      }
    } catch (e) {
      debugPrint('SecureLocalStorage: legacy session migration error: $e');
    }
  }
}
