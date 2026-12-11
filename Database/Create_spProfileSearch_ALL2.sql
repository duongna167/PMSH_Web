-- Install only when missing. Reuse the SQL-100-compatible profile search.
CREATE PROCEDURE dbo.spProfileSearch_ALL2
    @Code nvarchar(20)='', @Account nvarchar(150)='',
    @FirstName nvarchar(30)='', @Keyword nvarchar(50)='',
    @City nvarchar(30)='', @Type nvarchar(15)='',
    @ShowSaleInCharge nvarchar(7)='', @Page int=1, @PageSize int=15
AS
BEGIN
    SET NOCOUNT ON;
    IF @Page IS NULL OR @PageSize IS NULL OR @Page<1 OR @PageSize<1
    BEGIN
        RAISERROR('Invalid profile page or page size.',16,1);
        RETURN;
    END;
    DECLARE @SkipBig bigint=CONVERT(bigint,@Page-1)*@PageSize;
    IF @SkipBig>2147483647
    BEGIN
        RAISERROR('Profile page offset is too large.',16,1);
        RETURN;
    END;
    DECLARE @Skip int=CONVERT(int,@SkipBig);
    EXEC dbo.spProfileSearch_Test @Code=@Code,@Account=@Account,
        @FirstName=@FirstName,@Keyword=@Keyword,@City=@City,@Type=@Type,
        @ShowSaleInCharge=@ShowSaleInCharge,@Skip=@Skip,@Take=@PageSize;
END;
