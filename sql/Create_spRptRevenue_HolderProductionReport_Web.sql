-- Make the report date predicates sargable while preserving inclusive calendar-day filtering.
GO


-- =============================================
-- Author	  :	datdp
-- Create date: 26/10/10
-- Description:	Product Activity
-- =============================================
-- Author	  :	<Author,,Name>
-- Update date: <Create Date,,>
-- Content	  :	<Content>
-- Reason	  : <Reason>
-- =============================================
--  exec [spRptProductActivity] '7/1/11','8/31/11','0','1','USD'
--==============================================
CREATE PROCEDURE [dbo].[spRptRevenue_HolderProductionReport_Web]
	@FromDate datetime,
	@ToDate datetime,
	@ProfileID int,
	@Type INT,
	@CurrencyID VARCHAR(3)	

AS
BEGIN 

    DECLARE @ReportFromDate date = CONVERT(date, @FromDate);
    DECLARE @ReportToExclusive date = DATEADD(day, 1, CONVERT(date, @ToDate));

    IF @Type IN (101, 102)
    BEGIN
        SELECT DISTINCT CONVERT(date, fd.TransactionDate) AS RateDate, fd.CurrencyID
        INTO #FxKeys
        FROM FolioDetail fd WITH (NOLOCK)
        WHERE fd.TransactionDate >= @ReportFromDate
          AND fd.TransactionDate < @ReportToExclusive
          AND fd.Status = 0
          AND fd.TransactionGroupID IN (1, 2, 6, 7, 8, 9);

        SELECT r.RateDate, r.FromCurrencyID, r.ToCurrencyID, r.ExchangeRate
        INTO #FxLatest
        FROM (
            SELECT CONVERT(date, er.[DateTime]) AS RateDate, er.FromCurrencyID, er.ToCurrencyID, er.ExchangeRate,
                   ROW_NUMBER() OVER (PARTITION BY CONVERT(date, er.[DateTime]), er.FromCurrencyID, er.ToCurrencyID ORDER BY er.ID DESC) AS rn
            FROM ExchangeRate er
            WHERE er.[DateTime] >= @ReportFromDate
              AND er.[DateTime] < @ReportToExclusive
        ) r
        WHERE r.rn = 1;
        CREATE UNIQUE CLUSTERED INDEX IX_FxLatest_RateDateCurrencies ON #FxLatest (RateDate, FromCurrencyID, ToCurrencyID);

        SELECT k.RateDate, k.CurrencyID, direct.ExchangeRate AS DirectRate, inverse.ExchangeRate AS InverseRate
        INTO #FxRates
        FROM #FxKeys k
        LEFT JOIN #FxLatest direct
          ON direct.RateDate = k.RateDate AND direct.FromCurrencyID = k.CurrencyID AND direct.ToCurrencyID = @CurrencyID
        LEFT JOIN #FxLatest inverse
          ON inverse.RateDate = k.RateDate AND inverse.FromCurrencyID = @CurrencyID AND inverse.ToCurrencyID = k.CurrencyID;
        CREATE UNIQUE CLUSTERED INDEX IX_FxRates_RateDateCurrency ON #FxRates (RateDate, CurrencyID);
    END;
--==============================================================================
--C1.Product Activity by Confirmation
--==============================================================================

-- Agent
IF(@Type = 1)
	begin
		SELECT	a.ProfileID, 
				a.GuestNo,
				a.GuestName,
				a.City,
				--b.CurrencyID,
				@CurrencyID AS CurrencyID,
				SUM(Convert(decimal(18,2),(IsNull(b.RoomSales,0) + IsNull(b.FBTurnover,0) + IsNull(b.EventTurnover,0) + IsNull(b.MicelliousTurnover,0) + IsNull(b.TaxService,0)))) AS [TotalTurnover],
				SUM(b.RoomPackage) RoomPackage,
				SUM(b.RoomSales) RoomSales,
				SUM(b.FBTurnover) FBTurnover,
				SUM(b.EventTurnover) EventTurnover,
				SUM(b.MicelliousTurnover) MicelliousTurnover,
				SUM(b.TaxService) TaxService,
				SUM(c.A) AS TotalAdult,
				SUM(c.C) AS TotalChild,
				SUM(c.C1)AS TotalChild1,
				SUM(c.C2) AS TotalChild2,
				SUM(c.BedNight1) AS BedNightAC,
				SUM(c.BedNight2) AS BedNightAll,
				SUM(c.RoomNight) AS RoomNight,
				CASE WHEN SUM(c.RoomNight) = 0 THEN 0 ELSE Convert(Decimal(18,2),SUM(b.RoomSales)/SUM(c.RoomNight)) END AS AmountAvg,
				a.RsvPersonInCharge
		FROM

		-- List Profile
			(SELECT DISTINCT 
				  a.ConfirmationNo,
				  b.ID AS ProfileID,
				  b.Code AS GuestNo,				  
				  b.Account AS GuestName,
				  b.City,
				  c.Name AS RsvPersonInCharge,
				  a.PersonInChargeID
			FROM  Reservation a WITH (NOLOCK)
				JOIN Profile b WITH (NOLOCK) ON a.ProfileAgentID = b.ID 
				LEFT JOIN PersonInCharge c with (nolock) ON a.PersonInChargeID = c.ID
			WHERE  Status NOT IN (3,4,7) 
				  AND a.RoomType <> 'XXX') AS a

			LEFT JOIN

		-- Amount FolioDetail
		   (SELECT a.ConfirmationNo, c.PersonInChargeID,
				  SUM(CASE WHEN (b.Status = 0 AND b.GroupType = 2 AND b.TransactionGroupID = 9 AND b.TransactionCode IN (8002,8302)) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount) ELSE 0 END) AS RoomPackage,
				  SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 6) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS RoomSales,
				  SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 1) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS FBTurnover,
				  SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 8) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS EventTurnover,
				  SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 2) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS MicelliousTurnover,
				  SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 7) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS TaxService
			FROM  Folio a WITH (NOLOCK)  
				  JOIN FolioDetail b WITH (NOLOCK) ON a.ID = b.FolioID  
				  JOIN Reservation c with (nolock) ON a.ReservationID = c.ID  
			WHERE  b.TransactionDate >= CONVERT(date, @FromDate)
				  AND b.TransactionDate < DATEADD(day, 1, CONVERT(date, @ToDate))     
			GROUP BY a.ConfirmationNo,PersonInChargeID) b

		ON a.ConfirmationNo = b.ConfirmationNo AND a.PersonInChargeID = b.PersonInChargeID LEFT JOIN

		-- Person, Bednight
			(SELECT	DISTINCT 
					a.ConfirmationNo, a.PersonInChargeID,
					COUNT(b.ID) AS RoomNight,
					SUM(b.NoOfAdult) AS A,
					SUM(b.NoOfChild) AS C,
					SUM(b.NoOfChild1) AS C1,
					SUM(b.NoOfChild2) AS C2,
					SUM(b.NoOfAdult+b.NoOfChild) AS BedNight1,
					SUM(b.NoOfAdult+b.NoOfChild+b.NoOfChild1+b.NoOfChild2) AS BedNight2
			FROM	Reservation a WITH (NOLOCK), ReservationRate b WITH (NOLOCK)
			WHERE	a.ID = b.ReservationID
					AND a.MainGuest = 1
					AND a.Status NOT IN (3,4,7) AND a.RoomType <> 'XXX'
					AND a.ReservationNo > 0				
					AND a.ProfileAgentID > 0	
					AND b.RateDate >= CONVERT(date, @FromDate)
					AND b.RateDate < DATEADD(day, 1, CONVERT(date, @ToDate))	
			GROUP BY a.ConfirmationNo,a.PersonInChargeID) c

		ON a.ConfirmationNo = c.ConfirmationNo AND a.PersonInChargeID = c.PersonInChargeID

		WHERE (IsNull(RoomPackage,0) 
				+ IsNull(RoomSales,0) 
				+ IsNull(FBTurnover,0) 
				+ IsNull(EventTurnover,0)
				+ IsNull(MicelliousTurnover,0)
				+ IsNull(TaxService,0)) <> 0 
		GROUP BY a.ProfileID,
				 a.GuestNo,
				 a.GuestName,
				 a.City,
				 a.RsvPersonInCharge			 
		ORDER BY a.GuestName
	end


