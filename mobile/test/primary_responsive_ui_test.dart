import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_entertainment/main.dart';
import 'package:jarvis_entertainment/wallet_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
      (call) async => null,
    );
  });

  final viewports = <String, Size>{
    'compact phone': const Size(320, 568),
    'standard phone': const Size(390, 844),
    'large / tablet': const Size(800, 600),
  };

  final screens = <String, Widget Function()>{
    'Artist Dashboard': () => const RoleDashboard(user: {'role': 'artist', 'full_name': 'Test Artist'}),
    'Hirer Dashboard': () => const RoleDashboard(user: {'role': 'hirer', 'full_name': 'Test Hirer'}),
    'Admin Dashboard': () => const AdminDashboardScreen(),
    'Wallet': () => const WalletScreen(),
    'Profile': () => const ProfileScreen(isArtist: true),
    'Casting': () => const CastingProjectsScreen(isArtist: true),
    'Hirer Projects': () => const CastingProjectsScreen(isArtist: false),
    'Portfolio': () => const PortfolioScreen(),
    'Messaging': () => const CastingChatScreen(
      applicationId: 1,
      title: 'Responsive UI test',
    ),
    'Notifications': () => const NotificationScreen(isArtist: true),
  };

  for (final viewport in viewports.entries) {
    for (final screen in screens.entries) {
      testWidgets('${screen.key} renders without layout overflow on ${viewport.key}',
          (tester) async {
        tester.view.physicalSize = viewport.value;
        tester.view.devicePixelRatio = 1;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(MaterialApp(home: screen.value()));
        await tester.pump(const Duration(milliseconds: 500));

        expect(find.byType(Scaffold), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
