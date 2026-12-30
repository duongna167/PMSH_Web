Run the client checks from the repository root:

```powershell
node tests/ReservationPackageDraftSmoke/client.cjs
node tests/ReservationPackageDraftSmoke/form-context.cjs
node tests/ReservationPackageDraftSmoke/package-dialog-browser.cjs
dotnet run --project tests/ReservationPackageDraftSmoke
```

`package-dialog-browser.cjs` uses a separate headless Chrome profile and the actual local Bootstrap, DevExtreme and shared ModalManager scripts. Set `CHROME_PATH` if Chrome is installed elsewhere. All API responses are deterministic fixtures; this check never contacts the PMS database. It covers list/editor/search navigation, Escape/backdrops/focus, repeated form replacement with duplicate-dialog disposal, pending/cancelled selections, stale responses, combined draft submission and saved-reservation package updates. Failed runs print the local fixture/result path.

Optional integration checks require access to the configured `oneSPMS_new` test database. Build the smoke project, then run from `WebApp` so the normal configuration is used:

```powershell
dotnet build tests/ReservationPackageDraftSmoke
cd WebApp
dotnet ../tests/ReservationPackageDraftSmoke/bin/Debug/net9.0/ReservationPackageDraftSmoke.dll --database
```

Integration checks use the actual preview, persistence, recalculation, and reservation-save methods. They roll back the successful fixture and deliberately fail the second draft in a full save, checking that no reservation, package, folio, amount, activity, or profile changes remain. SQL identity sequences can advance during these rollback checks.

To exercise CardID preservation through the actual update endpoints, run the compiled DLL from `WebApp` with `--database --card-id`. This mode creates its own profile and reservation, checks SaveReservation for reserved/in-house/due-out guests plus both legacy Edit endpoints, and verifies an unassigned card stays empty. The fixture and its logs are removed in `finally`. It never issues/revokes physical cards or edits an existing guest; Business Date remains unchanged.

`--database --departure-meals` extends the isolated fixture with a full-board package and two nightly meal rows. It verifies breakfast-only departure defaults, transfers arrival dinner to departure lunch through the actual Meal management service, rejects a repeated transfer, and checks both ends survive package recalculation and all three reservation-edit endpoints. Fixture package rows and meal-change history are removed with the reservation.

The checks also cover package inheritance for room sharers without duplicated chargeable rows, confirmation isolation, zero-priced included package information in Billing, and closing New Reservation independently of page-specific reset functions.

To check independent-page AJAX initialization, including server lookups, without writing reservation data:

```powershell
# From WebApp, after building the smoke project:
dotnet ../tests/ReservationPackageDraftSmoke/bin/Debug/net9.0/ReservationPackageDraftSmoke.dll --database --form-context
```

An explicit repair command is available for an existing main reservation in the test database:

```powershell
# From WebApp; replace 117 with the main reservation ID to synchronize.
dotnet ../tests/ReservationPackageDraftSmoke/bin/Debug/net9.0/ReservationPackageDraftSmoke.dll --database --sync-main 117
```

Unlike the smoke fixtures, this explicit command commits inherited package summaries and PackageOption flags on eligible room sharers. It does not create chargeable package copies or modify posted financial entries.