--Company
IF(@Type = 2)
	begin
		SELECT	a.ProfileID, 
				a.GuestNo,
				a.GuestName,
				a.City,
				@CurrencyID AS CurrencyID,
				SUM(Convert(decimal(18,2),(IsNull(b.RoomSales,0) + IsNull(b.FBTurnover,0) + IsNull(b.EventTurnover,0) + IsNull(b.MicelliousTurnover,0) + IsNull(b.TaxService,0)))) AS [TotalTurnover],
				SUM(b.RoomPackage) RoomPackage,
				SUM(b.RoomSales) RoomSales,
				SUM(b.FBTurnover) FBTurnover,
				SUM(b.EventTurnover) EventTurnover,
				SUM(b.MicelliousTurnover) MicelliousTurnover,
				SUM(b.TaxService) TaxService,
				SUM(c.A) AS TotalAdult,
				SUM(c.C) AS TotalChild,
				SUM(c.C1)AS TotalChild1,
				SUM(c.C2) AS TotalChild2,
				SUM(c.BedNight1) AS BedNightAC,
				SUM(c.BedNight2) AS BedNightAll,
				SUM(c.RoomNight) AS RoomNight,
				CASE WHEN SUM(c.RoomNight) = 0 THEN 0 ELSE Convert(Decimal(18,2),SUM(b.RoomSales)/SUM(c.RoomNight)) END AS AmountAvg,
				a.RsvPersonInCharge
		FROM

		-- List Profile
			(SELECT DISTINCT
				  a.ConfirmationNo, 
				  b.ID AS ProfileID,
				  b.Code AS GuestNo,
				  b.Account AS GuestName,
				  b.City,
				  c.Name AS RsvPersonInCharge,
				  a.PersonInChargeID
			FROM  Reservation a WITH (NOLOCK) 
				  JOIN Profile b WITH (NOLOCK) ON a.ProfileCompanyID = b.ID  
				  LEFT JOIN PersonInCharge c with (nolock) ON a.PersonInChargeID = c.ID
			WHERE --a.ProfileCompanyID = b.ID  AND 
			      Status NOT IN (3,4,7) AND a.RoomType <> 'XXX' ) AS a

			LEFT JOIN

		-- Amount FolioDetail
			(SELECT a.ConfirmationNo,	c.PersonInChargeID,				   
				  SUM(CASE WHEN (b.Status = 0 AND b.GroupType = 2 AND b.TransactionGroupID = 9 AND b.TransactionCode IN (8002,8302)) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount) ELSE 0 END) AS RoomPackage,
				  SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 6) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS RoomSales,
				  SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 1) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS FBTurnover,
				  SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 8) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS EventTurnover,
				  SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 2) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS MicelliousTurnover,
				  SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 7) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS TaxService
			FROM Folio a WITH (NOLOCK)
				JOIN FolioDetail b WITH (NOLOCK) ON a.ID = b.FolioID  
				JOIN Reservation c with (nolock) ON a.ReservationID = c.ID
			 WHERE b.TransactionDate >= CONVERT(date, @FromDate)
			  AND b.TransactionDate < DATEADD(day, 1, CONVERT(date, @ToDate))     
			GROUP BY  a.ConfirmationNo,c.PersonInChargeID) b

			ON a.ConfirmationNo = b.ConfirmationNo AND a.PersonInChargeID = b.PersonInChargeID LEFT JOIN

		-- Person, Bednight
			(SELECT	DISTINCT 
					a.ConfirmationNo,a.PersonInChargeID,
					COUNT(b.ID) AS RoomNight,
					SUM(b.NoOfAdult) AS A,
					SUM(b.NoOfChild) AS C,
					SUM(b.NoOfChild1) AS C1,
					SUM(b.NoOfChild2) AS C2,
					SUM(b.NoOfAdult+b.NoOfChild) AS BedNight1,
					SUM(b.NoOfAdult+b.NoOfChild+b.NoOfChild1+b.NoOfChild2) AS BedNight2
			FROM	Reservation a WITH (NOLOCK)
					JOIN ReservationRate b WITH (NOLOCK) ON a.ID = b.ReservationID
			WHERE	 a.MainGuest = 1
					AND a.Status NOT IN (3,4,7) AND a.RoomType <> 'XXX'
					AND a.ReservationNo > 0				
					AND a.ProfileCompanyID > 0	
					AND b.RateDate >= CONVERT(date, @FromDate)
					AND b.RateDate < DATEADD(day, 1, CONVERT(date, @ToDate))	
			GROUP BY a.ConfirmationNo, a.PersonInChargeID) c

		ON a.ConfirmationNo = c.ConfirmationNo AND a.PersonInChargeID = c.PersonInChargeID

		WHERE (IsNull(RoomPackage,0) 
				+ IsNull(RoomSales,0) 
				+ IsNull(FBTurnover,0) 
				+ IsNull(EventTurnover,0)
				+ IsNull(MicelliousTurnover,0)
				+ IsNull(TaxService,0)) <> 0 
		GROUP BY a.ProfileID,
				 a.GuestNo,
				 a.GuestName,
				 a.City,
				 a.RsvPersonInCharge			
		ORDER BY a.GuestName
	end

--Profile Individual
IF(@Type = 3)
	begin
		SELECT	a.ProfileID, 
				a.GuestNo,
				a.GuestName,
				a.City,
				@CurrencyID AS CurrencyID,
				SUM(Convert(decimal(18,2),(IsNull(b.RoomSales,0) + IsNull(b.FBTurnover,0) + IsNull(b.EventTurnover,0) + IsNull(b.MicelliousTurnover,0) + IsNull(b.TaxService,0)))) AS [TotalTurnover],
				SUM(b.RoomPackage) RoomPackage,
				SUM(b.RoomSales) RoomSales,
				SUM(b.FBTurnover) FBTurnover,
				SUM(b.EventTurnover) EventTurnover,
				SUM(b.MicelliousTurnover) MicelliousTurnover,
				SUM(b.TaxService) TaxService,
				SUM(c.A) AS TotalAdult,
				SUM(c.C) AS TotalChild,
				SUM(c.C1)AS TotalChild1,
				SUM(c.C2) AS TotalChild2,
				SUM(c.BedNight1) AS BedNightAC,
				SUM(c.BedNight2) AS BedNightAll,
				SUM(c.RoomNight) AS RoomNight,
				CASE WHEN SUM(c.RoomNight) = 0 THEN 0 ELSE Convert(Decimal(18,2),SUM(b.RoomSales)/SUM(c.RoomNight)) END AS AmountAvg,
				a.RsvPersonInCharge		

		FROM

		-- List Profile
			(SELECT DISTINCT 
				  a.ProfileIndividualID AS ProfileID,				  
				  b.Code AS GuestNo,
				  b.Account AS GuestName,
				  b.City,
				  c.Name AS RsvPersonInCharge,
				  a.PersonInChargeID
			FROM  Reservation a WITH (NOLOCK)
				  JOIN Profile b WITH (NOLOCK) ON a.ProfileIndividualID = b.ID
				  LEFT JOIN PersonInCharge c with (nolock) ON a.PersonInChargeID = c.ID
			WHERE  Status NOT IN (3,4,7) AND a.RoomType <> 'XXX'
				  AND a.ReservationNo > 0
				  --AND a.ProfileAgentID = 0 AND a.ProfileCompanyID = 0
			) AS a

			LEFT JOIN

		-- Amount FolioDetail
			(SELECT a.ProfileID, c.PersonInChargeID,					    
				  SUM(CASE WHEN (b.Status = 0 AND b.GroupType = 2 AND b.TransactionGroupID = 9 AND b.TransactionCode IN (8002,8302)) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount) ELSE 0 END) AS RoomPackage,
				  SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 6) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS RoomSales,
				  SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 1) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS FBTurnover,
				  SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 8) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS EventTurnover,
				  SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 2) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS MicelliousTurnover,
				  SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 7) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS TaxService
			FROM Folio a WITH (NOLOCK)
				JOIN FolioDetail b WITH (NOLOCK) ON a.ID = b.FolioID 
				JOIN Reservation c with (nolock) ON a.ReservationID = c.ID
			 WHERE  b.TransactionDate >= CONVERT(date, @FromDate)
			  AND b.TransactionDate < DATEADD(day, 1, CONVERT(date, @ToDate))     
			GROUP BY  a.ProfileID, c.PersonInChargeID) b

			ON a.ProfileID = b.ProfileID AND a.PersonInChargeID = b.PersonInChargeID LEFT JOIN

		-- Person, Bednight
			(SELECT	DISTINCT 
					a.ProfileIndividualID AS ProfileID,	a.PersonInChargeID,
					COUNT(b.ID) AS RoomNight,
					SUM(b.NoOfAdult) AS A,
					SUM(b.NoOfChild) AS C,
					SUM(b.NoOfChild1) AS C1,
					SUM(b.NoOfChild2) AS C2,
					SUM(b.NoOfAdult+b.NoOfChild) AS BedNight1,
					SUM(b.NoOfAdult+b.NoOfChild+b.NoOfChild1+b.NoOfChild2) AS BedNight2
			FROM	Reservation a WITH (NOLOCK), 
					ReservationRate b WITH (NOLOCK)
			WHERE	a.ID = b.ReservationID
					AND a.MainGuest = 1
					AND a.Status NOT IN (3,4,7) AND a.RoomType <> 'XXX'
					AND a.ReservationNo > 0				
					--AND a.ProfileAgentID = 0 AND a.ProfileCompanyID = 0	
					AND b.RateDate >= CONVERT(date, @FromDate)
					AND b.RateDate < DATEADD(day, 1, CONVERT(date, @ToDate))
			GROUP BY a.ProfileIndividualID, a.PersonInChargeID) c

		ON a.ProfileID = c.ProfileID AND a.PersonInChargeID = c.PersonInChargeID

		WHERE (IsNull(RoomPackage,0) 
				+ IsNull(RoomSales,0) 
				+ IsNull(FBTurnover,0) 
				+ IsNull(EventTurnover,0)
				+ IsNull(MicelliousTurnover,0)
				+ IsNull(TaxService,0)) <> 0 
		GROUP BY a.ProfileID,
				 a.GuestNo,
				 a.GuestName,
				 a.City,
				 a.RsvPersonInCharge		 
		ORDER BY a.GuestName
	end


