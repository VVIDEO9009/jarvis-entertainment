import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_entertainment/api_service.dart';
import 'package:jarvis_entertainment/auth_storage.dart';
import 'package:jarvis_entertainment/wallet_screen.dart';

class _FakeAuthStorage extends AuthStorage {
  _FakeAuthStorage(this.token);

  final String? token;

  @override
  Future<String?> readToken() async => token;
}

class _FakeApiService extends ApiService {
  Map<String, dynamic> wallet = {
    'id': 1,
    'currency': 'INR',
    'balance_paise': 12550,
  };
  List<Map<String, dynamic>> transactions = [];
  bool failNextRequest = false;
  int walletCalls = 0;

  @override
  Future<Map<String, dynamic>> getWallet(String token) async {
    walletCalls++;
    if (failNextRequest) {
      failNextRequest = false;
      throw Exception('temporary network failure');
    }
    return wallet;
  }

  @override
  Future<List<Map<String, dynamic>>> getWalletTransactions(
    String token, {int limit = 50, int offset = 0}
  ) async => transactions;
}

void main() {
  Widget app(_FakeApiService api, {String? token = 'test-token'}) =>
      MaterialApp(home: WalletScreen(
        api: api,
        storage: _FakeAuthStorage(token),
      ));

  testWidgets('wallet displays INR balance and posted transaction history',
      (tester) async {
    final api = _FakeApiService()
      ..transactions = [
        {
          'id': 1,
          'direction': 'credit',
          'amount_paise': 2500,
          'currency': 'INR',
          'status': 'posted',
          'provider': null,
          'provider_reference': null,
          'description': 'Casting payment',
          'created_at': '2026-12-31T00:00:00Z',
        },
      ];

    await tester.pumpWidget(app(api));
    await tester.pumpAndSettle();

    expect(find.text('₹125.50'), findsOneWidget);
    expect(find.text('Currency: INR'), findsOneWidget);
    expect(find.text('Casting payment'), findsOneWidget);
    expect(find.text('POSTED'), findsOneWidget);
    expect(find.textContaining('read-only preview'), findsOneWidget);
  });

  testWidgets('wallet shows a useful empty state and no payment controls',
      (tester) async {
    final api = _FakeApiService()..transactions = [];

    await tester.pumpWidget(app(api));
    await tester.pumpAndSettle();

    expect(find.text('No transactions yet'), findsOneWidget);
    expect(find.textContaining('Add money, withdrawals and payments are not enabled.'),
        findsOneWidget);
    expect(find.text('Add money'), findsNothing);
    expect(find.text('Withdraw'), findsNothing);
  });

  testWidgets('wallet offers retry after a temporary load failure',
      (tester) async {
    final api = _FakeApiService()..failNextRequest = true;

    await tester.pumpWidget(app(api));
    await tester.pumpAndSettle();

    expect(find.text('Wallet abhi load nahi ho paaya.'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('₹125.50'), findsOneWidget);
    expect(api.walletCalls, 2);
  });

  testWidgets('wallet requires an authenticated session', (tester) async {
    final api = _FakeApiService();

    await tester.pumpWidget(app(api, token: null));
    await tester.pumpAndSettle();

    expect(find.text('Session expire ho gaya. Dobara login karein.'),
        findsOneWidget);
    expect(api.walletCalls, 0);
  });
}
