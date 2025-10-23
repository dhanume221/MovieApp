import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/banking_models.dart';

class ApiService {
  // Change to your backend host if running elsewhere
  static const String _baseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: 'http://localhost:5080');

  Future<LoginResponse?> login(String username, String password) async {
    final url = Uri.parse('$_baseUrl/auth/employee/login');
    final res = await http.post(url, headers: {'Content-Type': 'application/json'}, body: jsonEncode({
      'username': username,
      'password': password,
    }));
    if (res.statusCode == 200) {
      final data = jsonDecode(res.body);
      final login = LoginResponse.fromJson(data);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('token', login.token);
      await prefs.setString('employeeName', login.employeeName);
      return login;
    }
    return null;
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('token');
    await prefs.remove('employeeName');
  }

  Future<AccountSummary?> getSummary(String customerId) async {
    final url = Uri.parse('$_baseUrl/customers/$customerId');
    final res = await http.get(url);
    if (res.statusCode == 200) {
      return AccountSummary.fromJson(jsonDecode(res.body));
    }
    return null;
  }

  Future<List<TransactionDto>> getStatements(String customerId, AccountType type) async {
    final typeStr = type == AccountType.Savings ? 'Savings' : 'RecurringDeposit';
    final url = Uri.parse('$_baseUrl/statements/$customerId?accountType=$typeStr');
    final res = await http.get(url);
    if (res.statusCode == 200) {
      final list = (jsonDecode(res.body) as List).cast<Map<String, dynamic>>();
      return list.map(TransactionDto.fromJson).toList();
    }
    return [];
  }

  Future<TransactionDto?> deposit(String customerId, AccountType type, double amount, {String? description}) async {
    final typeStr = type == AccountType.Savings ? 'Savings' : 'RecurringDeposit';
    final url = Uri.parse('$_baseUrl/transactions/deposit');
    final res = await http.post(url, headers: {'Content-Type': 'application/json'}, body: jsonEncode({
      'customerId': customerId,
      'accountType': typeStr,
      'amount': amount,
      'description': description,
    }));
    if (res.statusCode == 200) {
      return TransactionDto.fromJson(jsonDecode(res.body));
    }
    return null;
  }

  Future<TransactionDto?> withdraw(String customerId, AccountType type, double amount, {String? description}) async {
    final typeStr = type == AccountType.Savings ? 'Savings' : 'RecurringDeposit';
    final url = Uri.parse('$_baseUrl/transactions/withdraw');
    final res = await http.post(url, headers: {'Content-Type': 'application/json'}, body: jsonEncode({
      'customerId': customerId,
      'accountType': typeStr,
      'amount': amount,
      'description': description,
    }));
    if (res.statusCode == 200) {
      return TransactionDto.fromJson(jsonDecode(res.body));
    }
    return null;
  }
}