--Individual
IF(@Type = 0)
	begin
		SELECT	a.ProfileID, 
				a.GuestNo,
				a.GuestName,
				a.City,
				@CurrencyID AS CurrencyID,
				SUM(Convert(decimal(18,2),(IsNull(b.RoomSales,0) + IsNull(b.FBTurnover,0) + IsNull(b.EventTurnover,0) + IsNull(b.MicelliousTurnover,0) + IsNull(b.TaxService,0)))) AS [TotalTurnover],
				SUM(b.RoomPackage) RoomPackage,
				SUM(b.RoomSales) RoomSales,
				SUM(b.FBTurnover) FBTurnover,
				SUM(b.EventTurnover) EventTurnover,
				SUM(b.MicelliousTurnover) MicelliousTurnover,
				SUM(b.TaxService) TaxService,
				SUM(c.A) AS TotalAdult,
				SUM(c.C) AS TotalChild,
				SUM(c.C1)AS TotalChild1,
				SUM(c.C2) AS TotalChild2,
				SUM(c.BedNight1) AS BedNightAC,
				SUM(c.BedNight2) AS BedNightAll,
				SUM(c.RoomNight) AS RoomNight,
				CASE WHEN SUM(c.RoomNight) = 0 THEN 0 ELSE Convert(Decimal(18,2),SUM(b.RoomSales)/SUM(c.RoomNight)) END AS AmountAvg,
				a.RsvPersonInCharge		

		FROM

		-- List Profile
			(SELECT DISTINCT 
				  a.ProfileIndividualID AS ProfileID,				  
				  b.Code AS GuestNo,
				  b.Account AS GuestName,
				  b.City,
				  c.Name AS RsvPersonInCharge,
				  a.PersonInChargeID
			FROM  Reservation a WITH (NOLOCK) 
				  JOIN Profile b WITH (NOLOCK) ON a.ProfileIndividualID = b.ID  
				  LEFT JOIN PersonInCharge c with (nolock) ON a.PersonInChargeID = c.ID
			WHERE Status NOT IN (3,4,7) AND a.RoomType <> 'XXX'
				  AND a.ReservationNo > 0
				  AND a.ProfileAgentID = 0 AND a.ProfileCompanyID = 0
			) AS a

			LEFT JOIN

		-- Amount FolioDetail
			(SELECT a.ProfileID, c.PersonInChargeID,					    
				  SUM(CASE WHEN (b.Status = 0 AND b.GroupType = 2 AND b.TransactionGroupID = 9 AND b.TransactionCode IN (8002,8302)) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount) ELSE 0 END) AS RoomPackage,
				  SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 6) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS RoomSales,
				  SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 1) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS FBTurnover,
				  SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 8) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS EventTurnover,
				  SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 2) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS MicelliousTurnover,
				  SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 7) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS TaxService
			FROM Folio a WITH (NOLOCK)
				JOIN FolioDetail b WITH (NOLOCK) ON a.ID = b.FolioID
				JOIN Reservation c with (nolock) ON a.ReservationID = c.ID
			WHERE  b.TransactionDate >= CONVERT(date, @FromDate)
			  AND b.TransactionDate < DATEADD(day, 1, CONVERT(date, @ToDate))     
			GROUP BY  a.ProfileID, c.PersonInChargeID) b

			ON a.ProfileID = b.ProfileID AND a.PersonInChargeID = b.PersonInChargeID LEFT JOIN

		-- Person, Bednight
			(SELECT	DISTINCT 
					a.ProfileIndividualID AS ProfileID,	a.PersonInChargeID,	
					COUNT(b.ID) AS RoomNight,
					SUM(b.NoOfAdult) AS A,
					SUM(b.NoOfChild) AS C,
					SUM(b.NoOfChild1) AS C1,
					SUM(b.NoOfChild2) AS C2,
					SUM(b.NoOfAdult+b.NoOfChild) AS BedNight1,
					SUM(b.NoOfAdult+b.NoOfChild+b.NoOfChild1+b.NoOfChild2) AS BedNight2
			FROM	Reservation a WITH (NOLOCK), 
					ReservationRate b WITH (NOLOCK)
			WHERE	a.ID = b.ReservationID
					AND a.MainGuest = 1
					AND a.Status NOT IN (3,4,7) AND a.RoomType <> 'XXX'
					AND a.ReservationNo > 0				
					AND a.ProfileAgentID = 0 AND a.ProfileCompanyID = 0	
					AND b.RateDate >= CONVERT(date, @FromDate)
					AND b.RateDate < DATEADD(day, 1, CONVERT(date, @ToDate))
			GROUP BY a.ProfileIndividualID, a.PersonInChargeID) c

		ON a.ProfileID = c.ProfileID AND a.PersonInChargeID = c.PersonInChargeID

		WHERE (IsNull(RoomPackage,0) 
				+ IsNull(RoomSales,0) 
				+ IsNull(FBTurnover,0) 
				+ IsNull(EventTurnover,0)
				+ IsNull(MicelliousTurnover,0)
				+ IsNull(TaxService,0)) <> 0 
		GROUP BY a.ProfileID,
				 a.GuestNo,
				 a.GuestName,
				 a.City,
				 a.RsvPersonInCharge		 
		ORDER BY a.GuestName
	end



--------------------------------------------------------------------------
--C1.Product Detail ========================================================
--------------------------------------------------------------------------

-- (by Conf.No)
IF(@Type = 11)
	begin
		SELECT	a.ConfirmationNo,
				a.FirstArr,
				a.LastDep,				
				a.GroupCode,
				@CurrencyID AS CurrencyID,
				Convert(decimal(18,2),(IsNull(b.RoomSales,0) + IsNull(b.FBTurnover,0) + IsNull(b.EventTurnover,0) + IsNull(b.MicelliousTurnover,0) + IsNull(b.TaxService,0))) AS [TotalTurnover],
				b.RoomPackage RoomPackage,
				b.RoomSales RoomSales,
				b.FBTurnover FBTurnover,
				b.EventTurnover EventTurnover,
				b.MicelliousTurnover MicelliousTurnover,
				b.TaxService TaxService,
				c.A AS TotalAdult,
				c.C AS TotalChild,
				c.C1 AS TotalChild1,
				c.C2 AS TotalChild2,
				c.BedNight1 AS BedNightAC,
				c.BedNight2 AS BedNightAll,
				c.RoomNight AS RoomNight,
				'' as RsvPersonInCharge		 

		FROM

		-- List Profile
			(SELECT DISTINCT a.ConfirmationNo, 
					MIN(a.ArrivalDate) FirstArr, 
					MAX(a.DepartureDate) LastDep, 
					MAX(a.GroupCode) GroupCode,
					a.PersonInChargeID	   
			FROM  Reservation a WITH (NOLOCK)
			WHERE (a.ProfileAgentID = @ProfileID OR a.ProfileCompanyID = @ProfileID)
				  AND Status NOT IN (3,4,7) 
				  AND a.RoomType <> 'XXX' 
			GROUP BY a.ConfirmationNo, a.PersonInChargeID) AS a

			LEFT JOIN

		-- Amount FolioDetail
		   (SELECT a.ConfirmationNo, c.PersonInChargeID,				   
				  SUM(CASE WHEN (b.Status = 0 AND b.GroupType = 2 AND b.TransactionGroupID = 9 AND b.TransactionCode IN (8002,8302)) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount) ELSE 0 END) AS RoomPackage,
				  SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 6) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS RoomSales,
				  SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 1) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS FBTurnover,
				  SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 8) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS EventTurnover,
				  SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 2) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS MicelliousTurnover,
				  SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 7) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS TaxService
			FROM  Folio a WITH (NOLOCK)
				JOIN FolioDetail b WITH (NOLOCK) ON a.ID = b.FolioID
				JOIN Reservation c with (nolock) ON a.ReservationID = c.ID
			WHERE  b.TransactionDate >= CONVERT(date, @FromDate)
				  AND b.TransactionDate < DATEADD(day, 1, CONVERT(date, @ToDate))     
			GROUP BY a.ConfirmationNo, c.PersonInChargeID) b

		ON a.ConfirmationNo = b.ConfirmationNo AND a.PersonInChargeID = b.PersonInChargeID LEFT JOIN

		-- Person, Bednight
			(SELECT	DISTINCT 
					a.ConfirmationNo, a.PersonInChargeID,
					COUNT(b.ID) AS RoomNight,
					SUM(b.NoOfAdult) AS A,
					SUM(b.NoOfChild) AS C,
					SUM(b.NoOfChild1) AS C1,
					SUM(b.NoOfChild2) AS C2,
					SUM(b.NoOfAdult+b.NoOfChild) AS BedNight1,
					SUM(b.NoOfAdult+b.NoOfChild+b.NoOfChild1+b.NoOfChild2) AS BedNight2
			FROM	Reservation a WITH (NOLOCK), 
					ReservationRate b WITH (NOLOCK)
			WHERE	a.ID = b.ReservationID
					AND a.MainGuest = 1
					AND a.Status NOT IN (3,4,7) AND a.RoomType <> 'XXX'
					AND a.ReservationNo > 0				
--					AND a.ProfileAgentID > 0	
					AND b.RateDate >= CONVERT(date, @FromDate)
					AND b.RateDate < DATEADD(day, 1, CONVERT(date, @ToDate))	
			GROUP BY a.ConfirmationNo, a.PersonInChargeID) c

		ON a.ConfirmationNo = c.ConfirmationNo AND a.PersonInChargeID = c.PersonInChargeID

		WHERE (IsNull(RoomPackage,0) 
				+ IsNull(RoomSales,0) 
				+ IsNull(FBTurnover,0) 
				+ IsNull(EventTurnover,0)
				+ IsNull(MicelliousTurnover,0)
				+ IsNull(TaxService,0)) <> 0 		
		ORDER BY a.ConfirmationNo
	end



