# PMS-owned Hune room mapping

Apply docs/sql/HuneRoomMapping.sql to the PMS database on deployment. Existing mappings were imported once from the workstation configuration; future edits belong in dbo.HuneRoomMapping (RoomNo, LockAddress, IsActive).

PrepareHuneKeyBatch resolves each room from this table and rejects missing/inactive mappings. The command includes LockAddress; the agent validates it and does not fall back to a workstation mapping for batch writes. Verify obtains its mapping snapshot through the permission-protected GetHuneRoomMappings endpoint.

Deploy WebApp and the matching HuneCardDemo agent together. Keep the native DLLs, COM setting, allowed origins, and vendor credentials. The current transport remains the existing origin-checked loopback iframe/postMessage channel. HData allocation and verified vendor registration still run in the agent; this release does not implement the SSMC WebSocket transport or remove the HData connection from the workstation.

No physical card was written during migration/build checks.
