import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/banking_models.dart';
import '../services/api_service.dart';
import 'statement_screen.dart';
import 'login_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});
  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final _customerIdCtrl = TextEditingController(text: 'CUST001');
  AccountSummary? _summary;
  bool _loading = false;
  String? _error;
  AccountType _selectedAccount = AccountType.Savings;
  final _amountCtrl = TextEditingController();

  @override
  void dispose() {
    _customerIdCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSummary() async {
    setState(() { _loading = true; _error = null; });
    final api = ApiService();
    final res = await api.getSummary(_customerIdCtrl.text.trim());
    setState(() { _loading = false; _summary = res; if (res == null) _error = 'Failed to load summary'; });
  }

  Future<void> _deposit() async {
    final amount = double.tryParse(_amountCtrl.text.trim());
    if (amount == null || amount <= 0) { setState(() { _error = 'Enter a valid amount'; }); return; }
    setState(() { _error = null; });
    final api = ApiService();
    await api.deposit(_customerIdCtrl.text.trim(), _selectedAccount, amount, description: 'App deposit');
    await _loadSummary();
  }

  Future<void> _withdraw() async {
    final amount = double.tryParse(_amountCtrl.text.trim());
    if (amount == null || amount <= 0) { setState(() { _error = 'Enter a valid amount'; }); return; }
    setState(() { _error = null; });
    final api = ApiService();
    final res = await api.withdraw(_customerIdCtrl.text.trim(), _selectedAccount, amount, description: 'App withdrawal');
    if (res == null) { setState(() { _error = 'Withdrawal failed (insufficient funds?)'; }); }
    await _loadSummary();
  }

  Future<void> _logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  @override
  void initState() {
    super.initState();
    _loadSummary();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Customer Dashboard'),
        actions: [
          IconButton(onPressed: _logout, icon: const Icon(Icons.logout))
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _customerIdCtrl,
                    decoration: const InputDecoration(labelText: 'Customer ID'),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(onPressed: _loadSummary, child: const Text('Load')),
              ],
            ),
            const SizedBox(height: 16),
            if (_loading) const LinearProgressIndicator(),
            if (_error != null) Text(_error!, style: const TextStyle(color: Colors.red)),
            const SizedBox(height: 8),
            if (_summary != null) ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Customer: ${_summary!.customerName} (${_summary!.customerId})', style: const TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      Text('Savings Balance: ${_summary!.savingsBalance.toStringAsFixed(2)}'),
                      Text('Recurring Deposit Balance: ${_summary!.recurringDepositBalance.toStringAsFixed(2)}'),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<AccountType>(
                      value: _selectedAccount,
                      items: const [
                        DropdownMenuItem(value: AccountType.Savings, child: Text('Savings')),
                        DropdownMenuItem(value: AccountType.RecurringDeposit, child: Text('Recurring Deposit')),
                      ],
                      onChanged: (v) { if (v != null) setState(() { _selectedAccount = v; }); },
                      decoration: const InputDecoration(labelText: 'Account Type'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _amountCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Amount'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton(onPressed: _deposit, child: const Text('Deposit')),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(onPressed: _withdraw, child: const Text('Withdraw')),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () {
                    Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => StatementScreen(
                        customerId: _customerIdCtrl.text.trim(),
                        accountType: _selectedAccount,
                      ),
                    ));
                  },
                  child: const Text('View Statement'),
                ),
              ),
            ]
          ],
        ),
      ),
    );
  }
}