-- (by Room No)
IF(@Type = 12)
	begin
		SELECT	a.ID,
				a.ProfileID, 
				a.RoomNo,
				a.GuestName,				
				a.ConfirmationNo,
				a.ArrivalDate,
				a.DepartureDate,
				a.RoomType,
				a.Packages,
				a.RateCode,
				a.Rate,
				a.Market,
				a.Source,
				@CurrencyID AS CurrencyID,
				Convert(decimal(18,2),(IsNull(b.RoomSales,0) + IsNull(b.FBTurnover,0) + IsNull(b.EventTurnover,0) + IsNull(b.MicelliousTurnover,0) + IsNull(b.TaxService,0))) AS [TotalTurnover],
				b.RoomPackage RoomPackage,
				b.RoomSales RoomSales,
				b.FBTurnover FBTurnover,
				b.EventTurnover EventTurnover,
				b.MicelliousTurnover MicelliousTurnover,
				b.TaxService TaxService,
				c.A AS TotalAdult,
				c.C AS TotalChild,
				c.C1 AS TotalChild1,
				c.C2 AS TotalChild2,
				c.BedNight1 AS BedNightAC,
				c.BedNight2 AS BedNightAll,
				c.RoomNight AS RoomNight,	 
				a.RsvPersonInCharge
		FROM

		-- List Profile
			(SELECT a.ID,
					a.RoomNo,
					a.ProfileIndividualID AS ProfileID,
					CASE WHEN a.ReservationNo <> 0 THEN a.LastName ELSE 'FOLIO MASTER' END AS GuestName,					
					a.ConfirmationNo,
					a.ArrivalDate,
					a.DepartureDate,
					a.RoomType,
					a.Packages,
					a.RateCode,
					a.Rate,
					a.MarketID AS Market,
					a.SourceID as Source,
					c.Name AS RsvPersonInCharge,
					a.PersonInChargeID  
			FROM  Reservation a WITH (NOLOCK)
					LEFT JOIN PersonInCharge c with (nolock) ON a.PersonInChargeID = c.ID
			WHERE a.ConfirmationNo = @ProfileID
				  AND Status NOT IN (3,4,7) ) AS a

			LEFT JOIN

		-- Amount FolioDetail
		   (SELECT a.ReservationID, 	c.PersonInChargeID,			   
				  SUM(CASE WHEN (b.Status = 0 AND b.GroupType = 2 AND b.TransactionGroupID = 9 AND b.TransactionCode IN (8002,8302)) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount) ELSE 0 END) AS RoomPackage,
				  SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 6) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS RoomSales,
				  SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 1) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS FBTurnover,
				  SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 8) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS EventTurnover,
				  SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 2) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS MicelliousTurnover,
				  SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 7) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS TaxService
			FROM  Folio a WITH (NOLOCK)
				  JOIN FolioDetail b WITH (NOLOCK) ON a.ID = b.FolioID
				  JOIN Reservation c with (nolock) ON a.ReservationID = c.ID
			WHERE a.ID = b.FolioID    
				  AND b.TransactionDate >= CONVERT(date, @FromDate)
				  AND b.TransactionDate < DATEADD(day, 1, CONVERT(date, @ToDate))     
			GROUP BY a.ReservationID, b.CurrencyID, c.PersonInChargeID) b

		ON a.ID = b.ReservationID AND a.PersonInChargeID = b.PersonInChargeID LEFT JOIN

		-- Person, Bednight
			(SELECT	a.ID,a.PersonInChargeID,
					COUNT(b.ID) AS RoomNight,
					SUM(b.NoOfAdult) AS A,
					SUM(b.NoOfChild) AS C,
					SUM(b.NoOfChild1) AS C1,
					SUM(b.NoOfChild2) AS C2,
					SUM(b.NoOfAdult+b.NoOfChild) AS BedNight1,
					SUM(b.NoOfAdult+b.NoOfChild+b.NoOfChild1+b.NoOfChild2) AS BedNight2
			FROM	Reservation a, ReservationRate b
			WHERE	a.ID = b.ReservationID
					AND a.MainGuest = 1
					AND a.Status NOT IN (3,4,7) AND a.RoomType <> 'XXX'
					AND a.ReservationNo > 0				
--					AND a.ProfileAgentID > 0	
					AND b.RateDate >= CONVERT(date, @FromDate)
					AND b.RateDate < DATEADD(day, 1, CONVERT(date, @ToDate))	
			GROUP BY a.ID, a.PersonInChargeID) c

		ON a.ID = c.ID AND a.PersonInChargeID = c.PersonInChargeID

		WHERE (IsNull(RoomPackage,0) 
				+ IsNull(RoomSales,0) 
				+ IsNull(FBTurnover,0) 
				+ IsNull(EventTurnover,0)
				+ IsNull(MicelliousTurnover,0)
				+ IsNull(TaxService,0)) <> 0 		
		ORDER BY a.RoomNo --Convert(int,a.ConfirmationNo)
	end


--==============================================================================
--C2.Product Activity by Profile
--==============================================================================




-- Agent
IF(@Type = 101)
	begin
		SELECT	a.ProfileID, 
				a.GuestNo,
				a.GuestName,
				a.City,
				@CurrencyID AS CurrencyID,
				SUM(Convert(decimal(18,2),(IsNull(b.RoomSales,0) + IsNull(b.FBTurnover,0) + IsNull(b.EventTurnover,0) + IsNull(b.MicelliousTurnover,0) + IsNull(b.TaxService,0)))) AS [TotalTurnover],
				SUM(b.RoomPackage) RoomPackage,
				SUM(b.RoomSales) RoomSales,
				SUM(b.FBTurnover) FBTurnover,
				SUM(b.EventTurnover) EventTurnover,
				SUM(b.MicelliousTurnover) MicelliousTurnover,
				SUM(b.TaxService) TaxService,
				SUM(c.A) AS TotalAdult,
				SUM(c.C) AS TotalChild,
				SUM(c.C1)AS TotalChild1,
				SUM(c.C2) AS TotalChild2,
				SUM(c.BedNight1) AS BedNightAC,
				SUM(c.BedNight2) AS BedNightAll,
				SUM(c.RoomNight) AS RoomNight,
				CASE WHEN SUM(c.RoomNight) = 0 THEN 0 ELSE Convert(Decimal(18,2),SUM(b.RoomSales)/SUM(c.RoomNight)) END AS AmountAvg,		 
				a.RsvPersonInCharge
		FROM

		-- Amount FolioDetail
		   (SELECT a.ConfirmationNo, c.PersonInChargeID,			   
				  SUM(CASE WHEN (b.Status = 0 AND b.GroupType = 2 AND b.TransactionGroupID = 9 AND b.TransactionCode IN (8002,8302)) THEN CASE
    WHEN b.CurrencyID = @CurrencyID THEN CONVERT(decimal(18,3), b.Amount)
    WHEN fx.DirectRate IS NOT NULL AND fx.DirectRate <> -1 THEN CONVERT(decimal(18,3), CONVERT(decimal(18,3), b.Amount) * fx.DirectRate)
    WHEN fx.InverseRate IS NOT NULL AND fx.InverseRate <> -1 THEN CONVERT(decimal(18,3), CONVERT(decimal(18,3), b.Amount) / fx.InverseRate)
    WHEN b.CurrencyID = 'VND' THEN CONVERT(decimal(18,3), CONVERT(decimal(18,3), b.Amount) / 21000)
    ELSE CONVERT(decimal(18,3), CONVERT(decimal(18,3), b.Amount) * 21000)
END ELSE 0 END) AS RoomPackage,
				  SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 6) THEN CASE
    WHEN b.CurrencyID = @CurrencyID THEN CONVERT(decimal(18,3), b.Amount)
    WHEN fx.DirectRate IS NOT NULL AND fx.DirectRate <> -1 THEN CONVERT(decimal(18,3), CONVERT(decimal(18,3), b.Amount) * fx.DirectRate)
    WHEN fx.InverseRate IS NOT NULL AND fx.InverseRate <> -1 THEN CONVERT(decimal(18,3), CONVERT(decimal(18,3), b.Amount) / fx.InverseRate)
    WHEN b.CurrencyID = 'VND' THEN CONVERT(decimal(18,3), CONVERT(decimal(18,3), b.Amount) / 21000)
    ELSE CONVERT(decimal(18,3), CONVERT(decimal(18,3), b.Amount) * 21000)
END  ELSE 0 END) AS RoomSales,
				  SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 1) THEN CASE
    WHEN b.CurrencyID = @CurrencyID THEN CONVERT(decimal(18,3), b.Amount)
    WHEN fx.DirectRate IS NOT NULL AND fx.DirectRate <> -1 THEN CONVERT(decimal(18,3), CONVERT(decimal(18,3), b.Amount) * fx.DirectRate)
    WHEN fx.InverseRate IS NOT NULL AND fx.InverseRate <> -1 THEN CONVERT(decimal(18,3), CONVERT(decimal(18,3), b.Amount) / fx.InverseRate)
    WHEN b.CurrencyID = 'VND' THEN CONVERT(decimal(18,3), CONVERT(decimal(18,3), b.Amount) / 21000)
    ELSE CONVERT(decimal(18,3), CONVERT(decimal(18,3), b.Amount) * 21000)
END  ELSE 0 END) AS FBTurnover,
				  SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 8) THEN CASE
    WHEN b.CurrencyID = @CurrencyID THEN CONVERT(decimal(18,3), b.Amount)
    WHEN fx.DirectRate IS NOT NULL AND fx.DirectRate <> -1 THEN CONVERT(decimal(18,3), CONVERT(decimal(18,3), b.Amount) * fx.DirectRate)
    WHEN fx.InverseRate IS NOT NULL AND fx.InverseRate <> -1 THEN CONVERT(decimal(18,3), CONVERT(decimal(18,3), b.Amount) / fx.InverseRate)
    WHEN b.CurrencyID = 'VND' THEN CONVERT(decimal(18,3), CONVERT(decimal(18,3), b.Amount) / 21000)
    ELSE CONVERT(decimal(18,3), CONVERT(decimal(18,3), b.Amount) * 21000)
