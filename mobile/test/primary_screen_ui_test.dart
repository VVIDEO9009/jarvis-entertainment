import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_entertainment/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
      (call) async => null,
    );
  });

  Future<void> mountAndWait(WidgetTester tester, Widget screen) async {
    await tester.pumpWidget(MaterialApp(home: screen));
    await tester.pump(const Duration(milliseconds: 500));
  }

  testWidgets('Profile shows a recoverable session state and retry action', (tester) async {
    await mountAndWait(tester, const ProfileScreen(isArtist: true));
    expect(find.byType(ProfileScreen), findsOneWidget);
    expect(find.text('RETRY'), findsOneWidget);
    await tester.tap(find.text('RETRY'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(ProfileScreen), findsOneWidget);
  });

  testWidgets('Casting supports retry and project search controls', (tester) async {
    await mountAndWait(tester, const CastingProjectsScreen(isArtist: true));
    expect(find.byType(CastingProjectsScreen), findsOneWidget);
    expect(find.text('TRY AGAIN'), findsOneWidget);
    expect(find.byTooltip('Refresh projects'), findsOneWidget);
    await tester.tap(find.text('TRY AGAIN'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(CastingProjectsScreen), findsOneWidget);
  });

  testWidgets('Portfolio exposes add-work and refresh controls in its error state', (tester) async {
    await mountAndWait(tester, const PortfolioScreen());
    expect(find.byType(PortfolioScreen), findsOneWidget);
    expect(find.text('RETRY'), findsOneWidget);
    expect(find.text('Add work'), findsOneWidget);
    expect(find.byTooltip('Refresh portfolio'), findsOneWidget);
  });

  testWidgets('Messaging exposes refresh and send controls for a conversation', (tester) async {
    await mountAndWait(
      tester,
      const CastingChatScreen(applicationId: 1, title: 'UI test conversation'),
    );
    expect(find.byType(CastingChatScreen), findsOneWidget);
    expect(find.byTooltip('Refresh messages'), findsOneWidget);
    expect(find.byTooltip('Send message'), findsOneWidget);
    expect(find.text('UI test conversation'), findsOneWidget);
  });

  testWidgets('Notifications provides a retry path when the session is unavailable', (tester) async {
    await mountAndWait(tester, const NotificationScreen(isArtist: true));
    expect(find.byType(NotificationScreen), findsOneWidget);
    expect(find.text('RETRY'), findsOneWidget);
    expect(find.text('Notifications'), findsOneWidget);
  });
}
