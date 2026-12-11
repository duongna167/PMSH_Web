-- Exact operations applied to oneSPMS_WEB during this audit.
-- Preserve the verified backup and inspect the apply journal before reuse.
-- These batches describe the original upgrade; CREATE statements are not rerunnable.
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET ARITHABORT ON;
SET NUMERIC_ROUNDABORT OFF;
GO

-- create_table dbo.accesscontrol
CREATE TABLE [dbo].[AccessControl] (
[ID] int IDENTITY(1,1) NOT NULL,
[ACCode] varchar(50) NOT NULL,
[GuestType] int NOT NULL,
[RoomNo] varchar(50) NULL,
[GuestName] nvarchar(50) NULL,
[BeginTime] datetime NOT NULL,
[EndTime] datetime NOT NULL,
[Status] int NOT NULL,
[FaceID] varbinary(max) NULL,
[CardID] varchar(50) NULL,
[CreatedBy] nvarchar(50) NOT NULL,
[CreatedDate] datetime NOT NULL,
[UpdatedBy] nvarchar(50) NOT NULL,
[UpdatedDate] datetime NOT NULL,
CONSTRAINT [PK_AccessControl] PRIMARY KEY CLUSTERED ([ID] ASC)
);
GO

-- create_table dbo.accesscontroldevice
CREATE TABLE [dbo].[AccessControlDevice] (
[ID] int IDENTITY(1,1) NOT NULL,
[DeviceName] nvarchar(100) NOT NULL,
[DeviceIP] varchar(100) NOT NULL,
[DevicePort] varchar(20) NOT NULL,
[Type] int NOT NULL,
[Description] nvarchar(150) NULL,
[IsActive] bit NOT NULL,
[UserLogin] nvarchar(150) NOT NULL,
[Password] nvarchar(150) NOT NULL,
[ComputerConfig] nvarchar(100) NULL,
CONSTRAINT [PK_AccessControlDevice] PRIMARY KEY CLUSTERED ([ID] ASC)
);
GO

-- create_table dbo.accountingoutput
CREATE TABLE [dbo].[AccountingOutPut] (
[ID] int IDENTITY(1,1) NOT NULL,
[TransDate] datetime NULL,
[InvoiceNo] nvarchar(50) NULL,
[AccountCode] nvarchar(50) NULL,
[AccountName] nvarchar(50) NULL,
[CustomerCode] nvarchar(50) NULL,
[CustomerTaxCode] nvarchar(50) NULL,
[CustomerName] nvarchar(60) NULL,
[Description] nvarchar(80) NULL,
[D_C] nvarchar(50) NULL,
[USD] decimal(18,0) NULL,
[VND] decimal(18,0) NULL,
[MaBoPhan] nvarchar(50) NULL,
[MaDoanhThu] nvarchar(50) NULL,
[NhomDK] int NULL,
[MaBPDC] nvarchar(50) NULL,
[Note] nvarchar(50) NULL,
[TaxRate] int NULL,
[VNDBeforeTax] decimal(18,3) NULL,
[TransactionCode] nvarchar(500) NULL
);
GO

-- create_table dbo.block
CREATE TABLE [dbo].[Block] (
[ID] int IDENTITY(1,1) NOT NULL,
[Code] nvarchar(20) NULL,
[Name] nvarchar(100) NULL,
[Description] nvarchar(150) NULL,
[UserInsertID] int NULL,
[CreateDate] datetime NULL,
[UserUpdateID] int NULL,
[UpdateDate] datetime NULL,
[TotalAvail] int NULL,
[TotalRoomNight] int NULL,
[CreatedDate] datetime NULL,
[UpdatedBy] nvarchar(50) NULL,
[UpdatedDate] datetime NULL,
[Inactive] bit NULL,
[CreatedBy] nvarchar(50) NULL
);
GO

-- create_table dbo.buildreservations
CREATE TABLE [dbo].[BuildReservations] (
[ID] int IDENTITY(1,1) NOT NULL,
[InvTypeCode] nvarchar(50) NULL,
[RatePlanCode] nvarchar(50) NULL,
[RoomName] nvarchar(50) NULL,
[CurrencyCode] nvarchar(50) NULL,
[TimeStamp] datetime NULL,
[EchoToken] nvarchar(50) NULL,
[BookingLimit] int NULL,
[Amount] decimal(18,2) NULL,
[StartDate] datetime NULL,
[EndDate] datetime NULL,
[Mon] bit NULL,
[Tue] bit NULL,
[Weds] bit NULL,
[Thur] bit NULL,
[Fri] bit NULL,
[Sat] bit NULL,
[Sun] bit NULL,
[CreatedDate] datetime NULL,
[CreatedBy] nvarchar(50) NULL,
[IsTransfer] bit NULL,
CONSTRAINT [PK_BuildReservations] PRIMARY KEY CLUSTERED ([ID] ASC)
);
GO

-- create_table dbo.buildreservationsdetail
CREATE TABLE [dbo].[BuildReservationsDetail] (
[ID] int IDENTITY(1,1) NOT NULL,
[BuildReservationsID] int NULL,
[RoomTypeName] nvarchar(150) NULL,
[Date] datetime NULL,
[Quantity] decimal(18,0) NULL,
[Price] decimal(18,0) NULL,
CONSTRAINT [PK_BuildReservationsDetail] PRIMARY KEY CLUSTERED ([ID] ASC)
);
GO

-- create_table dbo.commission
CREATE TABLE [dbo].[Commission] (
[ID] int IDENTITY(1,1) NOT NULL,
[Code] varchar(50) NULL,
[Description] varchar(500) NULL,
[Active] int NULL,
[CalculateType] int NULL,
[CreatedBy] varchar(50) NULL,
[CreatedDate] datetime NULL,
[UpdatedBy] varchar(50) NULL,
[UpdatedDate] datetime NULL,
CONSTRAINT [PK_Commission] PRIMARY KEY CLUSTERED ([ID] ASC)
);
GO

-- create_table dbo.commissiondetail
CREATE TABLE [dbo].[CommissionDetail] (
[ID] int IDENTITY(1,1) NOT NULL,
[CommissionID] int NULL,
[StartDate] datetime NULL,
[EndDate] datetime NULL,
[TransactionCode] varchar(50) NULL,
[Description] varchar(500) NULL,
[CurrencyID] varchar(3) NULL,
[AmountAfterTax] decimal(18,2) NULL,
[AmountBeforeTax] decimal(18,2) NULL,
[CommissionPercent] decimal(18,2) NULL,
[PostingType] int NULL,
[PostingDate] datetime NULL,
[CreatedBy] varchar(50) NULL,
[CreatedDate] datetime NULL,
[UpdatedBy] varchar(50) NULL,
[UpdatedDate] datetime NULL,
CONSTRAINT [PK_CommissionDetail] PRIMARY KEY CLUSTERED ([ID] ASC)
);
GO

-- create_table dbo.einvoiceprovider
CREATE TABLE [dbo].[EInvoiceProvider] (
[ID] int IDENTITY(1,1) NOT NULL,
[Code] nvarchar(50) NOT NULL,
[Name] nvarchar(150) NOT NULL,
[Description] nvarchar(500) NULL,
[LogoPath] nvarchar(500) NULL,
[Inactive] bit NOT NULL DEFAULT ((0)),
[CreatedBy] nvarchar(100) NULL,
[CreatedDate] datetime NOT NULL DEFAULT (getdate()),
[UpdatedBy] nvarchar(100) NULL,
[UpdatedDate] datetime NULL,
CONSTRAINT [PK_EInvoiceProvider] PRIMARY KEY CLUSTERED ([ID] ASC),
CONSTRAINT [UQ_EInvoiceProvider_Code] UNIQUE NONCLUSTERED ([Code] ASC)
);
GO

