/* Report of staying - form4, columns from frmSearchStayingV4.designer.cs.
   Review and run in the PMS database used by the web application.
   Selection: checked-in/due-out/checked-out stays overlapping the inclusive date range.
   This is a reconstructed procedure, not the original WinForm SQL.
   CustomerType, ward/district, hotel and border gate have no confirmed mapping;
   return empty strings rather than invent administrative codes.
   Designer binds entry date to ArrivalDate and permit expiry to DepartureDate.
   These are hotel dates, not independently verified immigration dates.
*/
CREATE OR ALTER PROCEDURE dbo.SearchStayingV4
    @FromDate datetime,
    @ToDate datetime
AS
BEGIN
    SET NOCOUNT ON;
    IF @FromDate IS NULL OR @ToDate IS NULL OR CONVERT(date, @FromDate) > CONVERT(date, @ToDate)
        THROW 50001, 'Invalid report date range.', 1;

    SELECT ROW_NUMBER() OVER (ORDER BY r.ArrivalDate, r.RoomNo, r.ID) AS STT,
           COALESCE(NULLIF(LTRIM(RTRIM(p.Account)), N''), r.LastName, N'') AS FullName,
           CASE WHEN p.DateOfBirth > '19000101' THEN p.DateOfBirth END AS DateOfBirth,
           CASE LOWER(LTRIM(RTRIM(ISNULL(r.Title, N''))))
               WHEN N'mr.' THEN N'Nam' WHEN N'mr' THEN N'Nam' WHEN N'nam' THEN N'Nam'
               WHEN N'mrs.' THEN N'Nữ' WHEN N'mrs' THEN N'Nữ'
               WHEN N'ms.' THEN N'Nữ' WHEN N'ms' THEN N'Nữ'
               WHEN N'miss' THEN N'Nữ' WHEN N'nữ' THEN N'Nữ' ELSE N'' END AS _Sex,
           CAST(N'' AS nvarchar(50)) AS CustomerType,
           COALESCE(NULLIF(LTRIM(RTRIM(p.IdentityCard)), N''), p.PassPort, N'') AS SoGiayTo,
           CASE WHEN NULLIF(LTRIM(RTRIM(p.IdentityCard)), N'') IS NOT NULL THEN N'Giấy tờ định danh'
                WHEN NULLIF(LTRIM(RTRIM(p.PassPort)), N'') IS NOT NULL THEN N'Hộ chiếu'
                ELSE N'' END AS LoaiGiayTo,
           ISNULL(n.Name, N'') AS NationalName,
           ISNULL(p.Address, N'') AS Address,
           CAST(N'' AS nvarchar(100)) AS Phuong,
           CAST(N'' AS nvarchar(100)) AS Quan,
           ISNULL(p.City, N'') AS Tinh,
           CAST(N'' AS nvarchar(200)) AS KS,
           ISNULL(r.RoomNo, N'') AS RoomNo,
           r.ArrivalDate, r.DepartureDate,
           ISNULL(p.PurposeOfStay, N'') AS PurposeOfStay,
           CAST(N'' AS nvarchar(200)) AS CuaKhau,
           ISNULL(p.Occupation, N'') AS NgheNGhiep,
           ISNULL(r.Comment, N'') AS GhiChu
    FROM dbo.Reservation r
    LEFT JOIN dbo.Profile p ON p.ID = r.ProfileIndividualID
    LEFT JOIN dbo.Nationality n ON n.ID = p.NationalityID
    WHERE r.Status IN (1, 2, 6)
      AND ISNULL(r.RoomID, 0) <> 0
      AND ISNULL(r.RoomType, N'') <> N'XXX'
      AND CONVERT(date, r.ArrivalDate) <= CONVERT(date, @ToDate)
      AND CONVERT(date, r.DepartureDate) >= CONVERT(date, @FromDate)
    ORDER BY r.ArrivalDate, r.RoomNo, r.ID;
END;
GO
