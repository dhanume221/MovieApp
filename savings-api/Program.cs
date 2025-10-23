using System.Collections.Concurrent;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Http.Json;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;

var builder = WebApplication.CreateBuilder(args);

builder.Services.Configure<JsonOptions>(options =>
{
    options.SerializerOptions.PropertyNamingPolicy = null; // Keep PascalCase if models use it
});

// CORS for Flutter (web/mobile) local dev
builder.Services.AddCors(options =>
{
    options.AddDefaultPolicy(policy =>
        policy.AllowAnyOrigin().AllowAnyHeader().AllowAnyMethod());
});

builder.Services.AddEndpointsApiExplorer();
builder.Services.AddSwaggerGen();

// Simple in-memory stores
var employees = new List<Employee>
{
    new("e001", "password123", "Alice"),
    new("e002", "password123", "Bob"),
};

var customers = new List<Customer>
{
    new(1, "John Doe", "CUST1001", 5000m),
    new(2, "Jane Smith", "CUST1002", 2500m)
};

var accounts = new ConcurrentDictionary<int, AccountState>();
foreach (var c in customers)
{
    accounts[c.Id] = new AccountState
    {
        CustomerId = c.Id,
        Balance = c.OpeningBalance,
        Transactions = new List<AccountTransaction>()
    };
}

var app = builder.Build();

if (app.Environment.IsDevelopment())
{
    app.UseSwagger();
    app.UseSwaggerUI();
}

// Avoid HTTPS redirect for local mobile emulator traffic
// app.UseHttpsRedirection();

// CORS for Flutter web/mobile local dev
app.UseCors(policy => policy
    .AllowAnyOrigin()
    .AllowAnyHeader()
    .AllowAnyMethod());

// Health
app.MapGet("/health", () => Results.Ok(new { status = "ok" }));

// Employee login
app.MapPost("/auth/employee/login", (LoginRequest req) =>
{
    var emp = employees.FirstOrDefault(e => e.EmployeeId == req.Username && e.Password == req.Password);
    if (emp is null) return Results.Unauthorized();
    return Results.Ok(new LoginResponse(emp.EmployeeId, emp.Name));
});

// List customers (simple dataset)
app.MapGet("/customers", () => Results.Ok(customers));

// Get customer dashboard summary
app.MapGet("/customers/{customerId:int}/dashboard", (int customerId) =>
{
    if (!accounts.TryGetValue(customerId, out var state)) return Results.NotFound();
    var cust = customers.First(c => c.Id == customerId);
    return Results.Ok(new DashboardDto
    (
        customerId: cust.Id,
        customerCode: cust.Code,
        customerName: cust.Name,
        balance: state.Balance,
        recentTransactions: state.Transactions
            .OrderByDescending(t => t.TimestampUtc)
            .Take(5)
            .ToList()
    ));
});

// Deposit (Savings)
app.MapPost("/customers/{customerId:int}/deposit", (int customerId, AmountRequest req) =>
{
    if (req.Amount <= 0) return Results.BadRequest(new { message = "Amount must be > 0" });
    if (!accounts.TryGetValue(customerId, out var state)) return Results.NotFound();

    var txn = new AccountTransaction
    {
        Id = Guid.NewGuid().ToString("N"),
        Type = TransactionType.Deposit,
        Amount = req.Amount,
        TimestampUtc = DateTime.UtcNow,
        Description = req.Description ?? "Savings deposit"
    };
    state.Balance += req.Amount;
    state.Transactions.Add(txn);
    return Results.Ok(new BalanceResponse(state.Balance, txn.Id));
});

// Recurring Deposit creation (simplified: schedule stored in-memory)
var recurringDeposits = new ConcurrentDictionary<string, RecurringDepositSchedule>();
app.MapPost("/customers/{customerId:int}/recurring", (int customerId, RecurringDepositRequest req) =>
{
    if (req.Amount <= 0) return Results.BadRequest(new { message = "Amount must be > 0" });
    if (req.IntervalDays <= 0) return Results.BadRequest(new { message = "IntervalDays must be > 0" });
    if (!accounts.TryGetValue(customerId, out var state)) return Results.NotFound();

    var schedule = new RecurringDepositSchedule
    {
        ScheduleId = Guid.NewGuid().ToString("N"),
        CustomerId = customerId,
        Amount = req.Amount,
        IntervalDays = req.IntervalDays,
        NextRunUtc = DateTime.UtcNow.AddDays(req.IntervalDays)
    };
    recurringDeposits[schedule.ScheduleId] = schedule;
    return Results.Ok(schedule);
});

// Withdraw
app.MapPost("/customers/{customerId:int}/withdraw", (int customerId, AmountRequest req) =>
{
    if (req.Amount <= 0) return Results.BadRequest(new { message = "Amount must be > 0" });
    if (!accounts.TryGetValue(customerId, out var state)) return Results.NotFound();
    if (state.Balance < req.Amount) return Results.BadRequest(new { message = "Insufficient balance" });

    var txn = new AccountTransaction
    {
        Id = Guid.NewGuid().ToString("N"),
        Type = TransactionType.Withdraw,
        Amount = req.Amount,
        TimestampUtc = DateTime.UtcNow,
        Description = req.Description ?? "Withdrawal"
    };
    state.Balance -= req.Amount;
    state.Transactions.Add(txn);
    return Results.Ok(new BalanceResponse(state.Balance, txn.Id));
});

// Account statement
app.MapGet("/customers/{customerId:int}/statement", (int customerId) =>
{
    if (!accounts.TryGetValue(customerId, out var state)) return Results.NotFound();
    return Results.Ok(state.Transactions.OrderByDescending(t => t.TimestampUtc).ToList());
});

app.Run();

// Models
record Employee(string EmployeeId, string Password, string Name);
record Customer(int Id, string Name, string Code, decimal OpeningBalance);
record DashboardDto(int CustomerId, string CustomerCode, string CustomerName, decimal Balance, List<AccountTransaction> RecentTransactions);
record LoginRequest(string Username, string Password);
record LoginResponse(string EmployeeId, string Name);
record AmountRequest(decimal Amount, string? Description);
record BalanceResponse(decimal Balance, string TransactionId);

enum TransactionType { Deposit, Withdraw }

class AccountState
{
    public int CustomerId { get; set; }
    public decimal Balance { get; set; }
    public List<AccountTransaction> Transactions { get; set; } = new();
}

class AccountTransaction
{
    public string Id { get; set; } = string.Empty;
    public TransactionType Type { get; set; }
    public decimal Amount { get; set; }
    public DateTime TimestampUtc { get; set; }
    public string Description { get; set; } = string.Empty;
}

class RecurringDepositSchedule
{
    public string ScheduleId { get; set; } = string.Empty;
    public int CustomerId { get; set; }
    public decimal Amount { get; set; }
    public int IntervalDays { get; set; }
    public DateTime NextRunUtc { get; set; }
}

record RecurringDepositRequest(decimal Amount, int IntervalDays);
