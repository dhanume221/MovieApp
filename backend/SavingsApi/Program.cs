using System.Collections.Concurrent;
using System.Text.Json.Serialization;

var builder = WebApplication.CreateBuilder(args);

builder.Services.AddEndpointsApiExplorer();
builder.Services.AddSwaggerGen();

builder.Services.AddSingleton<InMemoryBank>();

builder.Services.AddCors(options =>
{
    options.AddPolicy("DevCors", policy =>
        policy.AllowAnyOrigin()
              .AllowAnyHeader()
              .AllowAnyMethod());
});

var app = builder.Build();
app.UseCors("DevCors");

if (app.Environment.IsDevelopment())
{
    app.UseSwagger();
    app.UseSwaggerUI();
}

app.MapPost("/auth/employee/login", (LoginRequest request) =>
{
    if (request.Username == "admin" && request.Password == "password")
    {
        return Results.Ok(new LoginResponse
        {
            Token = Guid.NewGuid().ToString("N"),
            EmployeeName = "Administrator"
        });
    }
    return Results.Unauthorized();
}).WithName("EmployeeLogin");

app.MapGet("/customers/{customerId}", (string customerId, InMemoryBank bank) =>
{
    var customer = bank.GetOrCreateCustomer(customerId);
    var summary = bank.GetAccountSummary(customer.CustomerId);
    return Results.Ok(summary);
}).WithName("GetCustomerSummary");

app.MapGet("/statements/{customerId}", (string customerId, string accountType, InMemoryBank bank) =>
{
    if (!Enum.TryParse<AccountType>(accountType, true, out var acctType))
    {
        return Results.BadRequest(new { message = "Invalid accountType. Use 'Savings' or 'RecurringDeposit'" });
    }

    var txns = bank.GetTransactions(customerId, acctType)
                   .OrderBy(t => t.TimestampUtc)
                   .ToList();
    return Results.Ok(txns);
}).WithName("GetStatements");

app.MapPost("/transactions/deposit", (TransactionRequest request, InMemoryBank bank) =>
{
    if (!Enum.TryParse<AccountType>(request.AccountType, true, out var acctType))
    {
        return Results.BadRequest(new { message = "Invalid accountType. Use 'Savings' or 'RecurringDeposit'" });
    }
    if (request.Amount <= 0)
    {
        return Results.BadRequest(new { message = "Amount must be positive" });
    }

    var result = bank.Deposit(request.CustomerId, acctType, request.Amount, request.Description ?? "Deposit");
    return Results.Ok(result);
}).WithName("Deposit");

app.MapPost("/transactions/withdraw", (TransactionRequest request, InMemoryBank bank) =>
{
    if (!Enum.TryParse<AccountType>(request.AccountType, true, out var acctType))
    {
        return Results.BadRequest(new { message = "Invalid accountType. Use 'Savings' or 'RecurringDeposit'" });
    }
    if (request.Amount <= 0)
    {
        return Results.BadRequest(new { message = "Amount must be positive" });
    }

    var withdrawal = bank.Withdraw(request.CustomerId, acctType, request.Amount, request.Description ?? "Withdrawal");
    if (withdrawal is null)
    {
        return Results.BadRequest(new { message = "Insufficient funds" });
    }

    return Results.Ok(withdrawal);
}).WithName("Withdraw");

app.Run();

// Models and in-memory store

public record LoginRequest(string Username, string Password);

public class LoginResponse
{
    public string Token { get; set; } = string.Empty;
    public string EmployeeName { get; set; } = string.Empty;
}

public enum AccountType
{
    Savings,
    RecurringDeposit
}

public class AccountSummaryResponse
{
    public string CustomerId { get; set; } = string.Empty;
    public string CustomerName { get; set; } = string.Empty;
    public decimal SavingsBalance { get; set; }
    public decimal RecurringDepositBalance { get; set; }
}

