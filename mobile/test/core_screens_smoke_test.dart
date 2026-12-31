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

  Future<void> pumpScreen(
    WidgetTester tester,
    Widget screen,
    Type screenType,
  ) async {
    await tester.pumpWidget(MaterialApp(home: screen));
    // Let the asynchronous secure-storage read and initial load finish without
    // waiting for indeterminate progress indicators or chat polling timers.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(screenType), findsOneWidget);
    expect(find.byType(Scaffold), findsOneWidget);
    expect(tester.takeException(), isNull);
  }

  testWidgets('profile screen renders artist session error and retry action', (tester) async {
    await pumpScreen(tester, const ProfileScreen(isArtist: true), ProfileScreen);
    expect(find.text('My Artist Profile'), findsOneWidget);
    expect(find.text('Session nahi mila. Dobara login karein.'), findsOneWidget);
    expect(find.text('RETRY'), findsOneWidget);
  });

  testWidgets('casting screen renders recoverable load error for artists', (tester) async {
    await pumpScreen(
      tester,
      const CastingProjectsScreen(isArtist: true),
      CastingProjectsScreen,
    );
    expect(find.text('Session nahi mila. Dobara login karein.'), findsOneWidget);
    expect(find.text('TRY AGAIN'), findsOneWidget);
  });

  testWidgets('portfolio keeps add and refresh actions available on load failure', (tester) async {
    await pumpScreen(tester, const PortfolioScreen(), PortfolioScreen);
    expect(find.text('My Portfolio'), findsOneWidget);
    expect(find.text('Add work'), findsOneWidget);
    expect(find.byTooltip('Refresh portfolio'), findsOneWidget);
    expect(find.text('Session nahi mila. Dobara login karein.'), findsOneWidget);
    expect(find.text('RETRY'), findsOneWidget);
  });

  testWidgets('messaging shows conversation identity and secure-chat guidance', (tester) async {
    await pumpScreen(
      tester,
      const CastingChatScreen(applicationId: 1, title: 'Test casting'),
      CastingChatScreen,
    );
    expect(find.text('Test casting'), findsOneWidget);
    expect(find.textContaining('Secure chat:'), findsOneWidget);
    expect(find.byTooltip('Refresh messages'), findsOneWidget);
    expect(find.byTooltip('Send message'), findsOneWidget);
    expect(find.text('Session nahi mila. Dobara login karein.'), findsOneWidget);
  });

  testWidgets('notifications shows login recovery and keeps inbox actions visible', (tester) async {
    await pumpScreen(
      tester,
      const NotificationScreen(isArtist: true),
      NotificationScreen,
    );
    expect(find.text('Notifications'), findsOneWidget);
    expect(find.text('Please login again.'), findsOneWidget);
    expect(find.text('RETRY'), findsOneWidget);
    expect(find.text('Mark all read'), findsOneWidget);
  });

  testWidgets('portfolio exposes add-work and refresh actions', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: PortfolioScreen()));
    await tester.pump();
    expect(find.text('Add work'), findsOneWidget);
    expect(find.byTooltip('Refresh portfolio'), findsOneWidget);
  });

  testWidgets('messaging keeps a discoverable send control while loading', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: CastingChatScreen(applicationId: 1, title: 'Test casting'),
      ),
    );
    expect(find.byTooltip('Send message'), findsOneWidget);
    expect(find.text('Test casting'), findsOneWidget);
  });
}