-- create_table dbo.einvoiceproviderbodyfield
CREATE TABLE [dbo].[EInvoiceProviderBodyField] (
[ID] int IDENTITY(1,1) NOT NULL,
[ProviderID] int NOT NULL,
[OperationCode] nvarchar(50) NOT NULL,
[JsonPath] nvarchar(500) NOT NULL,
[SourceType] nvarchar(30) NOT NULL,
[SourceValue] nvarchar(500) NULL,
[DataType] nvarchar(30) NOT NULL DEFAULT ('STRING'),
[IsRequired] bit NOT NULL DEFAULT ((0)),
[DefaultValue] nvarchar(max) NULL,
[FormatString] nvarchar(100) NULL,
[OmitWhenNull] bit NOT NULL DEFAULT ((1)),
[DisplayOrder] int NOT NULL DEFAULT ((0)),
[Inactive] bit NOT NULL DEFAULT ((0)),
[CreatedBy] nvarchar(100) NULL,
[CreatedDate] datetime NOT NULL DEFAULT (getdate()),
[UpdatedBy] nvarchar(100) NULL,
[UpdatedDate] datetime NULL,
[DocumentType] nvarchar(20) NULL,
[RootName] nvarchar(100) NULL,
[CollectionName] nvarchar(100) NULL,
[ItemPath] nvarchar(500) NULL,
CONSTRAINT [PK_EInvoiceProviderBodyField] PRIMARY KEY CLUSTERED ([ID] ASC)
);
GO

-- create_table dbo.einvoiceproviderexecutionlog
CREATE TABLE [dbo].[EInvoiceProviderExecutionLog] (
[ID] bigint IDENTITY(1,1) NOT NULL,
[PropertyID] int NOT NULL,
[FolioVATID] int NULL,
[ProviderID] int NOT NULL,
[OperationID] int NOT NULL,
[OperationCode] nvarchar(100) NOT NULL,
[ProviderKey] nvarchar(100) NULL,
[Pattern] nvarchar(50) NULL,
[Serial] nvarchar(50) NULL,
[InvoiceNo] nvarchar(50) NULL,
[InvoiceDate] date NULL,
[VerificationCode] nvarchar(200) NULL,
[KeySearch] nvarchar(200) NULL,
[HttpSuccess] bit NOT NULL DEFAULT ((0)),
[HttpStatusCode] int NULL,
[ProviderSuccess] bit NOT NULL DEFAULT ((0)),
[ProviderCode] int NULL,
[RequestUrl] nvarchar(1000) NULL,
[RequestBody] nvarchar(max) NULL,
[RawResponse] nvarchar(max) NULL,
[ElapsedMilliseconds] bigint NULL,
[ErrorMessage] nvarchar(2000) NULL,
[CreatedBy] nvarchar(100) NULL,
[CreatedDate] datetime2(7) NOT NULL DEFAULT (sysdatetime()),
[SourceType] varchar(10) NULL,
[SourceRecordID] int NULL,
CONSTRAINT [PK_EInvoiceProviderExecutionLog] PRIMARY KEY CLUSTERED ([ID] ASC)
);
GO

-- create_table dbo.einvoiceproviderfield
CREATE TABLE [dbo].[EInvoiceProviderField] (
[ID] int IDENTITY(1,1) NOT NULL,
[ProviderID] int NOT NULL,
[FieldCode] nvarchar(100) NOT NULL,
[DisplayName] nvarchar(200) NOT NULL,
[Description] nvarchar(500) NULL,
[DataType] nvarchar(30) NOT NULL,
[ControlType] nvarchar(30) NOT NULL,
[IsRequired] bit NOT NULL DEFAULT ((0)),
[IsEncrypted] bit NOT NULL DEFAULT ((0)),
[IsReadOnly] bit NOT NULL DEFAULT ((0)),
[DefaultValue] nvarchar(max) NULL,
[Placeholder] nvarchar(300) NULL,
[MaxLength] int NULL,
[RegexPattern] nvarchar(500) NULL,
[GroupName] nvarchar(150) NULL,
[DisplayOrder] int NOT NULL DEFAULT ((0)),
[ColumnWidth] int NOT NULL DEFAULT ((6)),
[Inactive] bit NOT NULL DEFAULT ((0)),
[CreatedBy] nvarchar(100) NULL,
[CreatedDate] datetime NOT NULL DEFAULT (getdate()),
[UpdatedBy] nvarchar(100) NULL,
[UpdatedDate] datetime NULL,
[VisibleWhenFieldCode] nvarchar(100) NULL,
[VisibleWhenOperator] nvarchar(20) NULL,
[VisibleWhenValue] nvarchar(200) NULL,
CONSTRAINT [PK_EInvoiceProviderField] PRIMARY KEY CLUSTERED ([ID] ASC),
CONSTRAINT [UQ_EInvoiceProviderField_Provider_FieldCode] UNIQUE NONCLUSTERED ([ProviderID] ASC,[FieldCode] ASC)
);
GO

-- create_table dbo.einvoiceproviderfieldoption
CREATE TABLE [dbo].[EInvoiceProviderFieldOption] (
[ID] int IDENTITY(1,1) NOT NULL,
[ProviderFieldID] int NOT NULL,
[OptionValue] nvarchar(150) NOT NULL,
[OptionText] nvarchar(250) NOT NULL,
[IsDefault] bit NOT NULL DEFAULT ((0)),
[DisplayOrder] int NOT NULL DEFAULT ((0)),
[Inactive] bit NOT NULL DEFAULT ((0)),
[CreatedBy] nvarchar(100) NULL,
[CreatedDate] datetime NOT NULL DEFAULT (getdate()),
[UpdatedBy] nvarchar(100) NULL,
[UpdatedDate] datetime NULL,
CONSTRAINT [PK_EInvoiceProviderFieldOption] PRIMARY KEY CLUSTERED ([ID] ASC),
CONSTRAINT [UQ_EInvoiceProviderFieldOption_Value] UNIQUE NONCLUSTERED ([ProviderFieldID] ASC,[OptionValue] ASC)
);
GO

-- create_table dbo.einvoiceprovidermapping
CREATE TABLE [dbo].[EInvoiceProviderMapping] (
[ID] int IDENTITY(1,1) NOT NULL,
[OperationID] int NOT NULL,
[MappingLocation] nvarchar(30) NOT NULL,
[TargetPath] nvarchar(500) NOT NULL,
[SourceType] nvarchar(30) NOT NULL,
[SourceValue] nvarchar(max) NULL,
[DataType] nvarchar(30) NOT NULL DEFAULT ('STRING'),
[IsRequired] bit NOT NULL DEFAULT ((0)),
[DefaultValue] nvarchar(max) NULL,
[FormatString] nvarchar(100) NULL,
[OmitWhenNull] bit NOT NULL DEFAULT ((1)),
[PrefixValue] nvarchar(200) NULL,
[SuffixValue] nvarchar(200) NULL,
[DisplayOrder] int NOT NULL DEFAULT ((0)),
[Inactive] bit NOT NULL DEFAULT ((0)),
[CreatedBy] nvarchar(100) NULL,
[CreatedDate] datetime NOT NULL DEFAULT (getdate()),
[UpdatedBy] nvarchar(100) NULL,
[UpdatedDate] datetime NULL,
[ConditionSourceType] nvarchar(30) NULL,
[ConditionSourceValue] nvarchar(500) NULL,
[ConditionOperator] nvarchar(30) NULL,
[ConditionExpectedValue] nvarchar(500) NULL,
CONSTRAINT [PK_EInvoiceProviderMapping] PRIMARY KEY CLUSTERED ([ID] ASC)
);
GO

-- create_table dbo.einvoiceprovideroperation
CREATE TABLE [dbo].[EInvoiceProviderOperation] (
[ID] int IDENTITY(1,1) NOT NULL,
[ProviderID] int NOT NULL,
[OperationCode] nvarchar(50) NOT NULL,
[OperationName] nvarchar(150) NULL,
[HttpMethod] nvarchar(10) NOT NULL DEFAULT ('POST'),
[EndpointPath] nvarchar(500) NOT NULL,
[ContentType] nvarchar(100) NOT NULL DEFAULT ('application/json'),
[TimeoutSeconds] int NOT NULL DEFAULT ((60)),
[IsAuthenticationRequired] bit NOT NULL DEFAULT ((1)),
[SuccessStatusCodes] nvarchar(100) NULL,
[Inactive] bit NOT NULL DEFAULT ((0)),
[CreatedBy] nvarchar(100) NULL,
[CreatedDate] datetime NOT NULL DEFAULT (getdate()),
[UpdatedBy] nvarchar(100) NULL,
[UpdatedDate] datetime NULL,
[BodyType] nvarchar(50) NULL,
[ExternalMethodCode] nvarchar(50) NULL,
[ActionCode] nvarchar(50) NULL,
[Description] nvarchar(500) NULL,
[DisplayOrder] int NOT NULL DEFAULT ((0)),
[BusinessActionCode] varchar(50) NULL,
[AuthenticationOperationID] int NULL,
CONSTRAINT [PK_EInvoiceProviderOperation] PRIMARY KEY CLUSTERED ([ID] ASC)
);
GO

