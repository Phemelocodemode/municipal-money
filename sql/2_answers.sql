-- Days of cash: how long the money in the bank lasts when no more comes in.
create table money as select code, year, b.cash, s.paid_out, s.wages, 365.0 * b.cash / s.paid_out as days, r.against,
    case when days < 0 then 1 when days < 30 then 2 when days < 60 then 3 when days < 90 then 4 else 5 end as sort, case sort when 1 then 'Overdrawn' when 2 then '0 to 30' when 3 then '30 to 60' when 4 then '60 to 90' else 'Over 90' end as days_left
from spending s join bank b using (code, year) left join rules r using (code, year) where s.paid_out > 0 and b.cash is not null;

create table card as select a.code, a.year, a.result, m.days, m.cash, m.paid_out, m.wages / m.paid_out as wage_share, m.against, m.against / m.paid_out as against_share, o.owed, o.households, o.over_a_year
from audits a left join money m using (code, year)
left join (select code, year, sum(owed) as owed, sum(owed) filter (customer = 'Households') as households, sum(over_a_year) as over_a_year from owed group by all) o using (code, year);

-- What happens the year after? Every pair of years since 2016.
create table next_year as with n as (select a.result as this_year, b.result as next_year, count(*) as times
from audits a join audits b on b.code = a.code and b.year = a.year + 1 where a.year >= 2016 group by all)
select *, 1.0 * times / sum(times) over (partition by this_year) as share,
    case this_year when 'Clean' then 1 when 'Good, with findings' then 2 when 'Qualified' then 3 when 'Failed' then 4 else 5 end as sort from n;

-- Money owed over time, only for the municipalities that sent the form in every year.
create table owed_by_year as with every_year as (select code from owed where year >= 2021 group by code having count(distinct year) = 5 and min(owed) is not null)
select year, customer, sum(owed) as owed, sum(over_a_year) as over_a_year, max(n) as places from owed cross join (select count(*) as n from every_year) where year >= 2021 and code in (from every_year) group by all;