END  ELSE 0 END) AS EventTurnover,
				  SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 2) THEN CASE
    WHEN b.CurrencyID = @CurrencyID THEN CONVERT(decimal(18,3), b.Amount)
    WHEN fx.DirectRate IS NOT NULL AND fx.DirectRate <> -1 THEN CONVERT(decimal(18,3), CONVERT(decimal(18,3), b.Amount) * fx.DirectRate)
    WHEN fx.InverseRate IS NOT NULL AND fx.InverseRate <> -1 THEN CONVERT(decimal(18,3), CONVERT(decimal(18,3), b.Amount) / fx.InverseRate)
    WHEN b.CurrencyID = 'VND' THEN CONVERT(decimal(18,3), CONVERT(decimal(18,3), b.Amount) / 21000)
    ELSE CONVERT(decimal(18,3), CONVERT(decimal(18,3), b.Amount) * 21000)
END  ELSE 0 END) AS MicelliousTurnover,
				  SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 7) THEN CASE
    WHEN b.CurrencyID = @CurrencyID THEN CONVERT(decimal(18,3), b.Amount)
    WHEN fx.DirectRate IS NOT NULL AND fx.DirectRate <> -1 THEN CONVERT(decimal(18,3), CONVERT(decimal(18,3), b.Amount) * fx.DirectRate)
    WHEN fx.InverseRate IS NOT NULL AND fx.InverseRate <> -1 THEN CONVERT(decimal(18,3), CONVERT(decimal(18,3), b.Amount) / fx.InverseRate)
    WHEN b.CurrencyID = 'VND' THEN CONVERT(decimal(18,3), CONVERT(decimal(18,3), b.Amount) / 21000)
    ELSE CONVERT(decimal(18,3), CONVERT(decimal(18,3), b.Amount) * 21000)
END  ELSE 0 END) AS TaxService
			FROM  Folio a WITH (NOLOCK)
				JOIN FolioDetail b WITH (NOLOCK) ON a.ID = b.FolioID
				JOIN reservation c with (nolock) ON a.ReservationID = c.ID
			LEFT JOIN #FxRates fx ON fx.RateDate = CONVERT(date, b.TransactionDate) AND fx.CurrencyID = b.CurrencyID
			
			WHERE  b.TransactionDate >= CONVERT(date, @FromDate)
				  AND b.TransactionDate < DATEADD(day, 1, CONVERT(date, @ToDate)) 
				  AND b.Status = 0
				  AND b.TransactionGroupID IN (1, 2, 6, 7, 8, 9)
				  AND a.IsMasterFolio = 1 
			GROUP BY a.ConfirmationNo, c.PersonInChargeID) b


		LEFT JOIN

		-- List Profile
			(SELECT DISTINCT 
				  a.ConfirmationNo,
				  b.ID AS ProfileID,
				  b.Code AS GuestNo,
				  b.Account AS GuestName,
				  b.City,
				  c.Name AS RsvPersonInCharge,
				  a.PersonInChargeID
			FROM  Reservation a WITH (NOLOCK) 
				  JOIN Profile b WITH (NOLOCK) ON a.ProfileAgentID = b.ID
				  LEFT JOIN PersonInCharge c with (nolock) ON a.PersonInChargeID = c.ID
			WHERE  Status NOT IN (3,4,7)) AS a		

		ON b.ConfirmationNo = a.ConfirmationNo AND b.PersonInChargeID = a.PersonInChargeID INNER JOIN

		-- Person, Bednight
			(SELECT	DISTINCT 
					a.ConfirmationNo,a.PersonInChargeID,
					COUNT(b.ID) AS RoomNight,
					SUM(b.NoOfAdult) AS A,
					SUM(b.NoOfChild) AS C,
					SUM(b.NoOfChild1) AS C1,
					SUM(b.NoOfChild2) AS C2,
					SUM(b.NoOfAdult+b.NoOfChild) AS BedNight1,
					SUM(b.NoOfAdult+b.NoOfChild+b.NoOfChild1+b.NoOfChild2) AS BedNight2
			FROM	Reservation a WITH (NOLOCK), 
				    ReservationRate b WITH (NOLOCK)
			WHERE	a.ID = b.ReservationID
					AND a.MainGuest = 1
					AND a.Status NOT IN (3,4,7) AND a.RoomType <> 'XXX'
					AND a.ReservationNo > 0				
					AND a.ProfileAgentID > 0	
					AND b.RateDate >= CONVERT(date, @FromDate)
					AND b.RateDate < DATEADD(day, 1, CONVERT(date, @ToDate))	
			GROUP BY a.ConfirmationNo, a.PersonInChargeID) c

		ON b.ConfirmationNo = c.ConfirmationNo AND b.PersonInChargeID = c.PersonInChargeID

		WHERE (IsNull(RoomPackage,0) 
				+ IsNull(RoomSales,0) 
				+ IsNull(FBTurnover,0) 
				+ IsNull(EventTurnover,0)
				+ IsNull(MicelliousTurnover,0)
				+ IsNull(TaxService,0)) <> 0 
		GROUP BY a.ProfileID,
				 a.GuestNo,
				 a.GuestName,
				 a.City,
				 a.RsvPersonInCharge
		ORDER BY a.GuestName
		OPTION (RECOMPILE)
	end


--Company
IF(@Type = 102)
	begin
		SELECT	a.ProfileID, 
				a.GuestNo,
				a.GuestName,
				a.City,
				@CurrencyID AS CurrencyID,
				SUM(Convert(decimal(18,2),(IsNull(b.RoomSales,0) + IsNull(b.FBTurnover,0) + IsNull(b.EventTurnover,0) + IsNull(b.MicelliousTurnover,0) + IsNull(b.TaxService,0)))) AS [TotalTurnover],
				SUM(b.RoomPackage) RoomPackage,
				SUM(b.RoomSales) RoomSales,
				SUM(b.FBTurnover) FBTurnover,
				SUM(b.EventTurnover) EventTurnover,
				SUM(b.MicelliousTurnover) MicelliousTurnover,
				SUM(b.TaxService) TaxService,
				SUM(c.A) AS TotalAdult,
				SUM(c.C) AS TotalChild,
				SUM(c.C1)AS TotalChild1,
				SUM(c.C2) AS TotalChild2,
				SUM(c.BedNight1) AS BedNightAC,
				SUM(c.BedNight2) AS BedNightAll,
				SUM(c.RoomNight) AS RoomNight,
				CASE WHEN SUM(c.RoomNight) = 0 THEN 0 ELSE Convert(Decimal(18,2),SUM(b.RoomSales)/SUM(c.RoomNight)) END AS AmountAvg,
				a.RsvPersonInCharge	

		FROM


		-- Amount FolioDetail
			(SELECT a.ConfirmationNo, c.PersonInChargeID,				
				  SUM(CASE WHEN (b.Status = 0 AND b.GroupType = 2 AND b.TransactionGroupID = 9 AND b.TransactionCode IN (8002,8302)) THEN CASE
    WHEN b.CurrencyID = @CurrencyID THEN CONVERT(decimal(18,3), b.Amount)
    WHEN fx.DirectRate IS NOT NULL AND fx.DirectRate <> -1 THEN CONVERT(decimal(18,3), CONVERT(decimal(18,3), b.Amount) * fx.DirectRate)
    WHEN fx.InverseRate IS NOT NULL AND fx.InverseRate <> -1 THEN CONVERT(decimal(18,3), CONVERT(decimal(18,3), b.Amount) / fx.InverseRate)
    WHEN b.CurrencyID = 'VND' THEN CONVERT(decimal(18,3), CONVERT(decimal(18,3), b.Amount) / 21000)
    ELSE CONVERT(decimal(18,3), CONVERT(decimal(18,3), b.Amount) * 21000)
END ELSE 0 END) AS RoomPackage,
				  SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 6) THEN CASE
    WHEN b.CurrencyID = @CurrencyID THEN CONVERT(decimal(18,3), b.Amount)
    WHEN fx.DirectRate IS NOT NULL AND fx.DirectRate <> -1 THEN CONVERT(decimal(18,3), CONVERT(decimal(18,3), b.Amount) * fx.DirectRate)
    WHEN fx.InverseRate IS NOT NULL AND fx.InverseRate <> -1 THEN CONVERT(decimal(18,3), CONVERT(decimal(18,3), b.Amount) / fx.InverseRate)
    WHEN b.CurrencyID = 'VND' THEN CONVERT(decimal(18,3), CONVERT(decimal(18,3), b.Amount) / 21000)
    ELSE CONVERT(decimal(18,3), CONVERT(decimal(18,3), b.Amount) * 21000)
END  ELSE 0 END) AS RoomSales,
				  SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 1) THEN CASE
    WHEN b.CurrencyID = @CurrencyID THEN CONVERT(decimal(18,3), b.Amount)
    WHEN fx.DirectRate IS NOT NULL AND fx.DirectRate <> -1 THEN CONVERT(decimal(18,3), CONVERT(decimal(18,3), b.Amount) * fx.DirectRate)
    WHEN fx.InverseRate IS NOT NULL AND fx.InverseRate <> -1 THEN CONVERT(decimal(18,3), CONVERT(decimal(18,3), b.Amount) / fx.InverseRate)
    WHEN b.CurrencyID = 'VND' THEN CONVERT(decimal(18,3), CONVERT(decimal(18,3), b.Amount) / 21000)
    ELSE CONVERT(decimal(18,3), CONVERT(decimal(18,3), b.Amount) * 21000)
