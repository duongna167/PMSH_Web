# Automatic meal card during Hune Cut key

Guest's meal card is restored under Miscellaneous with its original add/cancel card workflow. The Hune popup has no Add meal card checkbox or Cancel meal card button; its Meal Card column remains informational.

For each Cut key, PMS checks ReservationPackage joined to Package.Breakfast/Lunch/Dinner. Room sharers without their own packages follow the same package owner logic as ReservationPackageSharing. The package name/text is not guessed. Eligibility is derived on the server, rechecked before issuance, and checked again before saving; it cannot be enabled by a client flag. A package without meals performs room-key issuance only. Automatic assignment is part of the authorized Hune Cut key action; manual meal-card operations keep their original separate permissions.

The verified UID is converted to the existing eight-digit reader Card ID. The meal card must already be registered in Card Management and cannot be assigned to a different active guest. After a verified reissue, the existing Card ID is replaced automatically; the old/new values are audited and SCC/SCN interface messages are emitted once in the same PMS transaction. Manual cancellation before reissuing is not required. There is no inventory auto-registration.

After successful physical readback verification, meal assignment and room-key history commit in the same PMS transaction. Existing audit/IF_IN interface logic is reused and replay remains idempotent. No native write is repeated to repair a meal/database failure. No agent or schema change is required; republish WebApp, FrontDesk and Miscellaneous together.

Checks use rolled-back PMS transactions for card assignment, audit/interface replay, package flags and package sharing; no physical card or HData is touched.