-- create_table dbo.einvoiceproviderresponserule
CREATE TABLE [dbo].[EInvoiceProviderResponseRule] (
[ID] int IDENTITY(1,1) NOT NULL,
[OperationID] int NOT NULL,
[RuleCode] nvarchar(50) NOT NULL,
[SourcePath] nvarchar(500) NULL,
[Operator] nvarchar(30) NOT NULL,
[ExpectedValue] nvarchar(500) NULL,
[ResultType] nvarchar(20) NOT NULL,
[Priority] int NOT NULL DEFAULT ((0)),
[Inactive] bit NOT NULL DEFAULT ((0)),
[CreatedBy] nvarchar(100) NULL,
[CreatedDate] datetime NOT NULL DEFAULT (getdate()),
[UpdatedBy] nvarchar(100) NULL,
[UpdatedDate] datetime NULL,
CONSTRAINT [PK_EInvoiceProviderResponseRule] PRIMARY KEY CLUSTERED ([ID] ASC)
);
GO

-- create_table dbo.fointernalmessage
CREATE TABLE [dbo].[FOInternalMessage] (
[ID] int IDENTITY(1,1) NOT NULL,
[Message] nvarchar(max) NOT NULL,
[FromDate] date NOT NULL,
[ToDate] date NOT NULL,
[IsDelete] bit NOT NULL DEFAULT ((0)),
[UserInsertID] int NULL,
[CreateDate] datetime NULL,
[UserUpdateID] int NULL,
[UpdateDate] datetime NULL,
[ToDepartmentID] int NOT NULL DEFAULT ((0)),
[ToDepartmentIDs] nvarchar(500) NULL,
CONSTRAINT [PK__FOIntern__3214EC27BA57BD37] PRIMARY KEY CLUSTERED ([ID] ASC)
);
GO

-- create_table dbo.fointernalmessagereceived
CREATE TABLE [dbo].[FOInternalMessageReceived] (
[ID] int IDENTITY(1,1) NOT NULL,
[MessageID] int NOT NULL,
[UserID] int NOT NULL,
[ReceivedDate] datetime NOT NULL,
CONSTRAINT [PK__FOIntern__3214EC2729C18781] PRIMARY KEY CLUSTERED ([ID] ASC),
CONSTRAINT [UQ_FOInternalMessageReceived] UNIQUE NONCLUSTERED ([MessageID] ASC,[UserID] ASC)
);
GO

-- create_table dbo.foliovat
CREATE TABLE [dbo].[FolioVAT] (
[ID] int IDENTITY(1,1) NOT NULL,
[ReservationID] int NULL,
[FolioID] int NULL,
[VATDate] datetime NULL,
[FormNo] nvarchar(15) NULL,
[SerialNo] varchar(50) NULL,
[InvoiceNo] varchar(50) NULL,
[Amount] decimal(18,2) NULL,
[AmountVAT5] decimal(18,2) NULL,
[AmountVAT10] decimal(18,2) NULL,
[AmountIncludedTax] decimal(18,2) NULL,
[PaymentMethod] nvarchar(150) NULL,
[ExchangeRate] decimal(18,2) NULL,
[CurrencyID] nvarchar(50) NULL,
[Note] nvarchar(500) NULL,
[Customer_Name] nvarchar(250) NULL,
[Customer_Company] nvarchar(250) NULL,
[Customer_Address] nvarchar(250) NULL,
[Customer_Tel] nvarchar(250) NULL,
[Customer_Fax] varchar(50) NULL,
[Customer_TaxCode] varchar(50) NULL,
[Status] tinyint NULL,
[CreatedDate] datetime NULL,
[CreatedBy] varchar(20) NULL,
[UpdatedDate] datetime NULL,
[UpdatedBy] varchar(20) NULL,
[CountPrint] tinyint NULL,
[CountSend] tinyint NULL,
[IsManualCreate] bit NOT NULL DEFAULT ((0)),
[LicenseID] tinyint NOT NULL DEFAULT ((0)),
[IsSummaryVAT] bit NOT NULL DEFAULT ((0)),
[PrintVATID] int NULL,
[SummaryVATType] tinyint NOT NULL DEFAULT ((0)),
[IsNoName] bit NOT NULL DEFAULT ((0)),
[IsMasterVAT] bit NOT NULL DEFAULT ((0)),
[TransactionDate] datetime NULL DEFAULT ('1900/1/1'),
[IsModify] bit NULL DEFAULT ((0)),
[IsCancel] bit NULL DEFAULT ((0)),
[IsSameProfile] bit NULL DEFAULT ((0)),
[ProfileID] int NULL,
[IsTransfer] bit NULL,
[ProfileCompanyID] int NULL,
CONSTRAINT [PK__FolioVAT__35BCFE0A] PRIMARY KEY CLUSTERED ([ID] ASC)
);
GO

-- create_table dbo.foliovatdetail
CREATE TABLE [dbo].[FolioVATDetail] (
[ID] int IDENTITY(1,1) NOT NULL,
[FolioDetailID] int NULL,
[FolioVATID] int NULL,
[Amount] decimal(18,2) NULL,
[VAT] int NULL,
[VATAmount] decimal(18,2) NULL,
[AmountIncludedTax] decimal(18,2) NULL,
[Status] tinyint NULL,
[CreatedDate] datetime NULL,
[CreatedBy] nvarchar(20) NULL,
[UpdatedDate] datetime NULL,
[UpdatedBy] nvarchar(20) NULL,
[Svc] decimal(9,3) NULL,
[SvcAmount] decimal(18,2) NULL,
[Price] decimal(18,2) NULL,
[Quantity] decimal(18,2) NULL,
[ProfileID] int NULL,
CONSTRAINT [PK__FolioVATDe__398D8EEE] PRIMARY KEY CLUSTERED ([ID] ASC)
);
GO

-- create_table dbo.groupandowner
CREATE TABLE [dbo].[GroupAndOwner] (
[ID] int IDENTITY(1,1) NOT NULL,
[GroupOwnerID] int NOT NULL,
[RoomOwnerID] int NULL,
[CreatedBy] nvarchar(50) NULL DEFAULT (''),
[CreatedDate] datetime NULL DEFAULT ('1900/1/1'),
[UpdatedBy] nvarchar(50) NULL DEFAULT (''),
[UpdatedDate] datetime NULL DEFAULT ('1900/1/1'),
CONSTRAINT [PK_GroupAndOwner] PRIMARY KEY CLUSTERED ([ID] ASC)
);
GO

-- create_table dbo.groupowner
CREATE TABLE [dbo].[GroupOwner] (
[ID] int IDENTITY(1,1) NOT NULL,
[GroupOwnerCode] varchar(50) NULL,
[GroupOwnerName] nvarchar(250) NULL,
[Description] nvarchar(250) NULL,
[Contact] varchar(50) NULL,
[Address] nvarchar(250) NULL,
[Email] varchar(50) NULL,
[Telephone] varchar(50) NULL,
[CreatedBy] nvarchar(50) NULL DEFAULT (''),
[CreatedDate] datetime NULL DEFAULT ('1900/1/1'),
[UpdatedBy] nvarchar(50) NULL DEFAULT (''),
[UpdatedDate] datetime NULL DEFAULT ('1900/1/1'),
CONSTRAINT [PK_GroupOwner] PRIMARY KEY CLUSTERED ([ID] ASC)
);
GO