END  ELSE 0 END) AS FBTurnover,
				  SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 8) THEN CASE
    WHEN b.CurrencyID = @CurrencyID THEN CONVERT(decimal(18,3), b.Amount)
    WHEN fx.DirectRate IS NOT NULL AND fx.DirectRate <> -1 THEN CONVERT(decimal(18,3), CONVERT(decimal(18,3), b.Amount) * fx.DirectRate)
    WHEN fx.InverseRate IS NOT NULL AND fx.InverseRate <> -1 THEN CONVERT(decimal(18,3), CONVERT(decimal(18,3), b.Amount) / fx.InverseRate)
    WHEN b.CurrencyID = 'VND' THEN CONVERT(decimal(18,3), CONVERT(decimal(18,3), b.Amount) / 21000)
    ELSE CONVERT(decimal(18,3), CONVERT(decimal(18,3), b.Amount) * 21000)
END  ELSE 0 END) AS EventTurnover,
				  SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 2) THEN CASE
    WHEN b.CurrencyID = @CurrencyID THEN CONVERT(decimal(18,3), b.Amount)
    WHEN fx.DirectRate IS NOT NULL AND fx.DirectRate <> -1 THEN CONVERT(decimal(18,3), CONVERT(decimal(18,3), b.Amount) * fx.DirectRate)
    WHEN fx.InverseRate IS NOT NULL AND fx.InverseRate <> -1 THEN CONVERT(decimal(18,3), CONVERT(decimal(18,3), b.Amount) / fx.InverseRate)
    WHEN b.CurrencyID = 'VND' THEN CONVERT(decimal(18,3), CONVERT(decimal(18,3), b.Amount) / 21000)
    ELSE CONVERT(decimal(18,3), CONVERT(decimal(18,3), b.Amount) * 21000)
END  ELSE 0 END) AS MicelliousTurnover,
				  SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 7) THEN CASE
    WHEN b.CurrencyID = @CurrencyID THEN CONVERT(decimal(18,3), b.Amount)
    WHEN fx.DirectRate IS NOT NULL AND fx.DirectRate <> -1 THEN CONVERT(decimal(18,3), CONVERT(decimal(18,3), b.Amount) * fx.DirectRate)
    WHEN fx.InverseRate IS NOT NULL AND fx.InverseRate <> -1 THEN CONVERT(decimal(18,3), CONVERT(decimal(18,3), b.Amount) / fx.InverseRate)
    WHEN b.CurrencyID = 'VND' THEN CONVERT(decimal(18,3), CONVERT(decimal(18,3), b.Amount) / 21000)
    ELSE CONVERT(decimal(18,3), CONVERT(decimal(18,3), b.Amount) * 21000)
END  ELSE 0 END) AS TaxService
			FROM  Folio a WITH (NOLOCK)
				  JOIN FolioDetail b WITH (NOLOCK) ON a.ID = b.FolioID
				  JOIN reservation c with (nolock) ON a.ReservationID = c.ID
			LEFT JOIN #FxRates fx ON fx.RateDate = CONVERT(date, b.TransactionDate) AND fx.CurrencyID = b.CurrencyID
			
			WHERE   b.TransactionDate >= CONVERT(date, @FromDate)
				  AND b.TransactionDate < DATEADD(day, 1, CONVERT(date, @ToDate))     
				  AND b.Status = 0
				  AND b.TransactionGroupID IN (1, 2, 6, 7, 8, 9)
				  AND a.IsMasterFolio =1
			GROUP BY  a.ConfirmationNo, c.PersonInChargeID) b

		INNER JOIN

		-- List Profile
			(SELECT DISTINCT
				  a.ConfirmationNo, 
				  b.ID AS ProfileID,
				  b.Code AS GuestNo,
				  b.Account AS GuestName,
				  b.City,
				  c.Name AS RsvPersonInCharge,
				  a.PersonInChargeID
			FROM  Reservation a WITH (NOLOCK)
				  JOIN Profile b WITH (NOLOCK) ON a.ProfileCompanyID = b.ID  
				  LEFT JOIN PersonInCharge c with (nolock) ON a.PersonInChargeID = c.ID
			WHERE Status NOT IN (3,4,7)) AS a

		ON b.ConfirmationNo = a.ConfirmationNo AND b.PersonInChargeID = a.PersonInChargeID LEFT JOIN

		-- Person, Bednight
			(SELECT	DISTINCT 
					a.ConfirmationNo,a.PersonInChargeID,
					COUNT(b.ID) AS RoomNight,
					SUM(b.NoOfAdult) AS A,
					SUM(b.NoOfChild) AS C,
					SUM(b.NoOfChild1) AS C1,
					SUM(b.NoOfChild2) AS C2,
					SUM(b.NoOfAdult+b.NoOfChild) AS BedNight1,
					SUM(b.NoOfAdult+b.NoOfChild+b.NoOfChild1+b.NoOfChild2) AS BedNight2
			FROM	Reservation a WITH (NOLOCK), 
					ReservationRate b WITH (NOLOCK)
			WHERE	a.ID = b.ReservationID
					AND a.MainGuest = 1
					AND a.Status NOT IN (3,4,7) AND a.RoomType <> 'XXX'
					AND a.ReservationNo > 0				
					AND a.ProfileCompanyID > 0	
					AND b.RateDate >= CONVERT(date, @FromDate)
					AND b.RateDate < DATEADD(day, 1, CONVERT(date, @ToDate))	
			GROUP BY a.ConfirmationNo,a.PersonInChargeID) c

		ON b.ConfirmationNo = c.ConfirmationNo AND a.PersonInChargeID = c.PersonInChargeID

		WHERE (IsNull(RoomPackage,0) 
				+ IsNull(RoomSales,0) 
				+ IsNull(FBTurnover,0) 
				+ IsNull(EventTurnover,0)
				+ IsNull(MicelliousTurnover,0)
				+ IsNull(TaxService,0)) <> 0 
		GROUP BY a.ProfileID,
				 a.GuestNo,
				 a.GuestName,
				 a.City,
				 a.RsvPersonInCharge
		ORDER BY a.GuestName
		OPTION (RECOMPILE)
	end


--Profile Individual
IF(@Type = 103)
	begin
		SELECT	a.ProfileID, 
				a.GuestNo,
				a.GuestName,
				a.City,
				@CurrencyID AS CurrencyID,
				SUM(Convert(decimal(18,2),(IsNull(b.RoomSales,0) + IsNull(b.FBTurnover,0) + IsNull(b.EventTurnover,0) + IsNull(b.MicelliousTurnover,0) + IsNull(b.TaxService,0)))) AS [TotalTurnover],
				SUM(b.RoomPackage) RoomPackage,
				SUM(b.RoomSales) RoomSales,
				SUM(b.FBTurnover) FBTurnover,
				SUM(b.EventTurnover) EventTurnover,
				SUM(b.MicelliousTurnover) MicelliousTurnover,
				SUM(b.TaxService) TaxService,
				SUM(c.A) AS TotalAdult,
				SUM(c.C) AS TotalChild,
				SUM(c.C1)AS TotalChild1,
				SUM(c.C2) AS TotalChild2,
				SUM(c.BedNight1) AS BedNightAC,
				SUM(c.BedNight2) AS BedNightAll,
				SUM(c.RoomNight) AS RoomNight,
				CASE WHEN SUM(c.RoomNight) = 0 THEN 0 ELSE Convert(Decimal(18,2),SUM(b.RoomSales)/SUM(c.RoomNight)) END AS AmountAvg,
				a.RsvPersonInCharge	

		FROM


		-- Amount FolioDetail
			(SELECT a.ProfileID,	c.PersonInChargeID,				  
				  SUM(CASE WHEN (b.Status = 0 AND b.GroupType = 2 AND b.TransactionGroupID = 9 AND b.TransactionCode IN (8002,8302)) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount) ELSE 0 END) AS RoomPackage,
				  SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 6) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS RoomSales,
				  SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 1) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS FBTurnover,
				  SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 8) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS EventTurnover,
				  SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 2) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS MicelliousTurnover,
				  SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 7) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS TaxService
			FROM  Folio a WITH (NOLOCK) 
				  JOIN FolioDetail b WITH (NOLOCK) ON a.ID = b.FolioID
				  JOIN Reservation c with (nolock) ON a.ReservationID = c.ID
			WHERE a.ID = b.FolioID    
				  AND b.TransactionDate >= CONVERT(date, @FromDate)
				  AND b.TransactionDate < DATEADD(day, 1, CONVERT(date, @ToDate)) 
				  AND a.IsMasterFolio = 0    
			GROUP BY  a.ProfileID, c.PersonInChargeID) b

		INNER JOIN

		-- List Profile
			(SELECT DISTINCT 
				  a.ProfileIndividualID AS ProfileID,	a.PersonInChargeID,			  
				  b.Code AS GuestNo,
				  b.Account AS GuestName,
				  b.City,
				  c.Name AS RsvPersonInCharge
			FROM  Reservation a WITH (NOLOCK) 
				  JOIN Profile b WITH (NOLOCK) ON a.ProfileIndividualID = b.ID 
				  LEFT JOIN PersonInCharge c with (nolock) ON a.PersonInChargeID = c.ID 
			WHERE  Status NOT IN (3,4,7) AND a.RoomType <> 'XXX'
				  AND a.ReservationNo > 0
				  --AND a.ProfileAgentID = 0 AND a.ProfileCompanyID = 0
			) AS a
		
			ON b.ProfileID = a.ProfileID AND b.PersonInChargeID = a.PersonInChargeID INNER JOIN

		-- Person, Bednight
			(SELECT	DISTINCT 
					a.ProfileIndividualID AS ProfileID, a.PersonInChargeID,
					COUNT(b.ID) AS RoomNight,
					SUM(b.NoOfAdult) AS A,
					SUM(b.NoOfChild) AS C,
					SUM(b.NoOfChild1) AS C1,
					SUM(b.NoOfChild2) AS C2,
					SUM(b.NoOfAdult+b.NoOfChild) AS BedNight1,
					SUM(b.NoOfAdult+b.NoOfChild+b.NoOfChild1+b.NoOfChild2) AS BedNight2
			FROM	Reservation a WITH (NOLOCK), 
					ReservationRate b WITH (NOLOCK)
			WHERE	a.ID = b.ReservationID
					AND a.MainGuest = 1
					AND a.Status NOT IN (3,4,7) AND a.RoomType <> 'XXX'
					AND a.ReservationNo > 0				
					--AND a.ProfileAgentID = 0 AND a.ProfileCompanyID = 0	
					AND b.RateDate >= CONVERT(date, @FromDate)
					AND b.RateDate < DATEADD(day, 1, CONVERT(date, @ToDate))	
			GROUP BY a.ProfileIndividualID, a.PersonInChargeID) c

		ON b.ProfileID = c.ProfileID AND a.PersonInChargeID = c.PersonInChargeID

		WHERE (IsNull(RoomPackage,0) 
				+ IsNull(RoomSales,0) 
				+ IsNull(FBTurnover,0) 
				+ IsNull(EventTurnover,0)
				+ IsNull(MicelliousTurnover,0)
				+ IsNull(TaxService,0)) <> 0 
		GROUP BY a.ProfileID,
				 a.GuestNo,
				 a.GuestName,
				 a.City,
				 a.RsvPersonInCharge
		ORDER BY a.GuestName
	end



