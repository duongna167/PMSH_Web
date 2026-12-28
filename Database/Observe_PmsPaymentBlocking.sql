/*
 CHI DOC. Mo tab SSMS rieng trong DB PMS.
 Neu Payment bi cho lau, chay file nay NGAY TRONG LUC dang cho.
 Khong can thanh toan them chi de chay file; khong kill session hay rollback giao dich.
 P11 cho biet hai ket noi cung host_process_id co dang cho khoa nhau hay khong.
 Cot WaitingSql neu la MAX(CAST(InvoiceNo AS INT)) / NextTransactionNo
 va BlockerHostProcessID=WaitingHostProcessID thi khop loi lay so bang ket noi rieng.
 Can quyen xem DMV: VIEW SERVER STATE (SQL 2022: VIEW SERVER PERFORMANCE STATE).
*/
SET NOCOUNT ON;
BEGIN TRY
 SELECT 'P11_LIVE_PAYMENT_BLOCKING' ResultSet,
   r.session_id WaitingSessionID,r.blocking_session_id BlockerSessionID,
   r.wait_type,r.wait_time,r.wait_resource,
   s.host_name WaitingHost,s.host_process_id WaitingHostProcessID,s.program_name WaitingApplication,
   bs.host_name BlockerHost,bs.host_process_id BlockerHostProcessID,bs.program_name BlockerApplication,
   bs.open_transaction_count BlockerOpenTransactions,
   txt.text WaitingSql,blocktxt.text BlockerLastSql
 FROM sys.dm_exec_requests r
 JOIN sys.dm_exec_sessions s ON s.session_id=r.session_id
 LEFT JOIN sys.dm_exec_sessions bs ON bs.session_id=r.blocking_session_id
 LEFT JOIN sys.dm_exec_connections bc ON bc.session_id=r.blocking_session_id
 OUTER APPLY sys.dm_exec_sql_text(r.sql_handle) txt
 OUTER APPLY sys.dm_exec_sql_text(bc.most_recent_sql_handle) blocktxt
 WHERE r.database_id=DB_ID() AND r.session_id<>@@SPID
   AND (r.blocking_session_id>0 OR txt.text LIKE '%FolioDetail%' OR txt.text LIKE '%SmcCardPay%');
END TRY
BEGIN CATCH
 SELECT 'P11_DMV_UNAVAILABLE' ResultSet,ERROR_NUMBER() ErrorNumber,ERROR_MESSAGE() ErrorMessage;
END CATCH;
