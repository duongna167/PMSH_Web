-- Align with FolioDetailModel and the reference PMS schema.
-- Refuse conversion if any quantity is fractional or outside Int32 range.
SET XACT_ABORT ON;
BEGIN TRANSACTION;
IF EXISTS(SELECT 1 FROM dbo.FolioDetail WITH(UPDLOCK,HOLDLOCK)
          WHERE Quantity<>ROUND(Quantity,0) OR Quantity>2147483647 OR Quantity< -2147483648)
BEGIN
    ROLLBACK TRANSACTION;
    RAISERROR('Quantity contains fractional or out-of-range values; conversion stopped.',16,1);
    RETURN;
END;
DECLARE @nullable bit;
SELECT @nullable=is_nullable FROM sys.columns
WHERE object_id=OBJECT_ID(N'dbo.FolioDetail') AND name=N'Quantity';
IF @nullable IS NULL
BEGIN
    ROLLBACK TRANSACTION;
    RAISERROR('FolioDetail.Quantity is missing.',16,1);
    RETURN;
END;
IF @nullable=1
    ALTER TABLE dbo.FolioDetail ALTER COLUMN Quantity int NULL;
ELSE
    ALTER TABLE dbo.FolioDetail ALTER COLUMN Quantity int NOT NULL;
COMMIT TRANSACTION;
