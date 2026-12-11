-- Install only when dbo.spProfileSearch_Test is missing.
-- Uses ROW_NUMBER paging to support database compatibility level 100.
-- Returns a profile page followed by the total matching row count.
CREATE PROCEDURE [dbo].[spProfileSearch_Test]
    @Code NVARCHAR(20) = '',
    @Account NVARCHAR(150) = '',
    @FirstName NVARCHAR(30) = '',
    @Keyword NVARCHAR(50) = '',
    @City NVARCHAR(30) = '',
    @Type NVARCHAR(15) = '',
    @ShowSaleInCharge NVARCHAR(7) = '',
    @Skip INT = 0,
    @Take INT = 15
AS
BEGIN
    SET NOCOUNT ON;

    -- Tạo bảng tạm để lưu kết quả
    CREATE TABLE #TempResult (
        _ProfileID INT,
        Code NVARCHAR(MAX),
        VIP NVARCHAR(MAX),
        Account NVARCHAR(MAX),
        PassPort NVARCHAR(MAX),
        IdentityCard NVARCHAR(MAX),
        Address NVARCHAR(MAX),
        City NVARCHAR(MAX),
        Nationality NVARCHAR(MAX),
        HandPhone NVARCHAR(MAX),
        Telephone NVARCHAR(MAX),
        Email NVARCHAR(MAX),
        Keyword NVARCHAR(MAX),
        PostalCode NVARCHAR(MAX),
        Type NVARCHAR(MAX),
        ReturnGuest NVARCHAR(MAX),
        StayNo NVARCHAR(MAX),
        TaxCode NVARCHAR(MAX),
        FullAccount NVARCHAR(MAX),
        HomeAddress NVARCHAR(MAX),
        ARNo NVARCHAR(MAX),
        Website NVARCHAR(MAX),
        DateOfBirth NVARCHAR(MAX),
        AcctContact NVARCHAR(MAX),
        Description NVARCHAR(MAX),
        IsBlackList NVARCHAR(MAX),
        PersonInChargeID NVARCHAR(MAX)
    );

    -- Truy vấn dữ liệu phân trang
    ;WITH SearchResults AS (
    SELECT
        ROW_NUMBER() OVER (ORDER BY a.ID DESC) AS SearchRowNumber,
        a.ID AS _ProfileID,
        a.Code,
        d.Code AS VIP,
        a.Account,
        a.PassPort,
        a.IdentityCard,
        a.Address,
        a.City,
        c.Code AS Nationality,
        a.HandPhone,
        a.Telephone,
        a.Email,
        a.Keyword,
        a.PostalCode,
        a.Type,
        a.ReturnGuest,
        a.StayNo,
        a.TaxCode,
        a.FullAccount,
        a.HomeAddress,
        a.ARNo,
        a.Website,
        CASE WHEN CONVERT(VARCHAR, a.DateOfBirth, 101) = '01/01/1900' THEN ''
             ELSE CONVERT(VARCHAR, a.DateOfBirth, 104) END AS [DateOfBirth],
        a.AcctContact,
        a.Description,
        a.IsBlackList,
        a.PersonInChargeID
    FROM dbo.Profile a WITH (NOLOCK)
    LEFT OUTER JOIN dbo.Title b ON a.TitleID = b.ID
    LEFT OUTER JOIN dbo.Nationality c ON a.NationalityID = c.ID
    LEFT OUTER JOIN dbo.VIP d ON a.VIPID = d.ID
    WHERE a.Code LIKE '%' + @Code + '%'
        AND (@Type = '' OR (@Type <> '5' AND a.Type = @Type) OR (@Type = '5' AND (a.Type = '5' OR a.Contact = 1)))
        AND (@Account = '' OR a.Account LIKE '%' + @Account + '%')
        AND (@FirstName = '' OR a.FirstName LIKE '%' + @FirstName + '%')
        AND (@Keyword = '' OR a.Keyword LIKE '%' + @Keyword + '%')
        AND (@City = '' OR a.City LIKE '%' + @City + '%')
        AND (@ShowSaleInCharge = '' OR a.PersonInChargeID > 0)
    )
    INSERT INTO #TempResult
    SELECT _ProfileID, Code, VIP, Account, PassPort, IdentityCard, Address,
           City, Nationality, HandPhone, Telephone, Email, Keyword, PostalCode,
           Type, ReturnGuest, StayNo, TaxCode, FullAccount, HomeAddress, ARNo,
           Website, DateOfBirth, AcctContact, Description, IsBlackList, PersonInChargeID
    FROM SearchResults
    WHERE SearchRowNumber > @Skip AND SearchRowNumber <= CONVERT(bigint, @Skip) + @Take
    ORDER BY SearchRowNumber;

    -- Trả về dữ liệu phân trang
    SELECT * FROM #TempResult;

    -- Trả về tổng số bản ghi
    SELECT COUNT(*) AS TotalCount
    FROM dbo.Profile a WITH (NOLOCK)
    LEFT OUTER JOIN dbo.Title b ON a.TitleID = b.ID
    LEFT OUTER JOIN dbo.Nationality c ON a.NationalityID = c.ID
    LEFT OUTER JOIN dbo.VIP d ON a.VIPID = d.ID
    WHERE a.Code LIKE '%' + @Code + '%'
        AND (@Type = '' OR (@Type <> '5' AND a.Type = @Type) OR (@Type = '5' AND (a.Type = '5' OR a.Contact = 1)))
        AND (@Account = '' OR a.Account LIKE '%' + @Account + '%')
        AND (@FirstName = '' OR a.FirstName LIKE '%' + @FirstName + '%')
        AND (@Keyword = '' OR a.Keyword LIKE '%' + @Keyword + '%')
        AND (@City = '' OR a.City LIKE '%' + @City + '%')
        AND (@ShowSaleInCharge = '' OR a.PersonInChargeID > 0);

    -- Xóa bảng tạm
    DROP TABLE #TempResult;
END












