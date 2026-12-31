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

  Future<void> expectScreen(
    WidgetTester tester,
    Widget screen,
    Type screenType,
  ) async {
    await tester.pumpWidget(MaterialApp(home: screen));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(screenType), findsOneWidget);
    expect(find.byType(Scaffold), findsOneWidget);
  }

  testWidgets('profile screen builds its authenticated surface', (tester) async {
    await expectScreen(tester, const ProfileScreen(isArtist: true), ProfileScreen);
  });

  testWidgets('casting screen builds for an artist', (tester) async {
    await expectScreen(tester, const CastingProjectsScreen(isArtist: true), CastingProjectsScreen);
  });

  testWidgets('portfolio screen builds its list surface', (tester) async {
    await expectScreen(tester, const PortfolioScreen(), PortfolioScreen);
  });

  testWidgets('messaging screen builds a casting conversation', (tester) async {
    await expectScreen(
      tester,
      const CastingChatScreen(applicationId: 1, title: 'Test casting'),
      CastingChatScreen,
    );
  });

  testWidgets('notifications screen builds its inbox surface', (tester) async {
    await expectScreen(tester, const NotificationScreen(isArtist: true), NotificationScreen);
  });
  
  testWidgets('portfolio exposes add-work and refresh actions', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: PortfolioScreen()));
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
