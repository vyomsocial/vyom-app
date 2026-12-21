import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../ai/ai_consent_manager.dart';
import '../constants/supabase_constants.dart';
import '../routes/route_names.dart';
import 'billing_service.dart';
import 'call_push_notification_service.dart';
import 'profile_service.dart';
import 'secure_local_storage.dart';

class AuthService {
  AuthService._();
  static final AuthService instance = AuthService._();
  static StreamSubscription<AuthState>? _authStateSub;
  bool _isPasswordRecoveryPending = false;
  bool get isPasswordRecoveryPending => _isPasswordRecoveryPending;

  void clearPasswordRecovery() {
    _isPasswordRecoveryPending = false;
  }

  static final GoogleSignIn _googleSignIn = GoogleSignIn(
    serverClientId: SupabaseConstants.googleWebClientId,
    scopes: const ['email', 'profile'],
  );

  SupabaseClient get client => Supabase.instance.client;

  User? get currentUser {
    try {
      return client.auth.currentUser;
    } catch (_) {
      return null;
    }
  }

  Session? get currentSession {
    try {
      return client.auth.currentSession;
    } catch (_) {
      return null;
    }
  }

  bool get isAuthenticated {
    try {
      return currentSession != null;
    } catch (_) {
      return false;
    }
  }

  Stream<AuthState>? get onAuthStateChange {
    try {
      return client.auth.onAuthStateChange;
    } catch (_) {
      return null;
    }
  }

  /// Initialize Supabase Flutter SDK
  static Future<void> initialize() async {
    // ignore: deprecated_member_use
    await Supabase.initialize(
      url: SupabaseConstants.supabaseUrl,
      // ignore: deprecated_member_use
      anonKey: SupabaseConstants.supabaseAnonKey,
      authOptions: FlutterAuthClientOptions(
        authFlowType: AuthFlowType.pkce,
        localStorage: SecureLocalStorage(),
      ),
    );
    instance._ensureAuthStateListener();
  }

  void _ensureAuthStateListener() {
    _authStateSub?.cancel();
    _authStateSub = onAuthStateChange?.listen(handleAuthStateChange);
  }

  @visibleForTesting
  void handleAuthStateChange(AuthState authState) {
    if (authState.event == AuthChangeEvent.passwordRecovery) {
      _isPasswordRecoveryPending = true;
      final navigator = CallPushNotificationService.navigatorKey.currentState;
      if (navigator != null) {
        unawaited(
          navigator.pushNamedAndRemoveUntil(
            RouteNames.resetPassword,
            (_) => false,
          ),
        );
      }
    } else if (authState.event == AuthChangeEvent.signedOut) {
      _isPasswordRecoveryPending = false;
      resetUserSessionCaches();
    }
  }

  /// Sign In with Email & Password
  Future<AuthResponse> signInWithEmail({
    required String email,
    required String password,
  }) async {
    return await client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
  }

  /// Sign Up with Email & Password
  Future<AuthResponse> signUpWithEmail({
    required String email,
    required String password,
    String? fullName,
  }) async {
    return await client.auth.signUp(
      email: email.trim(),
      password: password,
      data: fullName != null && fullName.isNotEmpty
          ? {'full_name': fullName.trim()}
          : null,
    );
  }

  /// Sign In with Google via native GoogleSignIn and Supabase ID Token exchange
  Future<AuthResponse?> signInWithGoogle() async {
    final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
    if (googleUser == null) {
      // User canceled the sign-in flow
      return null;
    }

    final GoogleSignInAuthentication googleAuth =
        await googleUser.authentication;
    final idToken = googleAuth.idToken;
    final accessToken = googleAuth.accessToken;

    if (idToken == null || idToken.isEmpty) {
      throw const AuthException(
        'Google Sign-In did not return an ID token. Verify the Web OAuth client ID and Android SHA-1 configuration.',
      );
    }

    return await client.auth.signInWithIdToken(
      provider: OAuthProvider.google,
      idToken: idToken,
      accessToken: accessToken,
    );
  }

  /// Clears in-memory user-scoped singleton caches on sign-out, session expiry,
  /// or account switch so User A data cannot leak into User B's session.
  @visibleForTesting
  static void resetUserSessionCaches() {
    ProfileService.instance.resetSession();
    AiConsentManager.instance.resetSession();
    BillingService.instance.resetSession();
  }

  /// Sign Out from Supabase and Google Session
  Future<void> signOut() async {
    _isPasswordRecoveryPending = false;
    resetUserSessionCaches();
    try {
      await CallPushNotificationService.instance.unregisterCurrentToken();
    } catch (error) {
      debugPrint(
        'Call notification token cleanup failed (${error.runtimeType}).',
      );
    }
    try {
      if (await _googleSignIn.isSignedIn()) {
        await _googleSignIn.signOut();
      }
    } catch (e) {
      debugPrint('Google signout notice: $e');
    }
    try {
      await client.auth.signOut();
    } catch (e) {
      debugPrint('Supabase signout failed: $e');
      rethrow;
    }
    await _clearUserScopedPreferences();
  }

  /// Clears user-scoped cached preferences on sign-out while preserving
  /// device-level UI preferences such as theme mode.
  Future<void> _clearUserScopedPreferences() async {
    const preservedKeys = <String>{
      'theme_mode',
      'vyom_theme_mode',
      'app_theme_mode',
    };
    try {
      final prefs = await SharedPreferences.getInstance();
      final keys = prefs.getKeys().toList(growable: false);
      for (final key in keys) {
        if (!preservedKeys.contains(key)) {
          await prefs.remove(key);
        }
      }
    } catch (e) {
      debugPrint('Failed to clear user preferences on signout: $e');
    }
  }

  /// Password Reset Email
  Future<void> sendPasswordReset(String email) async {
    await client.auth.resetPasswordForEmail(
      email.trim(),
      redirectTo: SupabaseConstants.authRedirectUri,
    );
  }

  /// Update password during an active recovery or authenticated session.
  Future<UserResponse> updatePassword(String newPassword) async {
    final response = await client.auth.updateUser(
      UserAttributes(password: newPassword),
    );
    _isPasswordRecoveryPending = false;
    return response;
  }
}
