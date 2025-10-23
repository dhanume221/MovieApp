import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  // This widget is the root of your application.
  @override
  Widget build(BuildContext context) {
    
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Savings & RD',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
        useMaterial3: true,
      ),
      home: const SplashScreen(),
    );
  }
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    await Future.delayed(const Duration(milliseconds: 900));
    final prefs = await SharedPreferences.getInstance();
    final empId = prefs.getString('employeeId');
    if (!mounted) return;
    if (empId != null && empId.isNotEmpty) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
      );
    } else {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.teal,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: const [
            Icon(Icons.savings, size: 96, color: Colors.white),
            SizedBox(height: 12),
            Text('Savings & RD', style: TextStyle(color: Colors.white, fontSize: 22)),
          ],
        ),
      ),
    );
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController(text: 'e001');
  final _passwordController = TextEditingController(text: 'password123');
  bool _isBusy = false;

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isBusy = true);
    try {
      final api = ApiService();
      final resp = await api.employeeLogin(
        _usernameController.text.trim(),
        _passwordController.text,
      );
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('employeeId', resp.employeeId);
      await prefs.setString('employeeName', resp.name);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const CustomerSelectionScreen()),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Login failed: $e')));
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Employee Login')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              TextFormField(
                controller: _usernameController,
                decoration: const InputDecoration(labelText: 'Employee ID'),
                validator: (v) => v == null || v.isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _passwordController,
                decoration: const InputDecoration(labelText: 'Password'),
                obscureText: true,
                validator: (v) => v == null || v.isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _isBusy ? null : _login,
                  icon: _isBusy
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.login),
                  label: const Text('Login'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class CustomerSelectionScreen extends StatefulWidget {
  const CustomerSelectionScreen({super.key});

  @override
  State<CustomerSelectionScreen> createState() => _CustomerSelectionScreenState();
}

class _CustomerSelectionScreenState extends State<CustomerSelectionScreen> {
  late Future<List<CustomerDto>> _customersFuture;

  @override
  void initState() {
    super.initState();
    _customersFuture = ApiService().getCustomers();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Select Customer'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              final prefs = await SharedPreferences.getInstance();
              await prefs.clear();
              if (!mounted) return;
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (_) => const LoginScreen()),
                (_) => false,
              );
            },
          )
        ],
      ),
      body: FutureBuilder<List<CustomerDto>>(
        future: _customersFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }
          final list = snapshot.data ?? const [];
          return ListView.separated(
            itemCount: list.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final c = list[i];
              return ListTile(
                title: Text(c.name),
                subtitle: Text(c.code),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => DashboardScreen(customer: c)),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}

class DashboardScreen extends StatefulWidget {
  final CustomerDto customer;
  const DashboardScreen({super.key, required this.customer});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late Future<DashboardDto> _dashFuture;
  final _amountController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _dashFuture = ApiService().getDashboard(widget.customer.id);
  }

  Future<void> _deposit() async {
    final amount = double.tryParse(_amountController.text.trim());
    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Enter valid amount')));
      return;
    }
    await ApiService().deposit(widget.customer.id, amount);
    setState(() {
      _dashFuture = ApiService().getDashboard(widget.customer.id);
    });
    _amountController.clear();
  }

  Future<void> _withdraw() async {
    final amount = double.tryParse(_amountController.text.trim());
    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Enter valid amount')));
      return;
    }
    try {
      await ApiService().withdraw(widget.customer.id, amount);
      setState(() {
        _dashFuture = ApiService().getDashboard(widget.customer.id);
      });
      _amountController.clear();
    } catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> _createRecurring() async {
    final amount = double.tryParse(_amountController.text.trim());
    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Enter valid amount')));
      return;
    }
    await ApiService().createRecurring(widget.customer.id, amount, 30);
    ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Recurring deposit scheduled')));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Dashboard - ${widget.customer.name}'),
        actions: [
          IconButton(
            icon: const Icon(Icons.receipt_long),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => StatementScreen(customerId: widget.customer.id),
                ),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              final prefs = await SharedPreferences.getInstance();
              await prefs.clear();
              if (!mounted) return;
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (_) => const LoginScreen()),
                (_) => false,
              );
            },
          )
        ],
      ),
      body: FutureBuilder<DashboardDto>(
        future: _dashFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }
          final data = snapshot.data!;
          return Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Balance: ₹${data.balance.toStringAsFixed(2)}',
                    style:
                        const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _amountController,
                        decoration: const InputDecoration(
                          labelText: 'Amount',
                          border: OutlineInputBorder(),
                        ),
                        keyboardType: TextInputType.number,
                      ),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton(onPressed: _deposit, child: const Text('Deposit')),
                    const SizedBox(width: 8),
                    ElevatedButton(onPressed: _withdraw, child: const Text('Withdraw')),
                  ],
                ),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  onPressed: _createRecurring,
                  icon: const Icon(Icons.repeat),
                  label: const Text('Create Recurring (30 days)'),
                ),
                const SizedBox(height: 16),
                const Text('Recent Transactions',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                Expanded(
                  child: ListView.separated(
                    itemCount: data.recentTransactions.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, i) {
                      final t = data.recentTransactions[i];
                      final isDeposit = t.type == 'Deposit' || t.type == 'deposit' || t.type == 0;
                      return ListTile(
                        leading: Icon(
                          isDeposit ? Icons.call_received : Icons.call_made,
                          color: isDeposit ? Colors.green : Colors.red,
                        ),
                        title: Text('${t.description} • ₹${t.amount.toStringAsFixed(2)}'),
                        subtitle:
                            Text(DateTime.parse(t.timestampUtc).toLocal().toString()),
                      );
                    },
                  ),
                )
              ],
            ),
          );
        },
      ),
    );
  }
}

