# Night Audit package dates

Run from the repository root:

```powershell
dotnet build tests/NightAuditPackageDateSmoke -m:1
Push-Location WebApp
dotnet ../tests/NightAuditPackageDateSmoke/bin/Debug/net9.0/NightAuditPackageDateSmoke.dll
Pop-Location
```

Reproduces the reported Vietnamese-date to US-date parsing exception (without local Windows date overrides), then checks all five package posting rhythms under vi-VN, en-US, en-GB and fr-FR. Includes days above 12, ambiguous day/month dates, and arrival/departure boundaries. Uses the actual controller scheduling method with typed SQL-style date columns. TextUtils loads appsettings.json from the working directory, so run the compiled check from WebApp. No database access or ledger writes.

For posting integration checks, add `--database` to the compiled DLL command. This mode requires `oneSPMS_new`. It recognizes existing 27/12 room invoices using a read-only transaction, then creates an isolated reservation that cannot be selected by Night Audit. It exercises room/included components, standalone packages sharing a transaction code, retries after partial failure, simultaneous attempts, next-day posting, and legacy invoice recognition. All fixture postings, history, folios and the reservation are removed in `finally`; Business Date is unchanged. It never runs the full Night Audit.

Automatic room and standalone-package headers use short `CheckNo` markers (`NAR` / `NAP`) and `PackageID` for source identity. The guard locks by original reservation and business day inside the same SQL transaction as the complete invoice, balance and history. No schema migration is needed. Legacy invoices lacking markers are checked for completed totals; incomplete invoices or ambiguous old multi-package allocations stop with an explicit review message instead of being duplicated.
