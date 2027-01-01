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

  Future<void> openDashboard(WidgetTester tester, String role) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(MaterialApp(
      home: RoleDashboard(user: {'role': role, 'full_name': 'JARVIS Test'}),
    ));
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
  }

  Future<void> scrollTo(WidgetTester tester, Finder target) async {
    await tester.scrollUntilVisible(
      target,
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(target, findsOneWidget);
  }

  Future<void> returnToDashboard(WidgetTester tester, String role) async {
    final profile = find.byType(ProfileScreen);
    expect(profile, findsOneWidget);
    Navigator.of(tester.element(profile)).pop();
    await tester.pumpAndSettle();
    expect(find.byType(RoleDashboard), findsOneWidget);
    await tester.pumpWidget(MaterialApp(
      home: RoleDashboard(user: {'role': role, 'full_name': 'JARVIS Test'}),
    ));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(RoleDashboard), findsOneWidget);
  }

  testWidgets('artist dashboard opens profile and casting routes', (tester) async {
    await openDashboard(tester, 'artist');
    expect(find.text('Artist Dashboard'), findsOneWidget);
    final artistProfileTile = find.text('My Artist Profile');
    await scrollTo(tester, artistProfileTile);
    await tester.tap(artistProfileTile);
    await tester.pumpAndSettle();
    expect(find.byType(ProfileScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
    await returnToDashboard(tester, 'artist');
    final castingTile = find.text('Casting Opportunities');
    await scrollTo(tester, castingTile);
    await tester.tap(castingTile);
    await tester.pumpAndSettle();
    expect(find.byType(CastingProjectsScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('hirer dashboard opens organization profile and project routes', (tester) async {
    await openDashboard(tester, 'hirer');
    expect(find.text('Hirer Dashboard'), findsOneWidget);
    final organizationProfileTile = find.text('Organization Profile');
    await scrollTo(tester, organizationProfileTile);
    await tester.tap(organizationProfileTile);
    await tester.pumpAndSettle();
    expect(find.byType(ProfileScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
    await returnToDashboard(tester, 'hirer');
    final postCastingTile = find.text('Post a Casting Project');
    await scrollTo(tester, postCastingTile);
    await tester.tap(postCastingTile);
    await tester.pumpAndSettle();
    expect(find.byType(CastingProjectsScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('admin dashboard renders a recoverable session state on compact phone', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(const MaterialApp(home: AdminDashboardScreen()));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(AdminDashboardScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