class StatementScreen extends StatelessWidget {
  final int customerId;
  const StatementScreen({super.key, required this.customerId});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Account Statement')),
      body: FutureBuilder<List<AccountTransactionDto>>(
        future: ApiService().getStatement(customerId),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }
          final txns = snapshot.data ?? const [];
          if (txns.isEmpty) {
            return const Center(child: Text('No transactions yet'));
          }
          return ListView.separated(
            itemCount: txns.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final t = txns[i];
              final isDeposit = t.type == 'Deposit' || t.type == 'deposit' || t.type == 0;
              return ListTile(
                leading: Icon(
                  isDeposit ? Icons.call_received : Icons.call_made,
                  color: isDeposit ? Colors.green : Colors.red,
                ),
                title: Text('${t.description} • ₹${t.amount.toStringAsFixed(2)}'),
                subtitle: Text(DateTime.parse(t.timestampUtc).toLocal().toString()),
              );
            },
          );
        },
      ),
    );
  }
}

// API service and DTOs
import 'dart:convert';
import 'package:http/http.dart' as http;

class ApiService {
  // Adjust if you change backend port
  static const String baseUrl = 'http://localhost:5019';

  Future<LoginResponseDto> employeeLogin(String username, String password) async {
    final resp = await http.post(
      Uri.parse('$baseUrl/auth/employee/login'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'Username': username, 'Password': password}),
    );
    if (resp.statusCode != 200) {
      throw Exception('Invalid credentials');
    }
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    return LoginResponseDto(
      employeeId: data['EmployeeId'] as String,
      name: data['Name'] as String,
    );
  }

  Future<List<CustomerDto>> getCustomers() async {
    final resp = await http.get(Uri.parse('$baseUrl/customers'));
    if (resp.statusCode != 200) throw Exception('Failed to load customers');
    final arr = jsonDecode(resp.body) as List<dynamic>;
    return arr.map((e) => CustomerDto.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<DashboardDto> getDashboard(int customerId) async {
    final resp = await http.get(Uri.parse('$baseUrl/customers/$customerId/dashboard'));
    if (resp.statusCode != 200) throw Exception('Failed to load dashboard');
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    return DashboardDto.fromJson(data);
  }

  Future<void> deposit(int customerId, double amount) async {
    final resp = await http.post(
      Uri.parse('$baseUrl/customers/$customerId/deposit'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'Amount': amount, 'Description': 'Deposit via app'}),
    );
    if (resp.statusCode != 200) throw Exception('Deposit failed');
  }

  Future<void> withdraw(int customerId, double amount) async {
    final resp = await http.post(
      Uri.parse('$baseUrl/customers/$customerId/withdraw'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'Amount': amount, 'Description': 'Withdraw via app'}),
    );
    if (resp.statusCode != 200) {
      final msg = jsonDecode(resp.body);
      throw Exception(msg['message'] ?? 'Withdraw failed');
    }
  }

  Future<void> createRecurring(int customerId, double amount, int intervalDays) async {
    final resp = await http.post(
      Uri.parse('$baseUrl/customers/$customerId/recurring'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'Amount': amount, 'IntervalDays': intervalDays}),
    );
    if (resp.statusCode != 200) throw Exception('Recurring failed');
  }

  Future<List<AccountTransactionDto>> getStatement(int customerId) async {
    final resp = await http.get(Uri.parse('$baseUrl/customers/$customerId/statement'));
    if (resp.statusCode != 200) throw Exception('Failed to load statement');
    final arr = jsonDecode(resp.body) as List<dynamic>;
    return arr.map((e) => AccountTransactionDto.fromJson(e as Map<String, dynamic>)).toList();
  }
}

class LoginResponseDto {
  final String employeeId;
  final String name;
  LoginResponseDto({required this.employeeId, required this.name});
}

class CustomerDto {
  final int id;
  final String name;
  final String code;
  CustomerDto({required this.id, required this.name, required this.code});

  factory CustomerDto.fromJson(Map<String, dynamic> json) => CustomerDto(
        id: json['Id'] as int,
        name: json['Name'] as String,
        code: json['Code'] as String,
      );
}

class DashboardDto {
  final int customerId;
  final String customerCode;
  final String customerName;
  final double balance;
  final List<AccountTransactionDto> recentTransactions;
  DashboardDto({
    required this.customerId,
    required this.customerCode,
    required this.customerName,
    required this.balance,
    required this.recentTransactions,
  });

  factory DashboardDto.fromJson(Map<String, dynamic> json) => DashboardDto(
        customerId: json['CustomerId'] as int,
        customerCode: json['CustomerCode'] as String,
        customerName: json['CustomerName'] as String,
        balance: (json['Balance'] as num).toDouble(),
        recentTransactions: (json['RecentTransactions'] as List<dynamic>)
            .map((e) => AccountTransactionDto.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class AccountTransactionDto {
  final String id;
  final dynamic type; // int or string depending on serializer
  final double amount;
  final String timestampUtc;
  final String description;

  AccountTransactionDto({
    required this.id,
    required this.type,
    required this.amount,
    required this.timestampUtc,
    required this.description,
  });

  factory AccountTransactionDto.fromJson(Map<String, dynamic> json) => AccountTransactionDto(
        id: json['Id'] as String,
        type: json['Type'],
        amount: (json['Amount'] as num).toDouble(),
        timestampUtc: json['TimestampUtc'] as String,
        description: json['Description'] as String,
      );
}