-- create_table dbo.interfacelock
CREATE TABLE [dbo].[InterfaceLock] (
[ID] int IDENTITY(1,1) NOT NULL,
[ReaderType] int NULL,
[PortNo] int NULL,
[HotelType] int NULL,
[DatatBaseType] int NULL,
[ServerName] nvarchar(100) NULL,
[UserID] nvarchar(50) NULL,
[UserPassword] nvarchar(100) NULL,
[PowerSwitchType] int NULL,
[PowerSwitchSectorNo] nvarchar(10) NULL,
[PowerSwitchSystemID] nvarchar(100) NULL,
[KeyCode] nvarchar(50) NULL,
[PowerSwitchPwd] nvarchar(50) NULL,
[HotelPwd] nvarchar(50) NULL,
CONSTRAINT [PK__Interfac__3214EC27F25EACFD] PRIMARY KEY CLUSTERED ([ID] ASC)
);
GO

-- create_table dbo.logsiteminder
CREATE TABLE [dbo].[LogSiteMinder] (
[ID] int IDENTITY(1,1) NOT NULL,
[ResStatus] nvarchar(150) NULL,
[TimeGet] nvarchar(150) NULL,
[Notify] nvarchar(150) NULL,
[Transfer] bit NULL,
[UpdateAvail] nvarchar(150) NULL,
[XML] nvarchar(max) NULL,
CONSTRAINT [PK_LogSiteMinder] PRIMARY KEY CLUSTERED ([ID] ASC)
);
GO

-- create_table dbo.mappingsiteminder
CREATE TABLE [dbo].[MappingSiteMinder] (
[RoomTypeID] int NOT NULL,
[RoomType] nvarchar(150) NOT NULL,
[InvTypeCode] nvarchar(150) NOT NULL,
[RatePlanCode] nvarchar(150) NOT NULL,
[Description] nvarchar(150) NULL
);
GO

-- create_table dbo.ownerservicefee
CREATE TABLE [dbo].[OwnerServiceFee] (
[ID] int IDENTITY(1,1) NOT NULL,
[TransactionCode] varchar(50) NULL,
[Price] decimal(18,2) NULL,
[FromDate] datetime NULL,
[ToDate] datetime NULL,
[CreateBy] varchar(50) NULL,
[CreateDate] datetime NULL,
[UpdateBy] varchar(50) NULL,
[UpdateDate] datetime NULL,
CONSTRAINT [PK_OwnerServiceFee] PRIMARY KEY CLUSTERED ([ID] ASC)
);
GO

-- create_table dbo.permissionmapping
CREATE TABLE [dbo].[PermissionMapping] (
[ID] int IDENTITY(1,1) NOT NULL,
[FormAndFunctionID] int NOT NULL,
[Name] nvarchar(255) NOT NULL,
[CreatedDate] datetime NOT NULL DEFAULT (getdate()),
[CreatedBy] nvarchar(100) NOT NULL,
[UpdatedDate] datetime NULL,
[UpdatedBy] nvarchar(100) NULL,
CONSTRAINT [PK__Permissi__3214EC27E7CCF20B] PRIMARY KEY CLUSTERED ([ID] ASC)
);
GO

-- create_table dbo.pos_vat_detail
CREATE TABLE [dbo].[POS_VAT_Detail] (
[ID] int IDENTITY(1,1) NOT NULL,
[CheckNo] nvarchar(50) NULL,
[Code] nvarchar(50) NULL,
[Name] nvarchar(150) NULL,
[Unit] nvarchar(50) NULL,
[Quantity] decimal(18,2) NULL,
[Price] decimal(18,0) NULL,
[Amount] decimal(18,0) NULL,
[CreatedBy] nvarchar(50) NULL,
[CreatedDate] datetime NULL,
[Unclose] nvarchar(50) NULL,
[VAT] decimal(18,2) NULL
);
GO

-- create_table dbo.property_einvoice
CREATE TABLE [dbo].[Property_Einvoice] (
[ID] int IDENTITY(1,1) NOT NULL,
[Code] nvarchar(50) NULL,
[Name] nvarchar(100) NULL,
[Description] nvarchar(100) NULL,
[Database_IP] nvarchar(50) NULL,
[Database_Name] nvarchar(50) NULL,
[Database_User] nvarchar(50) NULL,
[Database_Password] nvarchar(200) NULL,
[Api_Name] nvarchar(50) NULL,
[Api_link] nvarchar(150) NULL,
[Api_User] nvarchar(50) NULL,
[Api_Password] nvarchar(50) NULL,
[Inactive] bit NULL,
[CreatedBy] nvarchar(50) NULL,
[CreatedDate] datetime NULL,
[UpdatedBy] nvarchar(50) NULL,
[UpdatedDate] datetime NULL,
[TaxCode] nvarchar(50) NULL,
[InvoiceSearchSP] nvarchar(200) NULL,
[ProviderType] nvarchar(20) NULL,
[SourceType] varchar(10) NOT NULL DEFAULT ('PMS'),
[InvoiceDetailSP] nvarchar(200) NULL,
CONSTRAINT [PK_Property_Einvoice] PRIMARY KEY CLUSTERED ([ID] ASC)
);
GO

-- create_table dbo.property_einvoiceprovider
CREATE TABLE [dbo].[Property_EInvoiceProvider] (
[ID] int IDENTITY(1,1) NOT NULL,
[PropertyID] int NOT NULL,
[ProviderID] int NOT NULL,
[IsDefault] bit NOT NULL DEFAULT ((1)),
[Inactive] bit NOT NULL DEFAULT ((0)),
[CreatedBy] nvarchar(100) NULL,
[CreatedDate] datetime NOT NULL DEFAULT (getdate()),
[UpdatedBy] nvarchar(100) NULL,
[UpdatedDate] datetime NULL,
CONSTRAINT [PK_Property_EInvoiceProvider] PRIMARY KEY CLUSTERED ([ID] ASC),
CONSTRAINT [UQ_Property_EInvoiceProvider] UNIQUE NONCLUSTERED ([PropertyID] ASC,[ProviderID] ASC)
);
GO

-- create_table dbo.property_einvoiceprovidervalue
CREATE TABLE [dbo].[Property_EInvoiceProviderValue] (
[ID] int IDENTITY(1,1) NOT NULL,
[PropertyProviderID] int NOT NULL,
[ProviderFieldID] int NOT NULL,
[FieldValue] nvarchar(max) NULL,
[CreatedBy] nvarchar(100) NULL,
[CreatedDate] datetime NOT NULL DEFAULT (getdate()),
[UpdatedBy] nvarchar(100) NULL,
[UpdatedDate] datetime NULL,
CONSTRAINT [PK_Property_EInvoiceProviderValue] PRIMARY KEY CLUSTERED ([ID] ASC),
CONSTRAINT [UQ_Property_EInvoiceProviderValue] UNIQUE NONCLUSTERED ([PropertyProviderID] ASC,[ProviderFieldID] ASC)
);
GO

-- create_table dbo.reportauto
CREATE TABLE [dbo].[ReportAuto] (
[ID] int IDENTITY(1,1) NOT NULL,
[Name] nvarchar(255) NULL,
[Status] int NULL,
[CreatedDate] datetime NULL,
[CreatedBy] nvarchar(250) NULL,
[UpdatedDate] datetime NULL,
[UpdatedBy] nvarchar(250) NULL,
[StoreProc] nvarchar(250) NULL,
CONSTRAINT [PK__ReportAu__3214EC2722B7986F] PRIMARY KEY CLUSTERED ([ID] ASC)
);
GO

-- create_table dbo.roomownerprofile
CREATE TABLE [dbo].[RoomOwnerProfile] (
[ID] int IDENTITY(1,1) NOT NULL,
[OwnerCode] varchar(50) NULL,
[OwnerName] nvarchar(50) NULL,
[RoomNo] varchar(50) NULL,
[RoomID] int NULL,
[CreatedBy] nvarchar(50) NULL DEFAULT (''),
[CreatedDate] datetime NULL DEFAULT ('1900/1/1'),
[UpdatedBy] nvarchar(50) NULL DEFAULT (''),
[UpdatedDate] datetime NULL DEFAULT ('1900/1/1'),
CONSTRAINT [PK_RoomOwner] PRIMARY KEY CLUSTERED ([ID] ASC)
);
GO

