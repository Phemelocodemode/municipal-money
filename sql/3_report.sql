-- What the Power BI report reads. 27 houses fit in a street, so big provinces get two.
create table towns as select code, case when count(*) over (partition by name) > 1 then name || ', ' || province else name end as town, province, kind, size_group from places where code in (select code from audits where year = 2025);

create table houses as with r as (
    select a.code, a.year, t.province, a.result, row_number() over (partition by a.year, t.province order by case a.result when 'Clean' then 1 when 'Good, with findings' then 2 when 'Qualified' then 3 when 'Failed' then 4 else 5 end, t.town) - 1 as n
    from audits a join towns t using (code) where a.year >= 2016
),
streets as (select province, (count(*) + 26) // 27 as rows, row_number() over (order by province) - 1 as k from towns group by province),
tops as (select *, (coalesce(sum(rows) over (order by k rows between unbounded preceding and 1 preceding), 0) * 38 + k * 9)::int as top from streets)
select r.year, r.code, r.province, r.result, (150 + (n % 27) * 20)::int as x, (138 + top + (n // 27) * 38)::int as y, (hash(r.code) % 3)::int as shape from r join tops using (province);

create table hall as with c as (select k.*, t.kind || t.size_group as peers from card k join towns t using (code) where year = 2025)
select c.code, c.result, c.days, c.wage_share, c.against, c.against_share, c.owed, c.households, c.owed / c.paid_out as owed_share, p.* exclude (peers), c.paid_out
from c join (select peers, median(days) as peer_days, median(wage_share) as peer_wages, median(against_share) as peer_against, median(owed / paid_out) as peer_owed, count(*) as peer_count from c group by peers) p using (peers);

create table trend as with c as (select k.code, k.year, k.days, t.kind || t.size_group as peers from card k join towns t using (code) where k.year >= 2020 and k.days is not null)
select code, year, days, (select median(b.days) from c b where b.peers = c.peers and b.year = c.year) as peer_days from c;

create table flags as select code, year, result from audits where code in (select code from towns);
