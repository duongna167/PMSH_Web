IF OBJECT_ID('dbo.spRptProfileAddressWeb', 'P') IS NOT NULL
    DROP PROCEDURE dbo.spRptProfileAddressWeb
GO
-- Profile Address for web. Same columns and filters as spRptProfileAddress.
-- Drops the unused Reservation join. Pages with @Skip/@Take so the grid
-- does not pull every profile in one response. @Take <= 0 returns all rows.
CREATE PROCEDURE dbo.spRptProfileAddressWeb
    @ProfileType nvarchar(10),
    @NameStart nvarchar(100),
    @VIPOnly nvarchar(10),
    @Skip int = 0,
    @Take int = 25,
    @Total int = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @Type int = CASE @ProfileType
        WHEN N'INDIVIDUAL' THEN 0
        WHEN N'AGENT' THEN 1
        WHEN N'COMPANY' THEN 2
        WHEN N'SOURCE' THEN 3
        WHEN N'GROUP' THEN 4
        WHEN N'CONTACT' THEN 5
        ELSE NULL
    END;
    DECLARE @Vip bit = CASE WHEN @VIPOnly = N'1' THEN 1 ELSE 0 END;
    DECLARE @Name nvarchar(100) = ISNULL(@NameStart, N'');
    IF @Skip IS NULL OR @Skip < 0 SET @Skip = 0;

    IF @Take IS NULL OR @Take <= 0
    BEGIN
        SELECT g.Account,
               g.City,
               g.Address,
               g.HomeAddress,
               b.Code AS Country,
               d.ZipCode,
               c.Code AS VIP,
               g.Fax,
               g.Email,
               g.Telephone,
               g.HandPhone,
               g.PostalCode
        FROM dbo.Profile AS g WITH (NOLOCK)
             LEFT JOIN dbo.Country AS b WITH (NOLOCK) ON g.CountryID = b.ID
             LEFT JOIN dbo.VIP AS c WITH (NOLOCK) ON g.VIPID = c.ID
             LEFT JOIN dbo.State AS d WITH (NOLOCK) ON g.StateID = d.ID
        WHERE (@Name = N'' OR g.Account LIKE @Name + N'%')
          AND (@Type IS NULL OR g.Type = @Type)
          AND (@Vip = 0 OR g.VIPID > 0)
        ORDER BY g.ID;

        SET @Total = @@ROWCOUNT;
        RETURN;
    END

    SELECT @Total = COUNT_BIG(*)
    FROM dbo.Profile AS g WITH (NOLOCK)
    WHERE (@Name = N'' OR g.Account LIKE @Name + N'%')
      AND (@Type IS NULL OR g.Type = @Type)
      AND (@Vip = 0 OR g.VIPID > 0);

    SELECT g.Account,
           g.City,
           g.Address,
           g.HomeAddress,
           b.Code AS Country,
           d.ZipCode,
           c.Code AS VIP,
           g.Fax,
           g.Email,
           g.Telephone,
           g.HandPhone,
           g.PostalCode
    FROM dbo.Profile AS g WITH (NOLOCK)
         LEFT JOIN dbo.Country AS b WITH (NOLOCK) ON g.CountryID = b.ID
         LEFT JOIN dbo.VIP AS c WITH (NOLOCK) ON g.VIPID = c.ID
         LEFT JOIN dbo.State AS d WITH (NOLOCK) ON g.StateID = d.ID
    WHERE (@Name = N'' OR g.Account LIKE @Name + N'%')
      AND (@Type IS NULL OR g.Type = @Type)
      AND (@Vip = 0 OR g.VIPID > 0)
    ORDER BY g.ID
    OFFSET @Skip ROWS FETCH NEXT @Take ROWS ONLY;
END
GO
