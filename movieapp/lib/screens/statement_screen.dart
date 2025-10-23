import 'package:flutter/material.dart';
import '../models/banking_models.dart';
import '../services/api_service.dart';

class StatementScreen extends StatefulWidget {
  final String customerId;
  final AccountType accountType;
  const StatementScreen({super.key, required this.customerId, required this.accountType});
  @override
  State<StatementScreen> createState() => _StatementScreenState();
}

class _StatementScreenState extends State<StatementScreen> {
  late Future<List<TransactionDto>> _future;

  @override
  void initState() {
    super.initState();
    _future = ApiService().getStatements(widget.customerId, widget.accountType);
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.accountType == AccountType.Savings ? 'Savings Statement' : 'RD Statement';
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: FutureBuilder<List<TransactionDto>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final list = snapshot.data ?? [];
          if (list.isEmpty) {
            return const Center(child: Text('No transactions'));
          }
          return ListView.separated(
            itemCount: list.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final t = list[i];
              return ListTile(
                leading: Icon(t.direction == 'Deposit' ? Icons.arrow_downward : Icons.arrow_upward, color: t.direction == 'Deposit' ? Colors.green : Colors.red),
                title: Text('${t.direction} - ${t.amount.toStringAsFixed(2)}'),
                subtitle: Text(t.description),
                trailing: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('Bal: ${t.balanceAfter.toStringAsFixed(2)}'),
                    Text(t.timestampUtc.toLocal().toString().split('.')[0], style: const TextStyle(fontSize: 12)),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