--Individual - Direct Booking
IF(@Type = 100)
	begin
		SELECT	a.ProfileID, 
				a.GuestNo,
				a.GuestName,
				a.City,
				@CurrencyID AS CurrencyID,
				SUM(Convert(decimal(18,2),(IsNull(b.RoomSales,0) + IsNull(b.FBTurnover,0) + IsNull(b.EventTurnover,0) + IsNull(b.MicelliousTurnover,0) + IsNull(b.TaxService,0)))) AS [TotalTurnover],
				SUM(b.RoomPackage) RoomPackage,
				SUM(b.RoomSales) RoomSales,
				SUM(b.FBTurnover) FBTurnover,
				SUM(b.EventTurnover) EventTurnover,
				SUM(b.MicelliousTurnover) MicelliousTurnover,
				SUM(b.TaxService) TaxService,
				SUM(c.A) AS TotalAdult,
				SUM(c.C) AS TotalChild,
				SUM(c.C1)AS TotalChild1,
				SUM(c.C2) AS TotalChild2,
				SUM(c.BedNight1) AS BedNightAC,
				SUM(c.BedNight2) AS BedNightAll,
				SUM(c.RoomNight) AS RoomNight,
				CASE WHEN SUM(c.RoomNight) = 0 THEN 0 ELSE Convert(Decimal(18,2),SUM(b.RoomSales)/SUM(c.RoomNight)) END AS AmountAvg,
				a.RsvPersonInCharge	

		FROM


		-- Amount FolioDetail
			(SELECT a.ProfileID,c.PersonInChargeID,				  
				  SUM(CASE WHEN (b.Status = 0 AND b.GroupType = 2 AND b.TransactionGroupID = 9 AND b.TransactionCode IN (8002,8302)) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount) ELSE 0 END) AS RoomPackage,
				  SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 6) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS RoomSales,
				  SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 1) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS FBTurnover,
				  SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 8) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS EventTurnover,
				  SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 2) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS MicelliousTurnover,
				  SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 7) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS TaxService
			FROM  Folio a WITH (NOLOCK) 
				  JOIN FolioDetail b WITH (NOLOCK) ON a.ID = b.FolioID
				  JOIN Reservation c with (nolock) ON a.ReservationID = c.ID
			WHERE  b.TransactionDate >= CONVERT(date, @FromDate)
				  AND b.TransactionDate < DATEADD(day, 1, CONVERT(date, @ToDate)) 
				  AND a.IsMasterFolio = 0    
			GROUP BY  a.ProfileID, c.PersonInChargeID) b

		INNER JOIN

		-- List Profile
			(SELECT DISTINCT 
				  a.ProfileIndividualID AS ProfileID,	a.PersonInChargeID,			  
				  b.Code AS GuestNo,
				  b.Account AS GuestName,
				  b.City,
				  c.Name AS RsvPersonInCharge
			FROM  Reservation a WITH (NOLOCK)
				  JOIN Profile b WITH (NOLOCK) ON a.ProfileIndividualID = b.ID  
				  LEFT JOIN PersonInCharge c with (nolock) ON a.PersonInChargeID = c.ID
			WHERE  Status NOT IN (3,4,7) AND a.RoomType <> 'XXX'
				  AND a.ReservationNo > 0
				  AND a.ProfileAgentID = 0 AND a.ProfileCompanyID = 0
			) AS a
		
			ON b.ProfileID = a.ProfileID AND b.PersonInChargeID = a.PersonInChargeID  INNER JOIN

		-- Person, Bednight
			(SELECT	DISTINCT 
					a.ProfileIndividualID AS ProfileID,a.PersonInChargeID,
					COUNT(b.ID) AS RoomNight,
					SUM(b.NoOfAdult) AS A,
					SUM(b.NoOfChild) AS C,
					SUM(b.NoOfChild1) AS C1,
					SUM(b.NoOfChild2) AS C2,
					SUM(b.NoOfAdult+b.NoOfChild) AS BedNight1,
					SUM(b.NoOfAdult+b.NoOfChild+b.NoOfChild1+b.NoOfChild2) AS BedNight2
			FROM	Reservation a WITH (NOLOCK), 
					ReservationRate b WITH (NOLOCK)
			WHERE	a.ID = b.ReservationID
					AND a.MainGuest = 1
					AND a.Status NOT IN (3,4,7) AND a.RoomType <> 'XXX'
					AND a.ReservationNo > 0				
					AND a.ProfileAgentID = 0 AND a.ProfileCompanyID = 0	
					AND b.RateDate >= CONVERT(date, @FromDate)
					AND b.RateDate < DATEADD(day, 1, CONVERT(date, @ToDate))	
			GROUP BY a.ProfileIndividualID, a.PersonInChargeID) c

		ON b.ProfileID = c.ProfileID AND b.PersonInChargeID = c.PersonInChargeID

		WHERE (IsNull(RoomPackage,0) 
				+ IsNull(RoomSales,0) 
				+ IsNull(FBTurnover,0) 
				+ IsNull(EventTurnover,0)
				+ IsNull(MicelliousTurnover,0)
				+ IsNull(TaxService,0)) <> 0 
		GROUP BY a.ProfileID,
				 a.GuestNo,
				 a.GuestName,
				 a.City,
				 a.RsvPersonInCharge
		ORDER BY a.GuestName
	END
	
	
	

--------------------------------------------------------------------------
--C2.Product Detail ========================================================
--------------------------------------------------------------------------

-- (by Conf.No)
IF(@Type = 111)
	begin
		SELECT	b.ConfirmationNo,
				a.FirstArr,
				a.LastDep,
				a.GroupCode,
				@CurrencyID AS CurrencyID,
			    b.ID,
				Convert(decimal(18,2),(IsNull(b.RoomSales,0) + IsNull(b.FBTurnover,0) + IsNull(b.EventTurnover,0) + IsNull(b.MicelliousTurnover,0) + IsNull(b.TaxService,0))) AS [TotalTurnover],
				b.RoomPackage RoomPackage,
				b.RoomSales RoomSales,
				b.FBTurnover FBTurnover,
				b.EventTurnover EventTurnover,
				b.MicelliousTurnover MicelliousTurnover,
				b.TaxService TaxService,
				c.A AS TotalAdult,
				c.C AS TotalChild,
				c.C1 AS TotalChild1,
				c.C2 AS TotalChild2,
				c.BedNight1 AS BedNightAC,
				c.BedNight2 AS BedNightAll,
				c.RoomNight AS RoomNight,
				a.RsvPersonInCharge		 
				
		FROM

		-- Amount FolioDetail
		   (SELECT a.ConfirmationNo,				  
				   a.ReservationID AS ID, c.PersonInChargeID,
				  SUM(CASE WHEN (b.Status = 0 AND b.GroupType = 2 AND b.TransactionGroupID = 9 AND b.TransactionCode IN (8002,8302)) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount) ELSE 0 END) AS RoomPackage,
				  SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 6) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS RoomSales,
				  SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 1) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS FBTurnover,
				  SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 8) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS EventTurnover,
				  SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 2) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS MicelliousTurnover,
				  SUM(CASE WHEN (b.Status = 0 AND  b.IsSplit = 0 AND b.TransactionGroupID = 7) THEN dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)  ELSE 0 END) AS TaxService
			FROM  Folio a WITH (NOLOCK) 
				  JOIN FolioDetail b WITH (NOLOCK) ON a.ID = b.FolioID
				  JOIN Reservation c with (nolock) ON a.ReservationID = c.ID
			WHERE  b.TransactionDate >= CONVERT(date, @FromDate)
				  AND b.TransactionDate < DATEADD(day, 1, CONVERT(date, @ToDate))    
				  AND a.ProfileID = @ProfileID
				  AND a.IsMasterFolio = 1  
			GROUP BY a.ConfirmationNo,a.ReservationID, c.PersonInChargeID ) b

			INNER JOIN			
			
			-- List Profile
			(SELECT DISTINCT a.ConfirmationNo, 
					MIN(a.ArrivalDate) FirstArr, 
					MAX(a.DepartureDate) LastDep, 
					MAX(a.GroupCode) GroupCode,
					c.Name AS RsvPersonInCharge,
					a.PersonInChargeID	   
			FROM    Reservation a WITH (NOLOCK)
				LEFT JOIN PersonInCharge c with (nolock) ON a.PersonInChargeID = c.ID
			WHERE  (a.ProfileAgentID = @ProfileID OR a.ProfileCompanyID = @ProfileID)
				    AND Status NOT IN (3,4,7) AND a.RoomType <> 'XXX' 
			GROUP BY a.ConfirmationNo, a.PersonInChargeID, c.Name) AS a

		ON b.ConfirmationNo = a.ConfirmationNo AND b.PersonInChargeID = a.PersonInChargeID INNER JOIN

		-- Person, Bednight
			(SELECT	DISTINCT 
					a.ConfirmationNo, a.PersonInChargeID,
					COUNT(b.ID) AS RoomNight,
					SUM(b.NoOfAdult) AS A,
					SUM(b.NoOfChild) AS C,
					SUM(b.NoOfChild1) AS C1,
					SUM(b.NoOfChild2) AS C2,
					SUM(b.NoOfAdult+b.NoOfChild) AS BedNight1,
					SUM(b.NoOfAdult+b.NoOfChild+b.NoOfChild1+b.NoOfChild2) AS BedNight2
			FROM	Reservation a WITH (NOLOCK), 
					ReservationRate b WITH (NOLOCK)
			WHERE	a.ID = b.ReservationID
					AND a.MainGuest = 1
					AND a.Status NOT IN (3,4,7) AND a.RoomType <> 'XXX'
					AND a.ReservationNo > 0				
--					AND a.ProfileAgentID > 0	
					AND b.RateDate >= CONVERT(date, @FromDate)
					AND b.RateDate < DATEADD(day, 1, CONVERT(date, @ToDate))	
			GROUP BY a.ConfirmationNo, a.PersonInChargeID) c

		ON b.ConfirmationNo = c.ConfirmationNo AND b.PersonInChargeID = c.PersonInChargeID

		WHERE (IsNull(RoomPackage,0) 
				+ IsNull(RoomSales,0) 
				+ IsNull(FBTurnover,0) 
				+ IsNull(EventTurnover,0)
				+ IsNull(MicelliousTurnover,0)
				+ IsNull(TaxService,0)) <> 0 		
		ORDER BY b.ConfirmationNo
	end