public class TransactionDto
{
    public Guid Id { get; set; }
    public DateTime TimestampUtc { get; set; }
    [JsonConverter(typeof(JsonStringEnumConverter))]
    public AccountType AccountType { get; set; }
    public string Direction { get; set; } = string.Empty; // Deposit/Withdrawal
    public decimal Amount { get; set; }
    public decimal BalanceAfter { get; set; }
    public string Description { get; set; } = string.Empty;
}

public class TransactionRequest
{
    public string CustomerId { get; set; } = string.Empty;
    public string AccountType { get; set; } = string.Empty; // Savings or RecurringDeposit
    public decimal Amount { get; set; }
    public string? Description { get; set; }
}

public class Customer
{
    public string CustomerId { get; set; } = string.Empty;
    public string Name { get; set; } = string.Empty;
}

public class InMemoryBank
{
    private readonly ConcurrentDictionary<string, Customer> customers = new();
    private readonly ConcurrentDictionary<(string customerId, AccountType type), decimal> balances = new();
    private readonly ConcurrentDictionary<(string customerId, AccountType type), List<TransactionDto>> transactions = new();

    public InMemoryBank()
    {
        // Seed with a demo customer
        var seedId = "CUST001";
        customers[seedId] = new Customer { CustomerId = seedId, Name = "John Doe" };
        balances[(seedId, AccountType.Savings)] = 1000m;
        balances[(seedId, AccountType.RecurringDeposit)] = 500m;

        transactions[(seedId, AccountType.Savings)] = new List<TransactionDto>();
        transactions[(seedId, AccountType.RecurringDeposit)] = new List<TransactionDto>();
    }

    public Customer GetOrCreateCustomer(string customerId)
    {
        return customers.GetOrAdd(customerId, id => new Customer { CustomerId = id, Name = $"Customer {id}" });
    }

    public AccountSummaryResponse GetAccountSummary(string customerId)
    {
        var customer = GetOrCreateCustomer(customerId);
        var savings = balances.GetValueOrDefault((customerId, AccountType.Savings), 0m);
        var rd = balances.GetValueOrDefault((customerId, AccountType.RecurringDeposit), 0m);
        return new AccountSummaryResponse
        {
            CustomerId = customer.CustomerId,
            CustomerName = customer.Name,
            SavingsBalance = savings,
            RecurringDepositBalance = rd
        };
    }

    public IEnumerable<TransactionDto> GetTransactions(string customerId, AccountType type)
    {
        if (transactions.TryGetValue((customerId, type), out var list))
        {
            return list;
        }
        return Enumerable.Empty<TransactionDto>();
    }

    public TransactionDto Deposit(string customerId, AccountType type, decimal amount, string description)
    {
        var current = balances.AddOrUpdate((customerId, type), amount, (_, existing) => existing + amount);
        var txn = new TransactionDto
        {
            Id = Guid.NewGuid(),
            TimestampUtc = DateTime.UtcNow,
            AccountType = type,
            Direction = "Deposit",
            Amount = amount,
            BalanceAfter = current,
            Description = description
        };

        var list = transactions.GetOrAdd((customerId, type), _ => new List<TransactionDto>());
        list.Add(txn);
        return txn;
    }

    public TransactionDto? Withdraw(string customerId, AccountType type, decimal amount, string description)
    {
        var key = (customerId, type);
        var current = balances.GetValueOrDefault(key, 0m);
        if (current < amount)
        {
            return null;
        }
        current -= amount;
        balances[key] = current;

        var txn = new TransactionDto
        {
            Id = Guid.NewGuid(),
            TimestampUtc = DateTime.UtcNow,
            AccountType = type,
            Direction = "Withdrawal",
            Amount = amount,
            BalanceAfter = current,
            Description = description
        };

        var list = transactions.GetOrAdd(key, _ => new List<TransactionDto>());
        list.Add(txn);
        return txn;
    }
}