-- create_table dbo.rpttrialbalance1
CREATE TABLE [dbo].[RptTrialBalance1] (
[BoldField] nvarchar(100) NULL,
[Code] nvarchar(200) NULL,
[Description] nvarchar(200) NULL,
[Amount] decimal(18,2) NULL,
[Seq] int NULL
);
GO

-- create_table dbo.tbladjustinvoicelog
CREATE TABLE [dbo].[tblAdjustInvoiceLog] (
[ID] int IDENTITY(1,1) NOT NULL,
[FolioVATID] int NULL,
[LogDate] datetime NULL,
[LogIndex] int NULL,
[Status] bit NULL,
[InputKeyOld] nvarchar(250) NULL,
[InputKeyAdj] nvarchar(250) NULL,
[ReturnValue] nvarchar(250) NULL,
[TotalReturn] nvarchar(550) NULL
);
GO

-- create_table dbo.tblchungtu
CREATE TABLE [dbo].[tblChungTu] (
[ID] int IDENTITY(1,1) NOT NULL,
[Ngay_ct] datetime NULL,
[MaTK] nvarchar(15) NULL,
[TenTK] nvarchar(50) NULL,
[MaKH] nvarchar(15) NULL,
[TenKH] nvarchar(50) NULL,
[DienGiai] nvarchar(50) NULL,
[PSNoUSD] decimal(18,0) NULL,
[PSCoUSD] decimal(18,0) NULL,
[PSNoVND] decimal(18,0) NULL,
[PSCoVND] decimal(18,0) NULL,
[BoPhan] nvarchar(50) NULL,
[MaDT] nvarchar(50) NULL,
[MaBPDC] nvarchar(50) NULL,
[NhomDK] int NULL
);
GO

-- create_table dbo.tblimportdes
CREATE TABLE [dbo].[tblImportDes] (
[RoomTypeCode] nvarchar(50) NULL,
[Description] nvarchar(50) NULL
);
GO

-- create_table dbo.tblimportroomtypecode
CREATE TABLE [dbo].[tblImportRoomTypeCode] (
[RoomNo] nvarchar(50) NULL,
[RoomTypeCode] nvarchar(50) NULL,
[RoomTypeID] int NULL
);
GO

-- create_table dbo.tblinvoicechangelog
CREATE TABLE [dbo].[tblInvoiceChangeLog] (
[ID] int IDENTITY(1,1) NOT NULL,
[FolioVATID] int NULL,
[LogDate] datetime NULL,
[LogIndex] int NULL,
[Status] bit NULL,
[InputKey] nvarchar(250) NULL,
[ReturnValue] nvarchar(250) NULL,
[TotalReturn] ntext NULL
);
GO

-- create_table dbo.tblpulishinvoicelog
CREATE TABLE [dbo].[tblPulishInvoiceLog] (
[ID] int IDENTITY(1,1) NOT NULL,
[FolioVATID] int NULL,
[LogDate] datetime NULL,
[LogIndex] int NULL,
[Status] bit NULL,
[InputKey] nvarchar(250) NULL,
[ReturnValue] nvarchar(250) NULL,
[TotalReturn] nvarchar(550) NULL,
[AdjustType] int NULL
);
GO

-- create_table dbo.tbluploadhddtlog
CREATE TABLE [dbo].[tblUploadHDDTLog] (
[ID] int IDENTITY(1,1) NOT NULL,
[LogName] nvarchar(150) NULL,
[LogDate] datetime NULL,
[LogBy] nvarchar(120) NULL,
[LogReturn] ntext NULL
);
GO

-- create_table dbo.tbluploadinvoicelog
CREATE TABLE [dbo].[tblUploadInvoiceLog] (
[ID] int IDENTITY(1,1) NOT NULL,
[FolioVATID] int NULL,
[RefID] nvarchar(50) NULL,
[Pattern] nvarchar(50) NULL,
[SerialNo] nvarchar(50) NULL,
[InvoiceNo] nvarchar(250) NULL,
[InvoiceDate] datetime NULL,
[Status] bit NULL,
[ReturnValue] nvarchar(50) NULL,
[verificationCode] nvarchar(250) NULL,
[keySearch] nvarchar(250) NULL,
[TotalReturn] nvarchar(max) NULL
);
GO

-- create_table dbo.transactionsownerdetail
CREATE TABLE [dbo].[TransactionsOwnerDetail] (
[ID] int NOT NULL,
[TransactionsOwnerID] int NULL,
[TransactionCode] varchar(50) NULL,
[ArticleCode] varchar(50) NULL,
[Quantity] decimal(18,2) NULL,
[Amount] decimal(18,2) NULL,
[ShiftID] int NULL,
[CashierNo] nvarchar(50) NULL,
[CurrencyID] nvarchar(50) NULL,
[CreateBy] varchar(50) NULL,
[CreateDate] datetime NULL,
[UpdateBy] varchar(50) NULL,
[UpdateDate] datetime NULL,
CONSTRAINT [PK_TransactionsOwnerDetail] PRIMARY KEY CLUSTERED ([ID] ASC)
);
GO

-- create_table dbo.transationsowner
CREATE TABLE [dbo].[TransationsOwner] (
[ID] int NOT NULL,
[OwnerFolioNo] int NULL,
[RoomOwner] int NULL,
[TransactionDate] datetime NULL,
[Description] nvarchar(250) NULL,
[Amount] nchar(10) NULL,
[CreateBy] varchar(50) NULL,
[CreateDate] datetime NULL,
[UpdateBy] varchar(50) NULL,
[UpdateDate] datetime NULL,
CONSTRAINT [PK_TransationsOwner] PRIMARY KEY CLUSTERED ([ID] ASC)
);
GO

-- add_column dbo.activitytype.createdate
ALTER TABLE [dbo].[ActivityType] ADD [CreateDate] datetime NULL;
GO

-- add_column dbo.activitytype.updatedate
ALTER TABLE [dbo].[ActivityType] ADD [UpdateDate] datetime NULL;
GO

-- add_column dbo.agenttype.createdate
ALTER TABLE [dbo].[AgentType] ADD [CreateDate] datetime NULL;
GO

-- add_column dbo.agenttype.updatedate
ALTER TABLE [dbo].[AgentType] ADD [UpdateDate] datetime NULL;
GO

-- add_column dbo.alertssetup.createdate
ALTER TABLE [dbo].[AlertsSetup] ADD [CreateDate] datetime NULL;
GO

-- add_column dbo.alertssetup.updatedate
ALTER TABLE [dbo].[AlertsSetup] ADD [UpdateDate] datetime NULL;
GO

-- add_column dbo.allotmentstage.createdate
ALTER TABLE [dbo].[AllotmentStage] ADD [CreateDate] datetime NULL;
GO

-- add_column dbo.allotmentstage.updatedate
ALTER TABLE [dbo].[AllotmentStage] ADD [UpdateDate] datetime NULL;
GO

-- add_column dbo.allotmenttype.createdate
ALTER TABLE [dbo].[AllotmentType] ADD [CreateDate] datetime NULL;
GO

-- add_column dbo.allotmenttype.updatedate
ALTER TABLE [dbo].[AllotmentType] ADD [UpdateDate] datetime NULL;
GO

-- add_column dbo.approvedby.createdate
ALTER TABLE [dbo].[Approvedby] ADD [CreateDate] datetime NULL;
GO

-- add_column dbo.approvedby.updatedate
ALTER TABLE [dbo].[Approvedby] ADD [UpdateDate] datetime NULL;
GO

-- add_column dbo.araccountreceivabletrans.foliodetailid
ALTER TABLE [dbo].[ARAccountReceivableTrans] ADD [FolioDetailID] int NULL DEFAULT ((0));
GO

-- add_column dbo.arpayment.istransfer
ALTER TABLE [dbo].[ARPayment] ADD [IsTransfer] bit NULL;
GO

-- add_column dbo.article.istransfer
ALTER TABLE [dbo].[Article] ADD [IsTransfer] bit NULL;
GO

-- add_column dbo.blocktrace.createdate
ALTER TABLE [dbo].[BlockTrace] ADD [CreateDate] datetime NULL;
GO

