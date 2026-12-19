# Export Revenue mapping comparison

Read-only comparison of the configured SQL Server databases. No database records were changed.

| Database | Mapping rows | Mappings for 1018 / 4204 / 9099 |
|---|---:|---|
| oneSPMS_new | 689 | All missing |
| oneSPMS_WEB | 689 | All missing |
| oneSPMS_WEB_WorkflowTest_20261210_154604 | 689 | All missing |
| oneSPMSh1811 | 595 | Present; transaction meanings differ |

| Code | Current transaction description | Old transaction description | Old AccountCode |
|---|---|---|---|
| 1018 | Tiền phòng hội nghị | Phu thu Thi truong Nuoc Ngoai (M) | 51130110 |
| 4204 | Onsen - bath | Dien thoai quoc te (M) / Telep | 51130802 |
| 9099 | Local Consumption Card | Tiền Deposit chờ Hoàn trả/ Refund deposit | Empty |

On business date 2026-12-15 the current database has 2, 1 and 14 FolioDetail rows respectively for these codes.

The old mappings are not suitable for automatic restoration: the same codes identify different products/payment types. The old 9099 mapping also lacks AccountCode, which these exports require. Obtain the approved account for each current transaction and configure it in Night Audit > Map Transaction Code with Account Code. Do not substitute TK_No/TK_Co_Deposit for AccountCode without an accounting decision.

Repository changes keep missing mappings blocking export, clarify remediation, exclude incomplete mapping rows from selection where an account is required, and prevent total labels from wrapping. Database/ExportRevenue_CheckMapping.sql provides a read-only diagnostic query.
