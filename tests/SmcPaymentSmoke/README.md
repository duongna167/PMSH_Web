# SMC payment regression checks

Run from the repository root:

```powershell
dotnet run --project tests/SmcPaymentSmoke/SmcPaymentSmoke.csproj -p:NuGetAudit=false
```

Uses the actual Billing assembly to check invalid adjustment diagnostics, discount
allocation, and receipt preservation after a new posting. It does not access a database.

An optional SQL Server check creates isolated probe tables and a trigger in a transaction
and rolls them back. Set `SMC_PAYMENT_TEST_CONNECTION` to a disposable test database,
then run the same command with `-- --database`. This verifies the inserted row ID is
returned even when its trigger inserts a different identity value. Never point this
optional check at a production database.

`--receipt-preservation` is a separate, explicitly scoped integration check for
the reported folio 66 and card 22739004. It requires a committed 9099 receipt,
adds a temporary 567000 charge using ProcessTransactions, runs the actual posting
receipt guard, checks the due amount, and rolls everything back. The database
identity counter can advance, but no test charge or balance update is retained.

`--mapping-payment` reads the explicit applied repair plan from
`PMS_PAYMENT_REPAIR_PLAN` and uses `SMC_PAYMENT_TEST_CONNECTION`,
`PMS_PAYMENT_SMC_DB`, and `PMS_PAYMENT_BOOKING_DB`. It runs all repaired source
codes through real benefit evaluation, discount posting, SMC debit, receipt and
PAY history, balance recalculation, and retry verification in one transaction.
It always rolls back and verifies that the original card balance and receipt
are unchanged. The authorized fixture is folio 66 / card 22739004.