-- add_column dbo.blocktrace.updatedate
ALTER TABLE [dbo].[BlockTrace] ADD [UpdateDate] datetime NULL;
GO

-- add_column dbo.blocktracegroup.createdate
ALTER TABLE [dbo].[BlockTraceGroup] ADD [CreateDate] datetime NULL;
GO

-- add_column dbo.blocktracegroup.updatedate
ALTER TABLE [dbo].[BlockTraceGroup] ADD [UpdateDate] datetime NULL;
GO

-- add_column dbo.comment.createdate
ALTER TABLE [dbo].[Comment] ADD [CreateDate] datetime NULL;
GO

-- add_column dbo.comment.updatedate
ALTER TABLE [dbo].[Comment] ADD [UpdateDate] datetime NULL;
GO

-- add_column dbo.commenttype.createdate
ALTER TABLE [dbo].[CommentType] ADD [CreateDate] datetime NULL;
GO

-- add_column dbo.commenttype.updatedate
ALTER TABLE [dbo].[CommentType] ADD [UpdateDate] datetime NULL;
GO

-- add_column dbo.companytype.createdate
ALTER TABLE [dbo].[CompanyType] ADD [CreateDate] datetime NULL;
GO

-- add_column dbo.companytype.updatedate
ALTER TABLE [dbo].[CompanyType] ADD [UpdateDate] datetime NULL;
GO

-- add_column dbo.computer.createdate
ALTER TABLE [dbo].[Computer] ADD [CreateDate] datetime NULL;
GO

-- add_column dbo.computer.updatedate
ALTER TABLE [dbo].[Computer] ADD [UpdateDate] datetime NULL;
GO

-- add_column dbo.computertype.createdate
ALTER TABLE [dbo].[ComputerType] ADD [CreateDate] datetime NULL;
GO

-- add_column dbo.computertype.updatedate
ALTER TABLE [dbo].[ComputerType] ADD [UpdateDate] datetime NULL;
GO

-- add_column dbo.contactemailhistory.contactemailtemplateid
ALTER TABLE [dbo].[ContactEmailHistory] ADD [ContactEmailTemplateID] int NULL;
GO

-- add_column dbo.department.createdate
ALTER TABLE [dbo].[Department] ADD [CreateDate] datetime NULL;
GO

-- add_column dbo.department.updatedate
ALTER TABLE [dbo].[Department] ADD [UpdateDate] datetime NULL;
GO

-- add_column dbo.department.istransfer
ALTER TABLE [dbo].[Department] ADD [IsTransfer] bit NULL;
GO

-- add_column dbo.employee.dateofbirth
ALTER TABLE [dbo].[Employee] ADD [DateOfBirth] date NULL;
GO

-- add_column dbo.exporttype.createdate
ALTER TABLE [dbo].[ExportType] ADD [CreateDate] datetime NULL;
GO

-- add_column dbo.exporttype.updatedate
ALTER TABLE [dbo].[ExportType] ADD [UpdateDate] datetime NULL;
GO

-- add_column dbo.formandfunction.mappinglinkweb
ALTER TABLE [dbo].[FormAndFunction] ADD [MappingLinkWeb] nvarchar(max) NULL;
GO

-- add_column dbo.generate.createdate
ALTER TABLE [dbo].[Generate] ADD [CreateDate] datetime NULL;
GO

-- add_column dbo.generate.updatedate
ALTER TABLE [dbo].[Generate] ADD [UpdateDate] datetime NULL;
GO

-- add_column dbo.interfacetoacc.tk_no
ALTER TABLE [dbo].[InterfaceToAcc] ADD [TK_No] nvarchar(15) NULL;
GO

-- add_column dbo.interfacetoacc.tk_co
ALTER TABLE [dbo].[InterfaceToAcc] ADD [TK_Co] nvarchar(15) NULL;
GO

-- add_column dbo.interfacetoacc.tk_co_deposit
ALTER TABLE [dbo].[InterfaceToAcc] ADD [TK_Co_Deposit] nvarchar(15) NULL;
GO

-- add_column dbo.interfacetoacc.tk_no_dt
ALTER TABLE [dbo].[InterfaceToAcc] ADD [TK_No_DT] nvarchar(15) NULL;
GO

-- add_column dbo.inv_unitqtyclass.createdate
ALTER TABLE [dbo].[Inv_UnitQtyClass] ADD [CreateDate] datetime NULL;
GO

-- add_column dbo.inv_unitqtyclass.updatedate
ALTER TABLE [dbo].[Inv_UnitQtyClass] ADD [UpdateDate] datetime NULL;
GO

-- add_column dbo.inv_unitqtyclasslnk.createdate
ALTER TABLE [dbo].[Inv_UnitQtyClassLnk] ADD [CreateDate] datetime NULL;
GO

-- add_column dbo.inv_unitqtyclasslnk.updatedate
ALTER TABLE [dbo].[Inv_UnitQtyClassLnk] ADD [UpdateDate] datetime NULL;
GO

-- add_column dbo.itemgroup.createdate
ALTER TABLE [dbo].[ItemGroup] ADD [CreateDate] datetime NULL;
GO

-- add_column dbo.itemgroup.updatedate
ALTER TABLE [dbo].[ItemGroup] ADD [UpdateDate] datetime NULL;
GO

-- add_column dbo.jobtitle.userinsertid
ALTER TABLE [dbo].[JobTitle] ADD [UserInsertID] int NULL;
GO

-- add_column dbo.jobtitle.userupdateid
ALTER TABLE [dbo].[JobTitle] ADD [UserUpdateID] int NULL;
GO

-- add_column dbo.kitchenprinter.createdate
ALTER TABLE [dbo].[KitchenPrinter] ADD [CreateDate] datetime NULL;
GO

-- add_column dbo.kitchenprinter.updatedate
ALTER TABLE [dbo].[KitchenPrinter] ADD [UpdateDate] datetime NULL;
GO

-- add_column dbo.kitchens.createdate
ALTER TABLE [dbo].[Kitchens] ADD [CreateDate] datetime NULL;
GO

-- add_column dbo.kitchens.updatedate
ALTER TABLE [dbo].[Kitchens] ADD [UpdateDate] datetime NULL;
GO

-- add_column dbo.language.code_2
ALTER TABLE [dbo].[Language] ADD [Code_2] nvarchar(2) NULL;
GO

-- add_column dbo.license.alarmbefore
ALTER TABLE [dbo].[License] ADD [AlarmBefore] nvarchar(50) NULL;
GO

-- add_column dbo.license.startdate
ALTER TABLE [dbo].[License] ADD [StartDate] nvarchar(50) NULL;
GO

-- add_column dbo.license.enddate
ALTER TABLE [dbo].[License] ADD [EndDate] nvarchar(50) NULL;
GO

-- add_column dbo.license.licensecode
ALTER TABLE [dbo].[License] ADD [LicenseCode] nvarchar(50) NULL;
GO

-- add_column dbo.license.siteid
ALTER TABLE [dbo].[License] ADD [SiteID] int NULL;
GO

-- add_column dbo.mealdailyusing.amountmeal
ALTER TABLE [dbo].[MealDailyUsing] ADD [AmountMeal] decimal(18,0) NULL;
GO

-- add_column dbo.membercategory.createdate
ALTER TABLE [dbo].[MemberCategory] ADD [CreateDate] datetime NULL;
GO

-- add_column dbo.membercategory.updatedate
ALTER TABLE [dbo].[MemberCategory] ADD [UpdateDate] datetime NULL;
GO

-- add_column dbo.membertype.createdate
ALTER TABLE [dbo].[MemberType] ADD [CreateDate] datetime NULL;
GO

-- add_column dbo.membertype.updatedate
ALTER TABLE [dbo].[MemberType] ADD [UpdateDate] datetime NULL;
GO

-- add_column dbo.note.createdate
ALTER TABLE [dbo].[Note] ADD [CreateDate] datetime NULL;
GO

-- add_column dbo.note.updatedate
ALTER TABLE [dbo].[Note] ADD [UpdateDate] datetime NULL;
GO

-- add_column dbo.origin.createdate
ALTER TABLE [dbo].[Origin] ADD [CreateDate] datetime NULL;
GO

