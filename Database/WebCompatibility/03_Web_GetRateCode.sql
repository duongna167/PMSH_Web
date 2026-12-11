-- Read-only compatibility endpoint for ReservationService.GetRateCode.
-- Uses the same adult-price columns and nightly AVG option as
-- spReservationRateQueryDetail; currency/package groups remain separate.
CREATE PROCEDURE dbo.Web_GetRateCode
    @ArrivalDate datetime, @DepartureDate datetime, @Adults int, @RoomType int
AS
BEGIN
    SET NOCOUNT ON;
    IF @DepartureDate<@ArrivalDate
    BEGIN
        RAISERROR('Departure date must not precede arrival date.',16,1);
        RETURN;
    END;
    DECLARE @adult int=CASE WHEN @Adults BETWEEN 1 AND 15 THEN @Adults ELSE 1 END;
    DECLARE @column sysname=N'A'+CONVERT(nvarchar(2),@adult);
    DECLARE @sql nvarchar(max)=N'
SELECT v.RateCodeID,v.RoomTypeID,v.RateCode,v.CurrencyID,v.PackageID,
       AVG(CONVERT(decimal(18,3),v.'+QUOTENAME(@column)+N')) AS Amount,
       AVG(CONVERT(decimal(18,3),v.'+QUOTENAME(@column+N'AfterTax')+N')) AS AmountAfterTax
FROM dbo.VwRatRateQuery v
WHERE v.Active=1 AND (@RoomType<=0 OR v.RoomTypeID=@RoomType)
  AND v.RateDate>=CONVERT(date,@ArrivalDate)
  AND v.RateDate<CASE WHEN CONVERT(date,@DepartureDate)=CONVERT(date,@ArrivalDate)
                    THEN DATEADD(day,1,CONVERT(date,@ArrivalDate))
                    ELSE CONVERT(date,@DepartureDate) END
GROUP BY v.RateCodeID,v.RoomTypeID,v.RateCode,v.CurrencyID,v.PackageID
ORDER BY v.RateCode,v.RoomTypeID,v.CurrencyID,v.PackageID;';
    EXEC sys.sp_executesql @sql,N'@ArrivalDate datetime,@DepartureDate datetime,@RoomType int',
         @ArrivalDate,@DepartureDate,@RoomType;
END;
