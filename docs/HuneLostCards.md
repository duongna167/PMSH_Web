# Hune card numbers and lost-card reports

New physical card writes reserve a fresh CardNo in HData.H_Card under the shared oneS_LockerIssue transaction lock and a table lock. HunePmsCardAllocation records the operation; failed/unknown numbers are not released for reuse. The new number is used for SDK writing and readback verification. Verified writes are registered in HData.H_IssueCard using the existing SSMC metadata convention. Normal issuance does not change room passwords or set TerminateOld. An explicit, confirmed Terminate old card checkbox now enables room-wide replacement: it generates a fresh room credential, verifies SDK readback and updates HData with a concurrency check. Activation requires taking the replacement card to the physical lock; old roommate cards may need reissuance. Do not use this option for selective blacklist. Only one replacement per room may be selected in this mode. Apply docs/sql/HuneTerminateOld.sql to the PMS database.

PMS displays card serials in Key; Hune blacklist uses the internal CardNo. Report lost shows both. A report is a database record, not a lock revocation.

Report lost workflow:
1. Select one guest and use Report lost. Check room, serial and internal CardNo.
2. PendingLockUpdate means the report is saved but the lost card may still open the door.
3. Use HUNELOCK > Issue Maintenance Card > Blacklist Card to create Add-Blacklist for that CardNo. Apply it to each relevant physical lock as instructed by Hune.
4. Issue the replacement through PMS without Terminate old card. Confirm the lock supports blacklist and test the replacement and roommate cards.

NeedsReviewDuplicateCardNo blocks automatic assumptions about selective revocation. Legacy cards sharing a CardNo must be identified and reissued with unique numbers before blacklisting that number. Existing physical cards are not renumbered remotely.

No native BlacklistCard call is implemented: the supplied files have no verified function declaration. PMS must not claim the lock was updated. Hune documentation also notes that some locks do not support blacklist.

Deployment: apply docs/sql/HunePmsCardAllocation.HData.sql to HData and docs/sql/HuneLostCardReport.sql to the PMS database; publish WebApp and distribute the updated Verified agent. Keep workstation hune.local.json private. Do not replace the working SystemCode/HotelCode with database values.

Key options now appear below Guest Type with a divider. Open bolt defaults OFF, is independent of Terminate old card, and is passed to the existing SDK OpenBolt parameter and recorded in both histories. It permits inside-bolted-door opening only when supported by the lock. Open bolt alone does not rotate the room credential. Apply docs/sql/HuneOpenBolt.sql to the PMS database when deploying this option.