-- add_column dbo.origin.updatedate
ALTER TABLE [dbo].[Origin] ADD [UpdateDate] datetime NULL;
GO

-- add_column dbo.owner.createdate
ALTER TABLE [dbo].[Owner] ADD [CreateDate] datetime NULL;
GO

-- add_column dbo.owner.updatedate
ALTER TABLE [dbo].[Owner] ADD [UpdateDate] datetime NULL;
GO

-- add_column dbo.packageforecastgroup.createdate
ALTER TABLE [dbo].[PackageForecastGroup] ADD [CreateDate] datetime NULL;
GO

-- add_column dbo.packageforecastgroup.updatedate
ALTER TABLE [dbo].[PackageForecastGroup] ADD [UpdateDate] datetime NULL;
GO

-- add_column dbo.personinchargegroup.createdate
ALTER TABLE [dbo].[PersonInChargeGroup] ADD [CreateDate] datetime NULL;
GO

-- add_column dbo.personinchargegroup.updatedate
ALTER TABLE [dbo].[PersonInChargeGroup] ADD [UpdateDate] datetime NULL;
GO

-- add_column dbo.personinchargezone.createdate
ALTER TABLE [dbo].[PersonInChargeZone] ADD [CreateDate] datetime NULL;
GO

-- add_column dbo.personinchargezone.updatedate
ALTER TABLE [dbo].[PersonInChargeZone] ADD [UpdateDate] datetime NULL;
GO

-- add_column dbo.pickupdropplace.createdate
ALTER TABLE [dbo].[PickupDropPlace] ADD [CreateDate] datetime NULL;
GO

-- add_column dbo.pickupdropplace.updatedate
ALTER TABLE [dbo].[PickupDropPlace] ADD [UpdateDate] datetime NULL;
GO

-- add_column dbo.preference.createdate
ALTER TABLE [dbo].[Preference] ADD [CreateDate] datetime NULL;
GO

-- add_column dbo.preference.updatedate
ALTER TABLE [dbo].[Preference] ADD [UpdateDate] datetime NULL;
GO

-- add_column dbo.preferencegroup.createdate
ALTER TABLE [dbo].[PreferenceGroup] ADD [CreateDate] datetime NULL;
GO

-- add_column dbo.preferencegroup.updatedate
ALTER TABLE [dbo].[PreferenceGroup] ADD [UpdateDate] datetime NULL;
GO

-- add_column dbo.priority.createdate
ALTER TABLE [dbo].[Priority] ADD [CreateDate] datetime NULL;
GO

-- add_column dbo.priority.updatedate
ALTER TABLE [dbo].[Priority] ADD [UpdateDate] datetime NULL;
GO

-- add_column dbo.promotion.createdate
ALTER TABLE [dbo].[Promotion] ADD [CreateDate] datetime NULL;
GO

-- add_column dbo.promotion.updatedate
ALTER TABLE [dbo].[Promotion] ADD [UpdateDate] datetime NULL;
GO

-- add_column dbo.ratecategory.createdate
ALTER TABLE [dbo].[RateCategory] ADD [CreateDate] datetime NULL;
GO

-- add_column dbo.ratecategory.updatedate
ALTER TABLE [dbo].[RateCategory] ADD [UpdateDate] datetime NULL;
GO

-- add_column dbo.rateclass.createdate
ALTER TABLE [dbo].[RateClass] ADD [CreateDate] datetime NULL;
GO

-- add_column dbo.rateclass.updatedate
ALTER TABLE [dbo].[RateClass] ADD [UpdateDate] datetime NULL;
GO

-- add_column dbo.requestoption.createdate
ALTER TABLE [dbo].[RequestOption] ADD [CreateDate] datetime NULL;
GO

-- add_column dbo.requestoption.updatedate
ALTER TABLE [dbo].[RequestOption] ADD [UpdateDate] datetime NULL;
GO

-- add_column dbo.restaurant.inactive
ALTER TABLE [dbo].[Restaurant] ADD [Inactive] bit NULL DEFAULT ((0));
GO

-- add_column dbo.restaurant.createdby
ALTER TABLE [dbo].[Restaurant] ADD [CreatedBy] nvarchar(50) NULL DEFAULT ('');
GO

-- add_column dbo.restaurant.createddate
ALTER TABLE [dbo].[Restaurant] ADD [CreatedDate] datetime NULL DEFAULT ('1900/1/1');
GO

-- add_column dbo.restaurant.updatedby
ALTER TABLE [dbo].[Restaurant] ADD [UpdatedBy] nvarchar(50) NULL DEFAULT ('');
GO

-- add_column dbo.restaurant.updateddate
ALTER TABLE [dbo].[Restaurant] ADD [UpdatedDate] datetime NULL DEFAULT ('1900/1/1');
GO

-- add_column dbo.restaurantclass.inactive
ALTER TABLE [dbo].[RestaurantClass] ADD [Inactive] bit NULL DEFAULT ((0));
GO

-- add_column dbo.restaurantclass.createdby
ALTER TABLE [dbo].[RestaurantClass] ADD [CreatedBy] nvarchar(50) NULL DEFAULT ('');
GO

-- add_column dbo.restaurantclass.createddate
ALTER TABLE [dbo].[RestaurantClass] ADD [CreatedDate] datetime NULL DEFAULT ('1900/1/1');
GO

-- add_column dbo.restaurantclass.updatedby
ALTER TABLE [dbo].[RestaurantClass] ADD [UpdatedBy] nvarchar(50) NULL DEFAULT ('');
GO

-- add_column dbo.restaurantclass.updateddate
ALTER TABLE [dbo].[RestaurantClass] ADD [UpdatedDate] datetime NULL DEFAULT ('1900/1/1');
GO

-- add_column dbo.restauranttransaction.vattypeid
ALTER TABLE [dbo].[RestaurantTransaction] ADD [VatTypeID] int NULL;
GO

-- add_column dbo.rhythmposting.createdate
ALTER TABLE [dbo].[RhythmPosting] ADD [CreateDate] datetime NULL;
GO

-- add_column dbo.rhythmposting.updatedate
ALTER TABLE [dbo].[RhythmPosting] ADD [UpdateDate] datetime NULL;
GO

-- add_column dbo.rmgtmpreservationstatistic.daysofmonth
ALTER TABLE [dbo].[rmgtmpReservationStatistic] ADD [DaysOfMonth] decimal(18,3) NULL;
GO

-- add_column dbo.rmgtmpstatisticroomtype.children
ALTER TABLE [dbo].[rmgtmpStatisticRoomType] ADD [Children] int NULL;
GO

-- add_column dbo.roomclass.createdate
ALTER TABLE [dbo].[RoomClass] ADD [CreateDate] datetime NULL;
GO

-- add_column dbo.roomclass.updatedate
ALTER TABLE [dbo].[RoomClass] ADD [UpdateDate] datetime NULL;
GO

-- add_column dbo.roomdirection.createdate
ALTER TABLE [dbo].[RoomDirection] ADD [CreateDate] datetime NULL;
GO

-- add_column dbo.roomdirection.updatedate
ALTER TABLE [dbo].[RoomDirection] ADD [UpdateDate] datetime NULL;
GO

-- add_column dbo.roomhkpstatus.createdate
ALTER TABLE [dbo].[RoomHKPStatus] ADD [CreateDate] datetime NULL;
GO

-- add_column dbo.roomhkpstatus.updatedate
ALTER TABLE [dbo].[RoomHKPStatus] ADD [UpdateDate] datetime NULL;
GO

-- add_column dbo.rptreportclass.createdate
ALTER TABLE [dbo].[rptReportClass] ADD [CreateDate] datetime NULL;
GO

-- add_column dbo.rptreportclass.updatedate
ALTER TABLE [dbo].[rptReportClass] ADD [UpdateDate] datetime NULL;
GO

-- add_column dbo.season.createdate
ALTER TABLE [dbo].[Season] ADD [CreateDate] datetime NULL;
GO

-- add_column dbo.season.updatedate
ALTER TABLE [dbo].[Season] ADD [UpdateDate] datetime NULL;
GO

