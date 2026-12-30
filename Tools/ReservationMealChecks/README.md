Build this project, set `PMSH_MEAL_CHECK_CONNECTION` to a SQL Server connection string, then run the compiled DLL. The fallback connection remains the local integrated-security `master` database.

All checks use local `#` temporary tables on one connection; no reservation data is modified. They cover package meal flags, sharers, stay boundaries, breakfast-only departure, manual transferred lunch, FixedMeal protection, historical days and transaction-local package changes.
