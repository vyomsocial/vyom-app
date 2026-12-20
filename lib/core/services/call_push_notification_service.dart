import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../routes/route_names.dart';

const _incomingCallChannelId = 'vyom_incoming_calls';
const _datingMatchChannelId = 'vyom_dating_matches';

@pragma('vm:entry-point')
Future<void> handleCallPushBackgroundMessage(RemoteMessage message) async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();

  final messageType = message.data['type'];
  final callId = message.data['callId']?.toString();
  if (messageType != 'dating_match' && (callId == null || callId.isEmpty)) {
    return;
  }

  final notifications = FlutterLocalNotificationsPlugin();
  await notifications.initialize(
    const InitializationSettings(
      android: AndroidInitializationSettings('ic_stat_call'),
    ),
  );
  final androidNotifications = notifications
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();
  await androidNotifications?.createNotificationChannel(
    const AndroidNotificationChannel(
      _incomingCallChannelId,
      'Incoming calls',
      description: 'Notifications for incoming VYOM voice and video calls.',
      importance: Importance.max,
      playSound: true,
      enableVibration: true,
    ),
  );

  await androidNotifications?.createNotificationChannel(
    const AndroidNotificationChannel(
      _datingMatchChannelId,
      'Dating matches',
      description: 'Private notifications about mutual VYOM matches.',
      importance: Importance.defaultImportance,
      playSound: true,
    ),
  );

  if (messageType == 'dating_match') {
    final matchId = message.data['matchId']?.toString();
    if (matchId == null || matchId.isEmpty) return;
    await notifications.show(
      _matchNotificationId(matchId),
      'New match',
      'You have a new mutual match on VYOM.',
      const NotificationDetails(
        android: AndroidNotificationDetails(
          _datingMatchChannelId,
          'Dating matches',
          channelDescription:
              'Private notifications about mutual VYOM matches.',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
          autoCancel: true,
          onlyAlertOnce: true,
        ),
      ),
      payload: 'swipe-match:$matchId',
    );
    return;
  }
  if (message.data['type'] == 'incoming_call_cancelled') {
    if (callId == null || callId.isEmpty) return;
    await notifications.cancel(_notificationId(callId));
    return;
  }
  if (message.data['type'] != 'incoming_call') return;
  if (callId == null || callId.isEmpty) return;

  final isVideo = message.data['callType'] == 'video';
  final callerName = message.data['callerName']?.toString().trim();
  await notifications.show(
    _notificationId(callId),
    '${isVideo ? 'Video' : 'Voice'} call',
    callerName == null || callerName.isEmpty
        ? 'Someone is calling you on VYOM.'
        : '$callerName is calling you on VYOM.',
    const NotificationDetails(
      android: AndroidNotificationDetails(
        _incomingCallChannelId,
        'Incoming calls',
        channelDescription:
            'Notifications for incoming VYOM voice and video calls.',
        importance: Importance.max,
        priority: Priority.max,
        timeoutAfter: 45_000,
        autoCancel: true,
        onlyAlertOnce: true,
      ),
    ),
    payload: callId,
  );
}

int _notificationId(String callId) {
  final prefix = callId.replaceAll('-', '');
  final prefixLength = prefix.length < 8 ? prefix.length : 8;
  return int.tryParse(prefix.substring(0, prefixLength), radix: 16) ??
      callId.hashCode & 0x7fffffff;
}

int _matchNotificationId(String matchId) {
  final normalizedId = matchId.replaceAll('-', '');
  final prefixLength = normalizedId.length < 8 ? normalizedId.length : 8;
  return int.tryParse(normalizedId.substring(0, prefixLength), radix: 16) ??
      matchId.hashCode & 0x7fffffff;
}

class CallPushNotificationService {
  CallPushNotificationService._();

  static final CallPushNotificationService instance =
      CallPushNotificationService._();
  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();

  final ValueNotifier<int> incomingCallTapVersion = ValueNotifier(0);
  StreamSubscription<RemoteMessage>? _foregroundSubscription;
  StreamSubscription<RemoteMessage>? _openedSubscription;
  StreamSubscription<String>? _registeredSubscription;
  StreamSubscription<AuthState>? _authSubscription;
  String? _pendingCallId;
  String? _registeredToken;
  String? _registeredUserId;
  bool _initialized = false;
  bool _registeringToken = false;
  bool _requestingRegistration = false;

  String? get pendingCallId => _pendingCallId;

