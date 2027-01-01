import 'package:flutter/material.dart';

import 'api_service.dart';
import 'auth_storage.dart';
import 'glass_ui.dart';

class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key, this.api, this.storage});

  final ApiService? api;
  final AuthStorage? storage;

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  late final ApiService _api = widget.api ?? ApiService();
  late final AuthStorage _storage = widget.storage ?? AuthStorage();
  bool _loading = true;
  String? _error;
  Map<String, dynamic>? _wallet;
  List<Map<String, dynamic>> _transactions = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) setState(() { _loading = true; _error = null; });
    try {
      final token = await _storage.readToken();
      if (token == null) throw ApiException('Session expire ho gaya. Dobara login karein.');
      final results = await Future.wait([
        _api.getWallet(token),
        _api.getWalletTransactions(token),
      ]);
      if (!mounted) return;
      setState(() {
        _wallet = results[0] as Map<String, dynamic>;
        _transactions = results[1] as List<Map<String, dynamic>>;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() { _error = e.message; _loading = false; });
    } catch (_) {
      if (mounted) setState(() { _error = 'Wallet abhi load nahi ho paaya.'; _loading = false; });
    }
  }

  String _money(dynamic paise) {
    final value = (paise is num ? paise : 0).toInt();
    final rupees = value ~/ 100;
    final cents = (value % 100).abs().toString().padLeft(2, '0');
    return '₹$rupees.$cents';
  }

  Color _statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'posted': return Colors.greenAccent;
      case 'pending': return Colors.orangeAccent;
      case 'failed': return Colors.redAccent;
      case 'reversed': return Colors.blueGrey;
      default: return Colors.white70;
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('My Wallet')),
    body: JarvisGlassBackdrop(
      child: _loading
        ? const Center(child: CircularProgressIndicator())
        : _error != null
          ? Center(child: Padding(
              padding: const EdgeInsets.all(24),
              child: JarvisGlassCard(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.account_balance_wallet_outlined, size: 42),
                  const SizedBox(height: 12),
                  Text(_error!, textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(onPressed: _load, icon: const Icon(Icons.refresh), label: const Text('Retry')),
                ]),
              ),
            ))
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(22),
                    gradient: const LinearGradient(
                      colors: [Color(0xFF7655C8), Color(0xFF30245B)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    border: Border.all(color: Colors.white24),
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('AVAILABLE LEDGER BALANCE', style: TextStyle(color: Colors.white70, letterSpacing: 1.1, fontSize: 12)),
                    const SizedBox(height: 10),
                    Text(_money(_wallet?['balance_paise']), style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    Text('Currency: ${_wallet?['currency'] ?? 'INR'}', style: const TextStyle(color: Colors.white70)),
                  ]),
                ),
                const SizedBox(height: 14),
                const JarvisGlassCard(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: ListTile(
                    leading: Icon(Icons.info_outline),
                    title: Text('Wallet is in read-only preview'),
                    subtitle: Text('Add money, withdrawals and payments are not enabled. Balance reflects posted ledger entries only.'),
                  ),
                ),
                const SizedBox(height: 18),
                Text('Transaction history', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                if (_transactions.isEmpty)
                  const JarvisGlassCard(padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4), child: ListTile(
                    leading: Icon(Icons.receipt_long_outlined),
                    title: Text('No transactions yet'),
                    subtitle: Text('Your wallet activity will appear here.'),
                  )),
                ..._transactions.map((tx) {
                  final direction = tx['direction']?.toString() ?? '';
                  final status = tx['status']?.toString() ?? 'unknown';
                  final isCredit = direction == 'credit';
                  final description = tx['description']?.toString();
                  final reference = tx['provider_reference']?.toString();
                  return JarvisGlassCard(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: Colors.white10,
                        child: Icon(isCredit ? Icons.south_west : Icons.north_east,
                          color: isCredit ? Colors.greenAccent : Colors.orangeAccent),
                      ),
                      title: Text(description?.isNotEmpty == true ? description! : (isCredit ? 'Wallet credit' : 'Wallet debit')),
                      subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(status.toUpperCase(), style: TextStyle(color: _statusColor(status), fontSize: 11, fontWeight: FontWeight.w700)),
                        if (reference?.isNotEmpty == true) Text('Ref: $reference', maxLines: 1, overflow: TextOverflow.ellipsis),
                      ]),
                      trailing: Text('${isCredit ? '+' : '−'}${_money(tx['amount_paise'])}',
                        style: TextStyle(fontWeight: FontWeight.w700, color: isCredit ? Colors.greenAccent : Colors.white)),
                    ),
                  );
                }),
              ],
            ),
          ),
    ),
  );
}
