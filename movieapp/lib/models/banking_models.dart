class LoginResponse {
  final String token;
  final String employeeName;
  LoginResponse({required this.token, required this.employeeName});
  factory LoginResponse.fromJson(Map<String, dynamic> json) =>
      LoginResponse(token: json['token'] ?? json['Token'] ?? '', employeeName: json['employeeName'] ?? json['EmployeeName'] ?? '');
}

class AccountSummary {
  final String customerId;
  final String customerName;
  final double savingsBalance;
  final double recurringDepositBalance;
  AccountSummary({
    required this.customerId,
    required this.customerName,
    required this.savingsBalance,
    required this.recurringDepositBalance,
  });
  factory AccountSummary.fromJson(Map<String, dynamic> json) => AccountSummary(
        customerId: json['customerId'] ?? json['CustomerId'] ?? '',
        customerName: json['customerName'] ?? json['CustomerName'] ?? '',
        savingsBalance: (json['savingsBalance'] ?? json['SavingsBalance'] ?? 0).toDouble(),
        recurringDepositBalance: (json['recurringDepositBalance'] ?? json['RecurringDepositBalance'] ?? 0).toDouble(),
      );
}

enum AccountType { Savings, RecurringDeposit }

class TransactionDto {
  final String id;
  final DateTime timestampUtc;
  final AccountType accountType;
  final String direction; // Deposit/Withdrawal
  final double amount;
  final double balanceAfter;
  final String description;

  TransactionDto({
    required this.id,
    required this.timestampUtc,
    required this.accountType,
    required this.direction,
    required this.amount,
    required this.balanceAfter,
    required this.description,
  });

  factory TransactionDto.fromJson(Map<String, dynamic> json) {
    final acctRaw = (json['accountType'] ?? json['AccountType'] ?? 'Savings').toString();
    final acct = acctRaw.toLowerCase() == 'recurringdeposit'
        ? AccountType.RecurringDeposit
        : AccountType.Savings;
    return TransactionDto(
      id: (json['id'] ?? json['Id'] ?? '').toString(),
      timestampUtc: DateTime.parse((json['timestampUtc'] ?? json['TimestampUtc']).toString()),
      accountType: acct,
      direction: (json['direction'] ?? json['Direction'] ?? '').toString(),
      amount: (json['amount'] ?? json['Amount'] ?? 0).toDouble(),
      balanceAfter: (json['balanceAfter'] ?? json['BalanceAfter'] ?? 0).toDouble(),
      description: (json['description'] ?? json['Description'] ?? '').toString(),
    );
  }
}
