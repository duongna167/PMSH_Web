-- Remaining WinForm reports (Rpt_remain + Journal by Cashier and Transaction).
-- FormAndFunction group 012_5. Grant Admin + groups/users that have the sibling code.
SET NOCOUNT ON;

DECLARE @rptId INT = (SELECT TOP 1 ID FROM FormAndFunctionGroup WITH (NOLOCK) WHERE Code = N'012_5');
IF @rptId IS NULL
BEGIN
    RAISERROR(N'FormAndFunctionGroup 012_5 not found.', 16, 1);
    RETURN;
END;

DECLARE @defs TABLE (Code NVARCHAR(100) PRIMARY KEY, Name NVARCHAR(200), Sibling NVARCHAR(100));
INSERT INTO @defs (Code, Name, Sibling) VALUES
    (N'rptJournalByCashierAndTransaction', N'Journal by Cashier and Transaction', N'rptJournalByCashierAndArticle'),
    (N'rptGIHByConfirmation', N'Guest In House by Confirmation', N'rptGIHByRoom'),
    (N'rptDetailTAProduction', N'Report Detail TA Production', N'rpt_OT_TAProduction'),
    (N'rptFeederMarket', N'Feeder Market by Market Segments', N'rptMarketSegmentDetail'),
    (N'rptNationalBySource', N'Market Segments by National sources', N'rptMarketSegmentDetail'),
    (N'rptDepartureByConfirmation', N'Departure by Confirmation', N'rptDepartureReport');

DECLARE @code NVARCHAR(100), @name NVARCHAR(200), @sibling NVARCHAR(100);
DECLARE @fnId INT, @now DATETIME = GETDATE();

DECLARE c CURSOR LOCAL FAST_FORWARD FOR SELECT Code, Name, Sibling FROM @defs;
OPEN c;
FETCH NEXT FROM c INTO @code, @name, @sibling;
WHILE @@FETCH_STATUS = 0
BEGIN
    IF NOT EXISTS (SELECT 1 FROM FormAndFunction WITH (NOLOCK) WHERE Code = @code)
    BEGIN
        INSERT INTO FormAndFunction
            (Code, Name, Description, ShiftKey, CtrlKey, AltKey, ShortcutKey, FormAndFunctionGroupID,
             CreatedBy, CreatedDate, UpdatedBy, UpdatedDate, IsHide, OrderIndex, Inactive, MappingLinkWeb)
        VALUES
            (@code, @name, @name, 0, 0, 0, N'', @rptId,
             N'seed', @now, N'seed', @now, 0, 0, 0, N'');
    END
    ELSE
    BEGIN
        UPDATE FormAndFunction
        SET Name = @name, Description = @name, FormAndFunctionGroupID = @rptId,
            IsHide = 0, Inactive = 0, UpdatedBy = N'seed', UpdatedDate = @now
        WHERE Code = @code;
    END;

    SET @fnId = (SELECT TOP 1 ID FROM FormAndFunction WITH (NOLOCK) WHERE Code = @code);

    DECLARE @groups TABLE (UserGroupID INT PRIMARY KEY);
    DELETE FROM @groups;
    INSERT INTO @groups (UserGroupID)
    SELECT ID FROM UserGroup WITH (NOLOCK) WHERE Code = N'Admin' OR Name = N'Administrator'
    UNION
    SELECT DISTINCT d.UserGroupID
    FROM UserGroupRightDistribution d WITH (NOLOCK)
    INNER JOIN FormAndFunction f WITH (NOLOCK) ON f.ID = d.FormAndFunctionID
    WHERE f.Code = @sibling AND ISNULL(d.FormAndFunctionID, 0) > 0;

    INSERT INTO UserGroupRightDistribution
        (FormAndFunctionID, UserGroupID, ViewRight, CreateRight, ModifyRight, DeleteRight, SpecialRight,
         CreatedBy, CreatedDate, UpdatedBy, UpdatedDate, FormAndFunctionDataID)
    SELECT @fnId, g.UserGroupID, 1, 1, 1, 1, 1, N'seed', @now, N'seed', @now, 0
    FROM @groups g
    WHERE NOT EXISTS (
        SELECT 1 FROM UserGroupRightDistribution d WITH (NOLOCK)
        WHERE d.UserGroupID = g.UserGroupID AND d.FormAndFunctionID = @fnId
    );

    INSERT INTO UserRightDistribution
        (FormAndFunctionID, UserID, ViewRight, CreateRight, ModifyRight, DeleteRight, SpecialRight,
         CreatedBy, CreatedDate, UpdatedBy, UpdatedDate, FormAndFunctionDataID)
    SELECT @fnId, d.UserID, 1, 1, 1, 1, 1, N'seed', @now, N'seed', @now, 0
    FROM UserRightDistribution d WITH (NOLOCK)
    INNER JOIN FormAndFunction f WITH (NOLOCK) ON f.ID = d.FormAndFunctionID
    INNER JOIN Users u WITH (NOLOCK) ON u.ID = d.UserID
    WHERE f.Code = @sibling
      AND ISNULL(d.FormAndFunctionID, 0) > 0
      AND NOT EXISTS (SELECT 1 FROM @groups g WHERE g.UserGroupID = u.UserGroupID)
      AND NOT EXISTS (
          SELECT 1 FROM UserRightDistribution x WITH (NOLOCK)
          WHERE x.UserID = d.UserID AND x.FormAndFunctionID = @fnId
      );

    FETCH NEXT FROM c INTO @code, @name, @sibling;
END
CLOSE c;
DEALLOCATE c;

SELECT f.Code, f.Name, f.ID
FROM FormAndFunction f
INNER JOIN @defs d ON d.Code = f.Code
ORDER BY f.Code;
GO
