USE [ARCUSYM000]
GO

/****** Object:  StoredProcedure [cu].[KFCU_sp_GetKasasaQualifiers]    Script Date: 7/7/2026 8:45:49 AM ******/
SET ANSI_NULLS ON
GO

SET QUOTED_IDENTIFIER ON
GO







CREATE PROCEDURE [cu].[KFCU_sp_GetKasasaQualifiers]
as
begin 
create table #tempdate  -- this will be a table of the month end dates 
(ID [int] IDENTITY(1,1) NOT NULL,
datekey int,
MonthBegin varchar(10),
KasasaStart varchar(10),
KasasaEnd varchar(10))


DECLARE @latestProcessDate INT =(SELECT ProcessDate FROM dbo.ufnARCUGetLatestProcessDate()) 
DECLARE @prevmonthProcessDateKey INT = (select PrevMonthEndDatekey from dimdate where datekey=@latestProcessDate)

DECLARE @prevmonthProcessDate DATE = (select PrevMonthEndDate from dimdate where datekey=@latestProcessDate)
DECLARE @prevFiveMonthbegindate date = (SELECT DATEADD(DAY, 1, EOMONTH(DATEADD(month, -5 , @prevmonthProcessDate))))

insert into #tempdate
SELECT datekey,convert(varchar,MonthBeginDate,101) as MonthBegin,
       convert(varchar,MonthEndDate,101) as KasasaStart,
	   convert(varchar,(dateadd(day,-1,convert(varchar,MonthEndDate,101))),101) as KasasaEnd
	 FROM [ARCUSYM000].[dbo].[dimDate]
 where islastdayofmonth='Y'
 and fulldate between @prevFiveMonthbegindate and getdate()
 order by datekey
  
 declare @B1 varchar(10) = (select KasasaStart from #tempdate where ID=1)
 declare @E1 varchar(10) = (select KasasaEnd from #tempdate where ID=2)
 declare @B2 varchar(10) = (select  KasasaStart from #tempdate where ID=2)
 declare @E2 varchar(10) = (select KasasaEnd from #tempdate where ID=3)
 declare @B3 varchar(10) = (select KasasaStart from #tempdate where ID=3)
 declare @E3 varchar(10) = (select KasasaEnd from #tempdate where ID=4)
 declare @B4 varchar(10) = (select  KasasaStart from #tempdate where ID=4)
 declare @E4 varchar(10) = (select KasasaEnd from #tempdate where ID=5)
 

create table #transach
 (ID [int] IDENTITY(1,1) NOT NULL,
  parentaccount varchar(10),
  parentid varchar(4),
  Kasasamonth int,
  numtrans int,
  numach int
   UNIQUE NONCLUSTERED (id,[parentaccount], [parentid],Kasasamonth,numtrans,numach))

insert into #transach (parentaccount,parentid,Kasasamonth,numtrans,numach)
select ST1.parentaccount,ST1.parentid,--datepart(mm,ST1.effectivedate),
CASE when ST1.effectivedate between @B1 and @E1 then datepart(mm,@E1)
     when ST1.effectivedate between @B2 and @E2 then datepart(mm,@E2)
     when ST1.effectivedate between @B3 and @E3 then datepart(mm,@E3)
     when ST1.effectivedate between @B4 and @E4 then datepart(mm,@E4)
	 end as KasasaMonth
,
  sum(CASE WHEN ST1.sourcecode in ('G','O')  and ST1.balancechange < 0. then 1 else 0 end) as trans
, sum(CASE WHEN ST1.sourcecode = 'E'  then 1 else 0 end) as ACHtrans
 from SAVINGSTRANSACTION ST1 
 where ST1.SOURCECODE in ('G','O','E') 
    and ST1.effectiveDATE between @B1 and @E4	
 group by ST1.parentaccount,ST1.parentid,
   CASE when ST1.effectivedate between @B1 and @E1 then datepart(mm,@E1)
     when ST1.effectivedate between @B2 and @E2 then datepart(mm,@E2)
     when ST1.effectivedate between @B3 and @E3 then datepart(mm,@E3)
     when ST1.effectivedate between @B4 and @E4 then datepart(mm,@E4)
	 end 



select  N.SSN
--, isnull(N.first,'') + ' '  + N.last as Name, S.parentaccount
--,B1.numtrans as B1numtrans, B1.numach as B1numach
--,B2.numtrans as B2numtrans, B2.numach as B2numach
--,B3.numtrans as B3numtrans, B3.numach as B3numach
--,B4.numtrans as B4numtrans, B4.numach as B4numach
from SAVINGS S
inner join NAME N on N.PARENTACCOUNT=S.PARENTACCOUNT
 and N.type=0 and N.ProcessDate=S.processdate
inner join ACCOUNT A on A.ACCOUNTNUMBER=S.PARENTACCOUNT
 and A.closedate is null and A.type in (1,2)
 and A.ProcessDate= @prevmonthProcessDateKey

left join #transach B1 on S.parentaccount = B1.parentaccount and S.ID = B1.parentID
          and B1.Kasasamonth = datepart(month, @E1)
left join #transach B2 on S.parentaccount = B2.parentaccount and S.ID = B2.parentID
           and B2.Kasasamonth = datepart(month, @E2)
left join #transach B3 on S.parentaccount = B3.parentaccount and S.ID = B3.parentID
           and B3.Kasasamonth = datepart(month, @E3)
left join #transach B4 on S.parentaccount = B4.parentaccount and S.ID = B4.parentID
           and B4.Kasasamonth = datepart(month, @E4)
    
where S.processdate= @latestProcessDate
     and S.CLOSEDATE is null and S.CHARGEOFFDATE is null
           and s.type in (89,90,92,93)
and   B1.numtrans >=12 and B1.numach >=1 
and   B2.numtrans >=12 and B2.numach >=1 
and   B3.numtrans >=12 and B3.numach >=1 
and   B4.numtrans >=12 and B4.numach >=1 
  

drop table #tempdate
drop table #transach
end
GO

