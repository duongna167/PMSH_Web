-- Web Room Occupancy Chart only. Does not ALTER dbo.spRptRoomOccupancy.
-- Same result as the original SP, with:
-- 1) NULLIF so % is 0 when TotalRoom - OOO = 0 (Zone has no rooms)
-- 2) empty @Zone = all zones (not IN (''))
IF OBJECT_ID(N'dbo.spRptRoomOccupancyChartWeb', N'P') IS NOT NULL
    DROP PROCEDURE dbo.spRptRoomOccupancyChartWeb;
GO
CREATE PROCEDURE dbo.spRptRoomOccupancyChartWeb
    @dtpFromDate datetime,
    @dtpToDate datetime,
    @Zone varchar(30) = ''
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @sql varchar(max);
    DECLARE @z varchar(30) = REPLACE(ISNULL(@Zone, ''), '''', '');
    DECLARE @zf varchar(200);
    IF @z = ''
        SET @zf = '1=1';
    ELSE
        SET @zf = 'ZoneCode = ''' + @z + '''';

    SET @sql =
    '
    declare @TotalRoom int
    set @TotalRoom=isnull((Select count(a.ID) from Room a with (nolock), RoomType b with (nolock)
                    where a.RoomTypeID=b.ID and b.IsPseudo<>1 and (' + REPLACE(@zf, 'ZoneCode', 'b.ZoneCode') + ')),0)
    select t.Description ''Fair'', t.Date
    ,''Vac Ro''=@TotalRoom-isnull(Res.NoOfRoom,0)-isnull(OOO.NoOfRoom,0),''Res Ro''=isnull(Res.NoOfRoom,0)
    ,''Non Deduct Ro''=isnull(NonDeduct.NoOfRoom,0)
    ,''Alt Ro''=isnull(Alt.NoOfRoom,0)
    ,''Tota Ro1''=isnull(Res.NoOfRoom,0)+isnull(OOO.NoOfRoom,0)
    ,''A Ro''=isnull(Arr.NoOfRoom,0)
    ,''Dep Ro''=isnull(Dep.NoOfRoom,0),''OOO''=isnull(OOO.NoOfRoom,0)
    ,''Tota Ro2''=isnull(Res.NoOfRoom,0)+isnull(NonDeduct.NoOfRoom,0)+isnull(Alt.NoOfRoom,0)
    ,''%''= convert(decimal(18,2),convert(decimal(18,2),isnull(Res.NoOfRoom,0))*100
            / NULLIF(Convert(decimal(18,2),@TotalRoom-isnull(OOO.NoOfRoom,0)),0))
    ,''MonthDisplay''=convert(varchar,DateName(Month,t.Date))+'' / ''+convert(varchar,year(t.Date))
    ,''MonthGroup''= convert(int,convert(varchar,month(t.Date))+convert(varchar,year(t.Date)))
    ,''DOW''=datename(dw,t.Date)
    from
    (
        select b.Description,a.Date
        from RoomInventory a with (nolock) left join
            RoomAvailibilityColor b with (nolock) on datediff(day,a.Date,b.Date)=0
        where datediff(day,''' + convert(varchar, @dtpFromDate) + ''',a.Date)>=0 and datediff(day,''' + convert(varchar, @dtpToDate) + ''',a.Date)<=0
    ) t
    left join
    (
        select sum(c.NoOfRoom) NoOfRoom,CONVERT(VARCHAR,d.RateDate,111) AS RateDate
        from Reservation c with (nolock),ReservationRate d with (nolock),RoomType e with (nolock)
        where c.ID=d.ReservationID and c.Status not in (3,4,7)and c.RoomTypeID = e.ID and e.IsPseudo<>1
        and c.MainGuest=1 and datediff(day,''' + convert(varchar, @dtpFromDate) + ''',d.RateDate)>=0 and datediff(day,''' + convert(varchar, @dtpToDate) + ''',d.RateDate)<=0
        and (' + REPLACE(@zf, 'ZoneCode', 'e.ZoneCode') + ')
        group by CONVERT(VARCHAR,d.RateDate,111)
    ) Res on datediff(day,Res.RateDate,t.Date)=0
    left join
    (
        select sum(c.NoOfRoom) NoOfRoom, CONVERT(VARCHAR,d.RateDate,111) AS RateDate
        from Reservation c with (nolock),ReservationRate d with (nolock),RoomType e with (nolock),ReservationType f with (nolock)
        where c.ID=d.ReservationID and c.Status not in (3,4,7)and c.RoomTypeID=e.ID and e.IsPseudo<>1
        and c.MainGuest=1 and datediff(day,''' + convert(varchar, @dtpFromDate) + ''',d.RateDate)>=0 and datediff(day,''' + convert(varchar, @dtpToDate) + ''',d.RateDate)<=0
        and c.ReservationTypeID=f.ID and f.Deduct=0 and (' + REPLACE(@zf, 'ZoneCode', 'e.ZoneCode') + ')
        group by CONVERT(VARCHAR,d.RateDate,111)
    ) NonDeduct on datediff(day,NonDeduct.RateDate,t.Date)=0
    left join
    (
        select sum(a.NoOfRoom) NoOfRoom, convert(date,a.ArrivalDate ) as ArrivalDate
        from Reservation a with (nolock), RoomType b with (nolock)
        where a.ROomTypeID=b.ID and a.Status not in (3,4,7) and b.IsPseudo<>1 and a.MainGuest=1
        and (' + REPLACE(@zf, 'ZoneCode', 'b.ZoneCode') + ')
        group by convert(date,a.ArrivalDate )
    ) Arr on datediff(day,Arr.ArrivalDate,t.Date)=0
    left join
    (
        select sum(a.NoOfRoom) NoOfRoom, (a.DepartureDate) [day]
        from Reservation a with (nolock), RoomType b with (nolock)
        where a.ROomTypeID=b.ID and a.Status not in (3,4,7) and b.IsPseudo<>1 and a.MainGuest=1
        and datediff(day,''' + convert(varchar, @dtpToDate) + ''',a.DepartureDate)<=0 and datediff(day,''' + convert(varchar, @dtpFromDate) + ''',a.DepartureDate)>=0
        and (' + REPLACE(@zf, 'ZoneCode', 'b.ZoneCode') + ')
        group by (a.DepartureDate)
    ) Dep on datediff(day,Dep.[day],t.Date)=0
    left join
    (
        select sum(b.Quantity) NoOfRoom,b.Date
        from BusinessBlock a with (nolock), BusinessBlockDetail b with (nolock), BBStatus c with (nolock), RoomType d with (nolock)
        where a.ID=b.BusinessBlockID and a.Status=c.ID and c.[Action]=1 and b.RoomTypeID=d.ID
        and datediff(day,''' + convert(varchar, @dtpFromDate) + ''', b.Date)>=0 and  datediff(day,''' + convert(varchar, @dtpToDate) + ''', b.Date)<=0
        and (' + REPLACE(@zf, 'ZoneCode', 'd.ZoneCode') + ')
        group by b.Date
    ) Alt on datediff(day,Alt.Date,t.Date)=0
    left join
    (
        select count(x.RoomID) NoOfRoom,x.Date from
        (	select a.RoomID, b.Date from RoomInventory b with (nolock) left join  BusinessBlock a with (nolock) on
            datediff(day,b.Date, a.FromDateOOO)<=0 and  datediff(day,b.Date, a.ToDateOOO)>0, Room c, RoomType d
            where a.RoomID=c.ID and c.RoomTypeID=d.ID and (' + REPLACE(@zf, 'ZoneCode', 'd.ZoneCode') + ') and
            datediff(day,a.FromDateOOO, ''' + convert(varchar, @dtpToDate) + ''')>=0
            and datediff(day,a.ToDateOOO, ''' + convert(varchar, @dtpFromDate) + ''')<0
            and datediff(day,b.Date, ''' + convert(varchar, @dtpToDate) + ''')>=0 and  datediff(day,b.Date,''' + convert(varchar, @dtpFromDate) + ''')<=0
            and a.IsBB=0 and a.OOOStatus=1
            group by a.RoomID,b.Date
        ) x	group by x.Date
    ) OOO on datediff(day,OOO.Date,t.Date)=0
    group by t.Description, t.Date,Res.NoOfRoom,NonDeduct.NoOfRoom,Alt.NoOfRoom,OOO.NoOfRoom,Arr.NoOfRoom, Dep.NoOfRoom
    order by t.Date
    ';

    EXEC(@sql);
END
GO