  Future<void> initialize() async {
    if (_initialized || defaultTargetPlatform != TargetPlatform.android) return;

    try {
      await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(handleCallPushBackgroundMessage);

      final notifications = FlutterLocalNotificationsPlugin();
      await notifications.initialize(
        const InitializationSettings(
          android: AndroidInitializationSettings('ic_stat_call'),
        ),
        onDidReceiveNotificationResponse: _handleNotificationResponse,
      );
      final androidNotifications = notifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await androidNotifications?.createNotificationChannel(
        const AndroidNotificationChannel(
          _incomingCallChannelId,
          'Incoming calls',
          description: 'Notifications for incoming VYOM voice and video calls.',
          importance: Importance.max,
          playSound: true,
          enableVibration: true,
        ),
      );
      await androidNotifications?.createNotificationChannel(
        const AndroidNotificationChannel(
          _datingMatchChannelId,
          'Dating matches',
          description: 'Private notifications about mutual VYOM matches.',
          importance: Importance.defaultImportance,
          playSound: true,
        ),
      );

      _foregroundSubscription = FirebaseMessaging.onMessage.listen(
        _handleForegroundMessage,
        onError: (Object error) {
          debugPrint(
            'Foreground call notification failed (${error.runtimeType}).',
          );
        },
      );
      _openedSubscription = FirebaseMessaging.onMessageOpenedApp.listen(
        _handleMessageTap,
        onError: (Object error) {
          debugPrint('Call notification tap failed (${error.runtimeType}).');
        },
      );
      _registeredSubscription = FirebaseMessaging.instance.onRegistered.listen(
        (token) => unawaited(_registerToken(token)),
        onError: (Object error) {
          debugPrint(
            'Call notification token refresh failed (${error.runtimeType}).',
          );
        },
      );
      _authSubscription = Supabase.instance.client.auth.onAuthStateChange
          .listen((state) {
            if (state.session != null) {
              unawaited(_registerToken());
            }
          });

      final launchDetails = await notifications
          .getNotificationAppLaunchDetails();
      final launchCallId = launchDetails?.notificationResponse?.payload?.trim();
      if (launchDetails?.didNotificationLaunchApp == true &&
          launchCallId != null &&
          launchCallId.isNotEmpty) {
        if (launchCallId.startsWith('swipe-match:')) {
          _openSwipeMatches();
        } else {
          _handleCallTap(launchCallId);
        }
      }

      final initialMessage = await FirebaseMessaging.instance
          .getInitialMessage();
      if (initialMessage != null) _handleMessageTap(initialMessage);
      _initialized = true;

      if (Supabase.instance.client.auth.currentUser != null) {
        unawaited(_registerToken());
      }
    } catch (error) {
      await _foregroundSubscription?.cancel();
      await _openedSubscription?.cancel();
      await _registeredSubscription?.cancel();
      await _authSubscription?.cancel();
      _foregroundSubscription = null;
      _openedSubscription = null;
      _registeredSubscription = null;
      _authSubscription = null;
      _initialized = false;
      debugPrint(
        'Call notifications could not initialize (${error.runtimeType}).',
      );
    }
  }

  void _handleForegroundMessage(RemoteMessage message) {
    final type = message.data['type'];
    if (type == 'dating_match') {
      final matchId = message.data['matchId']?.toString();
      if (matchId != null && matchId.isNotEmpty) {
        unawaited(_showDatingMatchNotification(matchId));
      }
      return;
    }
    final callId = message.data['callId']?.toString();
    if (callId == null || callId.isEmpty) return;
    if (type == 'incoming_call_cancelled') {
      unawaited(dismissIncomingCall(callId));
    } else if (type == 'incoming_call') {
      _queueIncomingCall(callId);
    }
  }

  void _handleMessageTap(RemoteMessage message) {
    if (message.data['type'] == 'dating_match') {
      _openSwipeMatches();
      return;
    }
    if (message.data['type'] != 'incoming_call') return;
    final callId = message.data['callId']?.toString();
    if (callId == null || callId.isEmpty) return;
    _handleCallTap(callId);
  }

  void _handleNotificationResponse(NotificationResponse response) {
    final payload = response.payload?.trim();
    if (payload?.startsWith('swipe-match:') == true) {
      _openSwipeMatches();
      return;
    }
    final callId = payload;
    if (callId == null || callId.isEmpty) return;
    _handleCallTap(callId);
  }

  void _handleCallTap(String callId) {
    if (Supabase.instance.client.auth.currentUser == null) return;
    _queueIncomingCall(callId);

    final navigator = navigatorKey.currentState;
    if (navigator == null) return;
    navigator.popUntil((route) => route.isFirst);
  }

