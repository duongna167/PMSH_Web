/*
  Chay trong DB PMS oneSPMS_new. Giu nguyen 3 che do hien thi Billing.
  Loai bo dirty read: khong hien dong thanh toan/uu dai chua COMMIT.
  READCOMMITTEDLOCK van dung khi DB bat READ_COMMITTED_SNAPSHOT.
  Khong sua du lieu, so du hay danh muc. Co the cho giao dich dang chay hoan tat.
*/
IF DB_NAME()<>N'oneSPMS_new' THROW 51000,N'Chon dung DB PMS oneSPMS_new.',1;
BEGIN TRY
 BEGIN TRANSACTION;
 EXEC sys.sp_executesql N'CREATE OR ALTER PROCEDURE dbo.spSearchTransactionInFolioByDev
 @FolioID int, @Mode int
AS
BEGIN
 SET NOCOUNT ON;
 SELECT CONVERT(bit,0) AS [Select],
   CASE WHEN @Mode=1 THEN '''' WHEN PostType=3 AND @Mode=0 THEN ''++''
        WHEN PostType IN(2,3) THEN ''+'' ELSE '''' END AS CodePrefix,
   a.ID,a.FolioID,a.GroupType,a.GroupCode,a.SubgroupCode,a.PostType,a.RowState,a.IsSplit,
   a.InvoiceNo,a.TransactionNo,a.TransactionDate AS [Date],a.TransactionDate AS [Time],
   a.TransactionCode AS Code,a.Description,a.Amount,a.CurrencyID AS Currency,
   a.Supplement,a.Reference,a.UserName,ISNULL(a.ShiftID,0) AS ShiftID,
   a.ProfitCenterID,a.ProfitCenterCode,ISNULL(a.RoomTypeID,0) AS RoomTypeID,
   ISNULL(a.RoomType,'''') AS RoomType,ISNULL(a.Property,'''') AS Property,ISNULL(a.CheckNo,'''') AS CheckNo
 FROM dbo.FolioDetail a WITH(READCOMMITTEDLOCK)
 WHERE a.FolioID=@FolioID AND a.Status=0
   AND ((@Mode=0 AND a.RowState=1)
     OR (@Mode=1 AND a.IsSplit=0)
     OR ((@Mode NOT IN(0,1) OR @Mode IS NULL) AND (a.PostType=1 OR (a.PostType>1 AND a.RowState=a.PostType-1))))
 ORDER BY a.CreateDate,a.InvoiceNo,a.ID;
END;';
 COMMIT;
END TRY
BEGIN CATCH
 IF XACT_STATE()<>0 ROLLBACK;
 THROW;
END CATCH;
