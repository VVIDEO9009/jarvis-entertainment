import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:image_picker/image_picker.dart';
import 'api_service.dart';
import 'auth_storage.dart';
import 'push_notification_service.dart';
import 'wallet_screen.dart';
import 'glass_ui.dart';
import 'video_preview.dart';

part 'screens/notification_screen.dart';
part 'screens/casting_projects_screen.dart';
part 'screens/profile_screen.dart';
part 'screens/portfolio_screen.dart';
part 'screens/casting_chat_screen.dart';
part 'screens/auth_screens.dart';
part 'screens/dashboard_admin_screens.dart';
part 'screens/portfolio_availability_screens.dart';
part 'screens/profile_screens.dart';
part 'screens/casting_screens.dart';


final GlobalKey<NavigatorState> jarvisNavigatorKey = GlobalKey<NavigatorState>();
bool? _currentUserIsArtist;
bool _pendingNotificationTap = false;
int? _pendingNotificationId;

void _openNotificationInbox([RemoteMessage? message]) {
  final notificationId = int.tryParse(
    message?.data['notification_id']?.toString() ?? '',
  );
  final navigator = jarvisNavigatorKey.currentState;
  if (_currentUserIsArtist == null || navigator == null) {
    _pendingNotificationTap = true;
    _pendingNotificationId = notificationId;
    return;
  }
  navigator.push(MaterialPageRoute(
    builder: (_) => NotificationScreen(
      isArtist: _currentUserIsArtist,
      notificationId: notificationId,
    ),
  ));
}

void _showForegroundNotification(RemoteMessage message) {
  final context = jarvisNavigatorKey.currentContext;
  if (context == null) return;
  final notification = message.notification;
  final title = notification?.title ?? 'JARVIS ENTERTAINMENT';
  final body = notification?.body ?? 'Aapke liye nayi notification hai.';
  ScaffoldMessenger.maybeOf(context)?.showSnackBar(
    SnackBar(
      content: Text('$title\n$body'),
      action: SnackBarAction(
        label: 'DEKHEIN',
        onPressed: () => _openNotificationInbox(message),
      ),
    ),
  );
}

void main() => runApp(const JarvisEntertainmentApp());

class JarvisEntertainmentApp extends StatelessWidget {
  const JarvisEntertainmentApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    navigatorKey: jarvisNavigatorKey,
    title: 'JARVIS ENTERTAINMENT',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF8055FF),
        brightness: Brightness.dark,
      ),
      scaffoldBackgroundColor: Colors.transparent,
      canvasColor: const Color(0xFF17142A),
      dividerColor: Colors.white24,
      useMaterial3: true,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: Colors.white.withValues(alpha: .095),
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.black.withValues(alpha: .18),
        elevation: 0,
        clipBehavior: Clip.antiAlias,
        margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: Colors.white.withValues(alpha: .22)),
        ),
      ),
      visualDensity: VisualDensity.standard,
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF292044),
        contentTextStyle: const TextStyle(color: Colors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: Colors.white70,
        textColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          foregroundColor: Colors.white,
          backgroundColor: const Color(0xFF875BFF),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white.withValues(alpha: .08),
        hintStyle: TextStyle(color: Colors.white60),
        labelStyle: TextStyle(color: Colors.white70),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(15)),
          borderSide: BorderSide(color: Colors.white24),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(15)),
          borderSide: BorderSide(color: Color(0xFFFF8CCF), width: 1.4),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(15)),
          borderSide: BorderSide(color: Colors.redAccent),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(15)),
          borderSide: BorderSide(color: Colors.redAccent),
        ),
      ),
    ),
    builder: (context, child) => _GlobalFrostedBackdrop(
      child: child ?? const SizedBox.shrink(),
    ),
    home: const AuthEntryScreen(),
  );
}

