-- Process Change Room Type (Admin Config System). Group 009_12 Config.
-- Reuse existing FormAndFunction.Code if present; INSERT only when missing.
SET NOCOUNT ON;

DECLARE @grpId INT = (SELECT TOP 1 ID FROM FormAndFunctionGroup WITH (NOLOCK) WHERE Code = N'009_12');
IF @grpId IS NULL
BEGIN
    RAISERROR(N'FormAndFunctionGroup 009_12 not found.', 16, 1);
    RETURN;
END;

DECLARE @code NVARCHAR(100) = N'admin_ICC_ChangeRoomType';
DECLARE @name NVARCHAR(200) = N'Process Change Room Type';
DECLARE @sibling NVARCHAR(100) = N'admin_ICC_Room';
DECLARE @now DATETIME = GETDATE();
DECLARE @fnId INT;

IF EXISTS (SELECT 1 FROM FormAndFunction WITH (NOLOCK) WHERE Code = @code)
BEGIN
    UPDATE FormAndFunction
    SET Name = @name,
        Description = @name,
        FormAndFunctionGroupID = @grpId,
        IsHide = 0,
        Inactive = 0,
        UpdatedBy = N'seed',
        UpdatedDate = @now
    WHERE Code = @code;
END
ELSE
BEGIN
    INSERT INTO FormAndFunction
        (Code, Name, Description, ShiftKey, CtrlKey, AltKey, ShortcutKey, FormAndFunctionGroupID,
         CreatedBy, CreatedDate, UpdatedBy, UpdatedDate, IsHide, OrderIndex, Inactive, MappingLinkWeb)
    VALUES
        (@code, @name, @name, 0, 0, 0, N'', @grpId,
         N'seed', @now, N'seed', @now, 0, 0, 0, N'');
END;

SET @fnId = (SELECT TOP 1 ID FROM FormAndFunction WITH (NOLOCK) WHERE Code = @code);

DECLARE @groups TABLE (UserGroupID INT PRIMARY KEY);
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

SELECT f.ID, f.Code, f.Name, g.Code AS GroupCode
FROM FormAndFunction f WITH (NOLOCK)
LEFT JOIN FormAndFunctionGroup g WITH (NOLOCK) ON g.ID = f.FormAndFunctionGroupID
WHERE f.Code = @code;
GO