  Future<void> _showDatingMatchNotification(String matchId) async {
    await FlutterLocalNotificationsPlugin().show(
      _matchNotificationId(matchId),
      'New match',
      'You have a new mutual match on VYOM.',
      const NotificationDetails(
        android: AndroidNotificationDetails(
          _datingMatchChannelId,
          'Dating matches',
          channelDescription:
              'Private notifications about mutual VYOM matches.',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
          autoCancel: true,
          onlyAlertOnce: true,
        ),
      ),
      payload: 'swipe-match:$matchId',
    );
  }

  void _openSwipeMatches() {
    if (Supabase.instance.client.auth.currentUser == null) return;
    final navigator = navigatorKey.currentState;
    if (navigator != null) {
      navigator.pushNamed(RouteNames.vyomSwipeMatches);
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (Supabase.instance.client.auth.currentUser == null) return;
      navigatorKey.currentState?.pushNamed(RouteNames.vyomSwipeMatches);
    });
  }

  void _queueIncomingCall(String callId) {
    _pendingCallId = callId;
    incomingCallTapVersion.value++;
  }

  void clearPendingCall(String callId) {
    if (_pendingCallId == callId) _pendingCallId = null;
  }

  Future<void> dismissIncomingCall(String callId) async {
    if (_pendingCallId == callId) _pendingCallId = null;
    if (defaultTargetPlatform != TargetPlatform.android || !_initialized) {
      return;
    }
    await FlutterLocalNotificationsPlugin().cancel(_notificationId(callId));
  }

  static const String _persistedTokenKey = 'vyom_call_push_token';
  static const String _persistedUidKey = 'vyom_call_push_uid';
  static const String _pendingUnregisterTokenKey =
      'vyom_pending_unregister_call_push_token';
  static const String _pendingUnregisterUidKey =
      'vyom_pending_unregister_call_push_uid';
  int _tokenEpoch = 0;

  @visibleForTesting
  String? get registeredTokenForTest => _registeredToken;

  @visibleForTesting
  String? get registeredUserIdForTest => _registeredUserId;

  @visibleForTesting
  void resetForTesting() {
    _tokenEpoch++;
    _registeredToken = null;
    _registeredUserId = null;
    _pendingCallId = null;
    _registeringToken = false;
    _requestingRegistration = false;
  }

  Future<void> _persistRegisteredToken(String token, String userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_persistedTokenKey, token);
      await prefs.setString(_persistedUidKey, userId);
    } catch (_) {}
  }

  Future<void> _clearPersistedTokenIfOwned(String userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getString(_persistedUidKey) == userId) {
        await prefs.remove(_persistedTokenKey);
        await prefs.remove(_persistedUidKey);
      }
    } catch (_) {}
  }

  @visibleForTesting
  Future<void> registerTokenForUser({
    required String userId,
    required String token,
    required Future<void> Function(String token) rpcRegister,
    Future<void> Function(String token)? rpcUnregister,
  }) async {
    if (userId.isEmpty || token.isEmpty) return;
    final epoch = ++_tokenEpoch;

    if (_registeredToken == token && _registeredUserId == userId) {
      return;
    }

    if (_registeredToken != null &&
        _registeredToken != token &&
        _registeredUserId == userId &&
        rpcUnregister != null) {
      try {
        await rpcUnregister(_registeredToken!);
      } catch (_) {}
    }

    final prefs = await SharedPreferences.getInstance();
    final pendingUnregister = prefs.getString(_pendingUnregisterTokenKey);
    if (pendingUnregister != null &&
        pendingUnregister.isNotEmpty &&
        pendingUnregister != token &&
        rpcUnregister != null) {
      try {
        await rpcUnregister(pendingUnregister);
        await prefs.remove(_pendingUnregisterTokenKey);
        await prefs.remove(_pendingUnregisterUidKey);
      } catch (_) {}
    }

    await rpcRegister(token);
    if (epoch != _tokenEpoch) return;
    _registeredToken = token;
    _registeredUserId = userId;
    await _persistRegisteredToken(token, userId);
  }

  @visibleForTesting
  Future<void> unregisterTokenForUser({
    required String userId,
    required Future<void> Function(String token) rpcUnregister,
    Future<void> Function()? fcmUnregister,
  }) async {
    if (userId.isEmpty) return;
    final epoch = ++_tokenEpoch;
    final prefs = await SharedPreferences.getInstance();

    final pendingToken = prefs.getString(_pendingUnregisterTokenKey);
    final pendingUid = prefs.getString(_pendingUnregisterUidKey);
    final activeToken = (_registeredUserId != null && _registeredToken != null)
        ? _registeredToken
        : prefs.getString(_persistedTokenKey);
    final activeUid = _registeredUserId ?? prefs.getString(_persistedUidKey);

    if (pendingToken != null &&
        pendingToken.isNotEmpty &&
        (pendingUid == null || pendingUid == userId)) {
      // Never unregister a token that is now actively owned by a different user.
      final ownedByOtherActiveUser =
          activeToken == pendingToken &&
          activeUid != null &&
          activeUid != userId;
      if (!ownedByOtherActiveUser) {
        try {
          await rpcUnregister(pendingToken);
          await prefs.remove(_pendingUnregisterTokenKey);
          await prefs.remove(_pendingUnregisterUidKey);
        } catch (_) {}
      }
    }

    String? token = _registeredUserId == userId ? _registeredToken : null;
    if (token == null || token.isEmpty) {
      final persistedUid = prefs.getString(_persistedUidKey);
      final persistedToken = prefs.getString(_persistedTokenKey);
      if (persistedUid != null &&
          persistedUid == userId &&
          persistedToken != null &&
          persistedToken.isNotEmpty) {
        token = persistedToken;
      }
    }

    if (token == null || token.isEmpty) {
      return;
    }

    try {
      await rpcUnregister(token);
      if (prefs.getString(_pendingUnregisterTokenKey) == token) {
        await prefs.remove(_pendingUnregisterTokenKey);
        await prefs.remove(_pendingUnregisterUidKey);
      }
    } catch (error) {
      await prefs.setString(_pendingUnregisterTokenKey, token);
      await prefs.setString(_pendingUnregisterUidKey, userId);
      debugPrint(
        'Queued FCM token unregister for retry (${error.runtimeType}).',
      );
    }

    if (fcmUnregister != null) {
      try {
        await fcmUnregister();
      } catch (error) {
        debugPrint(
          'Could not unregister local FCM token on sign-out (${error.runtimeType}).',
        );
      }
    }

    // Prevent stale async unregister from wiping a newer registration.
    if (epoch != _tokenEpoch) return;
    if (_registeredUserId == userId) {
      _registeredToken = null;
      _registeredUserId = null;
    }
    await _clearPersistedTokenIfOwned(userId);
  }

  Future<void> unregisterCurrentToken() async {
    if (defaultTargetPlatform != TargetPlatform.android || !_initialized) {
      return;
    }
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) return;
    await unregisterTokenForUser(
      userId: userId,
      rpcUnregister: (token) => Supabase.instance.client.rpc(
        'vyom_unregister_call_push_token_v1',
        params: {'p_token': token},
      ),
      fcmUnregister: () => FirebaseMessaging.instance.unregister(),
    );
  }

  Future<void> _registerToken([String? registeredToken]) async {
    if (!_initialized || defaultTargetPlatform != TargetPlatform.android) {
      return;
    }
    final client = Supabase.instance.client;
    final userId = client.auth.currentUser?.id;
    if (userId == null) return;

    if (registeredToken == null) {
      if (_requestingRegistration) return;
      _requestingRegistration = true;
      try {
        final permission = await FirebaseMessaging.instance.requestPermission(
          alert: true,
          badge: true,
          sound: true,
        );
        if (permission.authorizationStatus != AuthorizationStatus.authorized &&
            permission.authorizationStatus != AuthorizationStatus.provisional) {
          debugPrint('Call notifications are disabled for this device.');
          return;
        }
        await FirebaseMessaging.instance.register();
      } catch (error) {
        debugPrint(
          'Call notification registration failed (${error.runtimeType}).',
        );
      } finally {
        _requestingRegistration = false;
      }
      return;
    }

    if (_registeringToken) return;
    _registeringToken = true;
    try {
      if (registeredToken.isEmpty) {
        debugPrint('Firebase did not provide a call notification token.');
        return;
      }
      await registerTokenForUser(
        userId: userId,
        token: registeredToken,
        rpcRegister: (tok) => client.rpc(
          'vyom_register_call_push_token_v1',
          params: {'p_token': tok},
        ),
        rpcUnregister: (tok) => client.rpc(
          'vyom_unregister_call_push_token_v1',
          params: {'p_token': tok},
        ),
      );
    } catch (error) {
      debugPrint(
        'Call notification device registration failed (${error.runtimeType}).',
      );
    } finally {
      _registeringToken = false;
    }
  }
}
