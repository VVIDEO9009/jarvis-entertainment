import 'dart:async';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import 'api_service.dart';
import 'auth_storage.dart';

/// Best-effort FCM client. Missing Firebase configuration never blocks login.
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
  int _generation = 0;

  Future<void> start({
    required void Function(RemoteMessage message) onNotificationTap,
    required void Function(RemoteMessage message) onForegroundMessage,
  }) async {
    if (kIsWeb || (!Platform.isAndroid && !Platform.isIOS)) return;
    final generation = ++_generation;

    try {
      final authToken = await _storage.readToken();
      if (generation != _generation || authToken == null || authToken.isEmpty) {
        return;
      }
      _authToken = authToken;

      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      if (generation != _generation) return;

      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: false,
      );
      if (generation != _generation) return;

      _ready = settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional;
      if (!_ready) return;

      if (Platform.isIOS) {
        await messaging.setForegroundNotificationPresentationOptions(
          alert: true,
          badge: true,
          sound: true,
        );
        if (generation != _generation) return;
      }

      await _tokenSubscription?.cancel();
      await _tapSubscription?.cancel();
      await _foregroundSubscription?.cancel();
      if (generation != _generation) return;

      _tokenSubscription = messaging.onTokenRefresh.listen((newToken) {
        if (generation == _generation) {
          unawaited(_register(newToken, generation));
        }
      });

      try {
        final token = await messaging.getToken();
        if (generation != _generation) return;
        if (token != null && token.isNotEmpty) {
          await _register(token, generation);
        }
      } catch (_) {
        // A later token-refresh event may succeed once APNs is ready.
      }
      if (generation != _generation) return;

      _foregroundSubscription = FirebaseMessaging.onMessage.listen((message) {
        if (generation == _generation && Platform.isAndroid) {
          onForegroundMessage(message);
        }
      });

      _tapSubscription = FirebaseMessaging.onMessageOpenedApp.listen((message) {
        if (generation == _generation) onNotificationTap(message);
      });

      final initialMessage = await messaging.getInitialMessage();
      if (generation == _generation && initialMessage != null) {
        onNotificationTap(initialMessage);
      }
    } catch (_) {
      // Native Firebase configuration is separate; login must remain usable.
      if (generation == _generation) _ready = false;
    }
  }

  Future<void> _register(String deviceToken, int generation) async {
    if (generation != _generation) return;
    String? authToken;
    try {
      authToken = await _storage.readToken();
    } catch (_) {
      return;
    }
    if (generation != _generation || authToken == null || authToken.isEmpty) {
      return;
    }

    try {
      await _api.registerPushDevice(
        authToken: authToken,
        deviceToken: deviceToken,
        platform: Platform.isIOS ? 'ios' : 'android',
      );
      if (generation != _generation) {
        // Logout may have raced an in-flight registration. Undo it best-effort.
        await _api.unregisterPushDevice(
          authToken: authToken,
          deviceToken: deviceToken,
          platform: Platform.isIOS ? 'ios' : 'android',
        );
        return;
      }
      _authToken = authToken;
    } catch (_) {
      // Registration is best-effort; the in-app inbox remains available.
    }
  }

  Future<void> stop() async {
    ++_generation;
    _ready = false;

    String? authToken;
    try {
      authToken = _authToken ?? await _storage.readToken();
    } catch (_) {
      authToken = _authToken;
    }

    // Do not rely on _ready: it resets on process restart and permission denial.
    if (authToken != null &&
        authToken.isNotEmpty &&
        !kIsWeb &&
        (Platform.isAndroid || Platform.isIOS)) {
      try {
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
        // Logout must remain available if Firebase is unavailable.
      }
    }

    await _tokenSubscription?.cancel();
    await _tapSubscription?.cancel();
    await _foregroundSubscription?.cancel();
    _tokenSubscription = null;
    _tapSubscription = null;
    _foregroundSubscription = null;
    _authToken = null;
  }
}
