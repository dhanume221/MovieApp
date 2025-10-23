# Savings & Recurring Deposit App (Flutter + ASP.NET Core Minimal API)

This project includes a Flutter frontend and an ASP.NET Core minimal Web API backend for a simple banking application: employee login, customer dashboard, deposit/withdraw, statements, and logout.

## Backend (ASP.NET Core Minimal API)

Location: `backend/SavingsApi`

Endpoints:
- `POST /auth/employee/login` – demo login (admin/password)
- `GET /customers/{customerId}` – account summary (savings & recurring deposit balances)
- `GET /statements/{customerId}?accountType=Savings|RecurringDeposit` – transactions
- `POST /transactions/deposit` – deposit money
- `POST /transactions/withdraw` – withdraw money

In-memory data store with seeded customer `CUST001`.

### Run Backend
Requires .NET 8 SDK.
```bash
cd backend/SavingsApi
# If .NET SDK is missing, install it: https://dotnet.microsoft.com/en-us/download
# Run the API
dotnet run
# Note the URL, e.g., http://localhost:5080 (Kestrel prints exact port)
```

## Frontend (Flutter)

Location: `movieapp`

New UI flow:
- Splash -> Employee Login -> Customer Dashboard
- Dashboard contains deposit, withdraw, account type toggle, statement view, and top-right logout button

Files added:
- `lib/models/banking_models.dart`
- `lib/services/api_service.dart`
- `lib/screens/splash_screen.dart`
- `lib/screens/login_screen.dart`
- `lib/screens/dashboard_screen.dart`
- `lib/screens/statement_screen.dart`

Updated:
- `lib/main.dart` – boot to Splash
- `android/app/src/main/AndroidManifest.xml` – added INTERNET permission

### Configure API Base URL (optional)
The Flutter app uses `http://localhost:5080` by default. You can override with a Dart define:
```bash
flutter run -d chrome \
  --dart-define=API_BASE_URL=http://localhost:5080
```
On Android emulator, use `http://10.0.2.2:5080` instead of `localhost`.

### Run Flutter App
Requires Flutter SDK.
```bash
cd movieapp
flutter pub get
flutter run
```

## Notes
- This is a demo; no persistent storage or real auth.
- Seed data: `CUST001` with balances (Savings=1000, RD=500).
- Minimal error handling for simplicity.