-- add_column dbo.tablestyle.createdate
ALTER TABLE [dbo].[TableStyle] ADD [CreateDate] datetime NULL;
GO

-- add_column dbo.tablestyle.updatedate
ALTER TABLE [dbo].[TableStyle] ADD [UpdateDate] datetime NULL;
GO

-- add_column dbo.telephonebookcategory.createdate
ALTER TABLE [dbo].[TelephoneBookCategory] ADD [CreateDate] datetime NULL;
GO

-- add_column dbo.telephonebookcategory.updatedate
ALTER TABLE [dbo].[TelephoneBookCategory] ADD [UpdateDate] datetime NULL;
GO

-- add_column dbo.territory.createdate
ALTER TABLE [dbo].[Territory] ADD [CreateDate] datetime NULL;
GO

-- add_column dbo.territory.updatedate
ALTER TABLE [dbo].[Territory] ADD [UpdateDate] datetime NULL;
GO

-- add_column dbo.transporttype.createdate
ALTER TABLE [dbo].[TransportType] ADD [CreateDate] datetime NULL;
GO

-- add_column dbo.transporttype.updatedate
ALTER TABLE [dbo].[TransportType] ADD [UpdateDate] datetime NULL;
GO

-- add_column dbo.unit.createdate
ALTER TABLE [dbo].[Unit] ADD [CreateDate] datetime NULL;
GO

-- add_column dbo.unit.updatedate
ALTER TABLE [dbo].[Unit] ADD [UpdateDate] datetime NULL;
GO

-- add_column dbo.usergroup.createdate
ALTER TABLE [dbo].[UserGroup] ADD [CreateDate] datetime NULL;
GO

-- add_column dbo.usergroup.updatedate
ALTER TABLE [dbo].[UserGroup] ADD [UpdateDate] datetime NULL;
GO

-- add_column dbo.vattype.createdate
ALTER TABLE [dbo].[VatType] ADD [CreateDate] datetime NULL;
GO

-- add_column dbo.vattype.updatedate
ALTER TABLE [dbo].[VatType] ADD [UpdateDate] datetime NULL;
GO

-- add_column dbo.formandfunctiondatagroup.inactive
ALTER TABLE dbo.FormAndFunctionDataGroup ADD Inactive bit NULL DEFAULT (0) WITH VALUES;
GO

-- widen_column dbo.araccountreceivable.accountno
ALTER TABLE [dbo].[ARAccountReceivable] ALTER COLUMN [AccountNo] nvarchar(150) NULL;
GO

-- widen_column dbo.araccountreceivable.telephone
ALTER TABLE [dbo].[ARAccountReceivable] ALTER COLUMN [TelePhone] nvarchar(150) NULL;
GO

-- widen_column dbo.araccountreceivable.fax
ALTER TABLE [dbo].[ARAccountReceivable] ALTER COLUMN [Fax] nvarchar(150) NULL;
GO

-- widen_column dbo.araccountreceivable.email
ALTER TABLE [dbo].[ARAccountReceivable] ALTER COLUMN [Email] nvarchar(150) NULL;
GO

-- widen_column dbo.araccountreceivable.address1
ALTER TABLE [dbo].[ARAccountReceivable] ALTER COLUMN [Address1] nvarchar(500) NULL;
GO

-- widen_column dbo.araccountreceivable.address2
ALTER TABLE [dbo].[ARAccountReceivable] ALTER COLUMN [Address2] nvarchar(500) NULL;
GO

-- widen_column dbo.araccountreceivable.address3
ALTER TABLE [dbo].[ARAccountReceivable] ALTER COLUMN [Address3] nvarchar(500) NULL;
GO

-- widen_column dbo.araccountreceivable.postalcode
ALTER TABLE [dbo].[ARAccountReceivable] ALTER COLUMN [PostalCode] nvarchar(150) NULL;
GO

-- widen_column dbo.araccountreceivable.state
ALTER TABLE [dbo].[ARAccountReceivable] ALTER COLUMN [State] nvarchar(150) NULL;
GO

-- widen_column dbo.araccountreceivable.createdby
ALTER TABLE [dbo].[ARAccountReceivable] ALTER COLUMN [CreatedBy] nvarchar(150) NULL;
GO

-- widen_column dbo.araccountreceivable.updatedby
ALTER TABLE [dbo].[ARAccountReceivable] ALTER COLUMN [UpdatedBy] nvarchar(150) NULL;
GO

-- widen_column dbo.depositpayment.supplement
ALTER TABLE [dbo].[DepositPayment] ALTER COLUMN [Supplement] nvarchar(500) NULL;
GO

-- widen_column dbo.formandfunction.code
ALTER TABLE [dbo].[FormAndFunction] ALTER COLUMN [Code] nvarchar(150) NOT NULL;
GO

-- widen_column dbo.formandfunction.name
ALTER TABLE [dbo].[FormAndFunction] ALTER COLUMN [Name] nvarchar(300) NOT NULL;
GO

-- widen_column dbo.formandfunction.description
ALTER TABLE [dbo].[FormAndFunction] ALTER COLUMN [Description] nvarchar(300) NULL;
GO

-- widen_column dbo.formandfunctiongroup.code
ALTER TABLE [dbo].[FormAndFunctionGroup] ALTER COLUMN [Code] nvarchar(150) NOT NULL;
GO

-- widen_column dbo.item.transactioncode
ALTER TABLE [dbo].[Item] ALTER COLUMN [TransactionCode] nvarchar(200) NULL;
GO

-- widen_column dbo.printvat.roomno
ALTER TABLE [dbo].[PrintVAT] ALTER COLUMN [RoomNo] nvarchar(150) NULL;
GO

-- widen_column dbo.property.servername
ALTER TABLE [dbo].[Property] ALTER COLUMN [ServerName] varchar(100) NULL;
GO

-- widen_column dbo.reservation.companyname
ALTER TABLE [dbo].[Reservation] ALTER COLUMN [CompanyName] nvarchar(255) NULL;
GO

-- widen_column dbo.reservation.sourcename
ALTER TABLE [dbo].[Reservation] ALTER COLUMN [SourceName] nvarchar(255) NULL;
GO

-- widen_column dbo.reservation.groupname
ALTER TABLE [dbo].[Reservation] ALTER COLUMN [GroupName] nvarchar(255) NULL;
GO

-- widen_column dbo.reservation.contactname
ALTER TABLE [dbo].[Reservation] ALTER COLUMN [ContactName] nvarchar(255) NULL;
GO

-- widen_column dbo.reservation.lastname
ALTER TABLE [dbo].[Reservation] ALTER COLUMN [LastName] nvarchar(150) NULL;
GO

-- widen_column dbo.reservation.depositpayment
ALTER TABLE [dbo].[Reservation] ALTER COLUMN [DepositPayment] nvarchar(1000) NULL;
GO

-- widen_integer dbo.formandfunctiondatagroup.id
IF EXISTS(SELECT 1 FROM sys.foreign_key_columns WHERE referenced_object_id=OBJECT_ID(N'dbo.FormAndFunctionDataGroup') AND referenced_column_id=COLUMNPROPERTY(OBJECT_ID(N'dbo.FormAndFunctionDataGroup'),N'ID','ColumnId'))
    RAISERROR('Foreign key depends on catalog ID; manual dependency review required.',16,1);
ELSE
BEGIN
    ALTER TABLE dbo.FormAndFunctionDataGroup DROP CONSTRAINT PK_FormAndFunctionDataGroup;
    ALTER TABLE dbo.FormAndFunctionDataGroup ALTER COLUMN ID int NOT NULL;
    ALTER TABLE dbo.FormAndFunctionDataGroup ADD CONSTRAINT PK_FormAndFunctionDataGroup PRIMARY KEY CLUSTERED (ID);
END;
GO

-- widen_integer dbo.formandfunctiondatagroup.parentid
ALTER TABLE dbo.[FormAndFunctionDataGroup] ALTER COLUMN [ParentID] int NULL;
GO

-- widen_integer dbo.formandfunctiondata.formandfunctiondatagroupid
ALTER TABLE dbo.[FormAndFunctionData] ALTER COLUMN [FormAndFunctionDataGroupID] int NULL;
GO