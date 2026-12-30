import 'dart:async';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import 'api_service.dart';
import 'auth_storage.dart';

/// Best-effort FCM client. The app remains fully usable when Firebase has not
/// yet been configured for a platform or notification permission is denied.
class PushNotificationService {
  PushNotificationService._();

  static final PushNotificationService instance = PushNotificationService._();

  final ApiService _api = ApiService();
  final AuthStorage _storage = AuthStorage();
  StreamSubscription<String>? _tokenSubscription;
  StreamSubscription<RemoteMessage>? _tapSubscription;
  StreamSubscription<RemoteMessage>? _foregroundSubscription;
  String? _authToken;
  bool _ready = false;

  Future<void> start({
    required void Function() onNotificationTap,
    required void Function(RemoteMessage message) onForegroundMessage,
  }) async {
    if (kIsWeb || (!Platform.isAndroid && !Platform.isIOS)) return;

    _authToken = await _storage.readToken();
    if (_authToken == null || _authToken!.isEmpty) return;

    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }

      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: false,
      );

      _ready = settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional;
      if (!_ready) return;

      if (Platform.isIOS) {
        await messaging.setForegroundNotificationPresentationOptions(
          alert: true,
          badge: true,
          sound: true,
        );
      }

      // Listen before requesting the first token. On iOS the APNs token may
      // not be ready immediately; a later FCM token refresh can still register.
      await _tokenSubscription?.cancel();
      _tokenSubscription = messaging.onTokenRefresh.listen((newToken) {
        _register(newToken);
      });

      try {
        final token = await messaging.getToken();
        if (token != null && token.isNotEmpty) {
          await _register(token);
        }
      } catch (_) {
        // A later token-refresh event may succeed once APNs is ready.
      }

      await _foregroundSubscription?.cancel();
      _foregroundSubscription = FirebaseMessaging.onMessage.listen((message) {
        if (Platform.isAndroid) onForegroundMessage(message);
      });

      await _tapSubscription?.cancel();
      _tapSubscription = FirebaseMessaging.onMessageOpenedApp.listen((_) {
        onNotificationTap();
      });

      final initialMessage = await messaging.getInitialMessage();
      if (initialMessage != null) {
        onNotificationTap();
      }
    } catch (_) {
      // Firebase platform files and credentials are configured separately.
      // Missing configuration must never block login or in-app notifications.
      _ready = false;
    }
  }

  Future<void> _register(String deviceToken) async {
    final authToken = _authToken ?? await _storage.readToken();
    if (authToken == null || authToken.isEmpty) return;

    try {
      await _api.registerPushDevice(
        authToken: authToken,
        deviceToken: deviceToken,
        platform: Platform.isIOS ? 'ios' : 'android',
      );
      _authToken = authToken;
    } catch (_) {
      // Registration is best-effort; the in-app notification inbox remains.
    }
  }

  Future<void> stop() async {
    final authToken = _authToken ?? await _storage.readToken();
    // Do not gate cleanup on _ready: that flag is process-local and is false
    // after an app restart or when notification permission was denied. A
    // previously registered server token must still be unregistered on logout.
    if (authToken != null &&
        authToken.isNotEmpty &&
        !kIsWeb &&
        (Platform.isAndroid || Platform.isIOS)) {
      try {
        // Firebase may not have been initialized in this process when the
        // user logs out after an app restart. Initialize lazily so the
        // previously registered installation token can still be unregistered.
        if (Firebase.apps.isEmpty) {
          await Firebase.initializeApp();
        }
        final deviceToken = await FirebaseMessaging.instance.getToken();
        if (deviceToken != null && deviceToken.isNotEmpty) {
          await _api.unregisterPushDevice(
            authToken: authToken,
            deviceToken: deviceToken,
            platform: Platform.isIOS ? 'ios' : 'android',
          );
        }
      } catch (_) {
        // Logout must remain available even if FCM is unavailable.
      }
    }

    await _tokenSubscription?.cancel();
    await _tapSubscription?.cancel();
    await _foregroundSubscription?.cancel();
    _tokenSubscription = null;
    _tapSubscription = null;
    _foregroundSubscription = null;
    _authToken = null;
    _ready = false;
  }
}