------
------			DECLARE @sql varchar(Max)
------			DECLARE @Condition varchar(Max)
------
------SET @sql ='SELECT  a.ProfileID,
------			a.GuestNo,
------			a.GuestName,
------			b.CurrencyID,
------			Convert(decimal(18,2),(IsNull(c.RoomSales,0) + IsNull(d.FBTurnover,0) + IsNull(e.EventTurnover,0) + IsNull(f.MicelliousTurnover,0) + IsNull(h.TaxService,0))) AS [TotalTurnover],
------			b.RoomPackage,
--------			g.PackageTurnover,
------			c.RoomSales,
------			d.FBTurnover,
------			e.EventTurnover,
------			f.MicelliousTurnover,
------			h.TaxService,
------			0 AS TotalAdult,
------			0 AS TotalChild,
------			0 AS TotalChild1,
------			0 AS TotalChild2,
------			0 AS BedNightAC,
------			0 AS BedNightAll,
------			0 AS RoomNight,
------			a.Type
------	FROM	
------	
-------- List Profile
------		(SELECT	DISTINCT c.ID AS ProfileID,
------				c.Code AS GuestNo,
------				c.Account AS GuestName, 
------				c.Type	
------		FROM	Folio a, FolioDetail b, Profile c
------		WHERE	a.ID = b.FolioID				
------				AND a.ProfileID = c.ID
------				AND DATEDIFF(day, b.TransactionDate,''' + Convert(varchar,@FromDate) + ''') <= 0
------				AND DATEDIFF(day, b.TransactionDate,''' + Convert(varchar,@ToDate) + ''') >= 0
------				) a
------
------	LEFT JOIN 
------
--------Room & Package
------		(SELECT	b.CurrencyID,
------				d.ID AS ProfileID,								
------				SUM(dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)) AS RoomPackage , 
------				d.Type					
------		FROM	Folio a, FolioDetail b, Profile d
------		WHERE	a.ID = b.FolioID
--------				AND b.TransactionCode = c.Code 
------				AND a.ProfileID = d.ID
------				AND b.Status = 0	
------				AND b.GroupType = 2						
------				AND b.IsSplit = 1		
------				AND DATEDIFF(day,b.TransactionDate,''' + Convert(varchar,@FromDate) + ''') <= 0
------				AND DATEDIFF(day,b.TransactionDate,''' + Convert(varchar,@ToDate) + ''') >= 0					
------		GROUP BY b.CurrencyID, d.ID , d.Type) b
------
------	ON a.ProfileID = b.ProfileID LEFT JOIN	
------	
----------Room Sales
------		(SELECT	b.CurrencyID,
------				d.ID AS ProfileID,								
------				SUM(dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)) AS RoomSales, 
------				d.Type					
------		FROM	Folio a, FolioDetail b, Profile d
------		WHERE	a.ID = b.FolioID
--------				AND b.TransactionCode = c.Code 
------				AND a.ProfileID = d.ID
------				AND b.IsSplit = 0	
------				AND b.Status = 0						
--------				AND c.TransactionType = 0
------				AND b.TransactionGroupID = 6		
------				AND DATEDIFF(day,b.TransactionDate,''' + Convert(varchar,@FromDate) + ''') <= 0
------				AND DATEDIFF(day,b.TransactionDate,''' + Convert(varchar,@ToDate) + ''') >= 0					
------		GROUP BY b.CurrencyID, d.ID, d.Type	) c
------
------	ON a.ProfileID = c.ProfileID LEFT JOIN	
------
----------F&B Turnover
------		(SELECT	b.CurrencyID,
------				d.ID AS ProfileID,								
------				SUM(dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)) AS FBTurnover, 
------				d.Type					
------		FROM	Folio a, FolioDetail b, Profile d
------		WHERE	a.ID = b.FolioID
--------				AND b.TransactionCode = c.Code 
------				AND a.ProfileID = d.ID
------				AND b.IsSplit = 0	
------				AND b.Status = 0	
------				--AND c.TransactionType = 1				
------				AND b.TransactionGroupID = 1	
------				AND DATEDIFF(day,b.TransactionDate,''' + Convert(varchar,@FromDate) + ''') <= 0
------				AND DATEDIFF(day,b.TransactionDate,''' + Convert(varchar,@ToDate) + ''') >= 0					
------		GROUP BY b.CurrencyID, d.ID, d.Type	) d
------
------	ON a.ProfileID = d.ProfileID LEFT JOIN	
------
----------Event Turnover
------	(SELECT	b.CurrencyID,
------				d.ID AS ProfileID,								
------				SUM(dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)) AS EventTurnover, 
------				d.Type				
------		FROM	Folio a, FolioDetail b, Profile d
------		WHERE	a.ID = b.FolioID
--------				AND b.TransactionCode = c.Code 
------				AND a.ProfileID = d.ID
--------				AND b.RowState = b.PostType -1	
------				AND b.IsSplit = 0	
------				AND b.Status = 0		
------				--AND c.TransactionType = 4		
------				AND b.TransactionGroupID = 8				
------				AND DATEDIFF(day,b.TransactionDate,''' + Convert(varchar,@FromDate) + ''') <= 0
------				AND DATEDIFF(day,b.TransactionDate,''' + Convert(varchar,@ToDate) + ''') >= 0					
------		GROUP BY b.CurrencyID, d.ID , d.Type) e
------
------	ON a.ProfileID = e.ProfileID LEFT JOIN	
------
----------Micellious Turnover
------	(SELECT	b.CurrencyID,
------				d.ID AS ProfileID,								
------				SUM(dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)Master) AS MicelliousTurnover, d.Type				
------		FROM	Folio a, FolioDetail b, Profile d
------		WHERE	a.ID = b.FolioID
--------				AND b.TransactionCode = c.Code 
------				AND a.ProfileID = d.ID
------				AND b.IsSplit = 0	
------				AND b.Status = 0	
------				AND b.TransactionGroupID = 2	
--------				AND b.GroupType <> 1	
--------				AND c.TransactionType <> 0	
--------				AND c.TransactionType <> 1
--------				AND c.TransactionType <> 4				
--------				AND c.TransactionType <> 6
------				AND DATEDIFF(day,b.TransactionDate,''' + Convert(varchar,@FromDate) + ''') <= 0
------				AND DATEDIFF(day,b.TransactionDate,''' + Convert(varchar,@ToDate) + ''') >= 0					
------		GROUP BY b.CurrencyID, d.ID, d.Type) f
------
------	ON a.ProfileID = f.ProfileID LEFT JOIN
------
----------Tax & Service charge
------	(SELECT	b.CurrencyID,
------				d.ID AS ProfileID,								
------				SUM(dbo.calExchangeCurrency_Market(b.TransactionDate,b.CurrencyID,@CurrencyID,b.Amount)) AS TaxService, 
------				d.Type				
------		FROM	Folio a, FolioDetail b, Transactions c, Profile d
------		WHERE	a.ID = b.FolioID
------				AND b.TransactionCode = c.Code 
------				AND a.ProfileID = d.ID
------				AND b.IsSplit = 0	
------				AND b.Status = 0		
------				AND c.TransactionType = 6					
------				AND DATEDIFF(day,b.TransactionDate,''' + Convert(varchar,@FromDate) + ''') <= 0
------				AND DATEDIFF(day,b.TransactionDate,''' + Convert(varchar,@ToDate) + ''') >= 0					
------		GROUP BY b.CurrencyID, d.ID , d.Type) h
------
------	ON a.ProfileID = h.ProfileID '
------
------SET @Condition = '';
------	SET @Condition = @Condition + 'WHERE a.Type IN ('+ char(39)+@ProfileType+ char(39) +') '
------
------exec (@sql + @Condition)


END





GO
