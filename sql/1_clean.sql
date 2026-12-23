-- One row per municipality and year for each source, under our own names. The service's labels are not used: some sit on the
-- wrong line (its "Liabilities" is really the total of the long-term assets), so each code below was checked by adding up.
create table places as select "municipality.demarcation_code" as code, trim("municipality.name") as name, case when "municipality.province_name" = 'Kwazulu-Natal' then 'KwaZulu-Natal' else "municipality.province_name" end as province,
    case "municipality.category" when 'A' then 'Metro' when 'B' then 'Local' else 'District' end as kind, "municipality.miif_category" as size_group from raw('municipalities');

create table audits as select "demarcation.code" as code, "financial_year_end.year"::int as year, case "opinion.code" when 'unqualified' then 'Clean' when 'unqualified_emphasis_of_matter' then 'Good, with findings'
    when 'qualified' then 'Qualified' when 'adverse' then 'Failed' when 'disclaimer' then 'Failed' when 'outstanding' then 'Not finished' end as result from raw('audits');

create table spending as select "demarcation.code" as code, year_of(filename) as year,
    sum("amount.sum") filter ("item.code" in ('3100', '3200', '3300', '3400', '3700', '3800', '3900', '4100')) as paid_out,       -- needs cash: no depreciation, no written-off debt
    sum("amount.sum") filter ("item.code" in ('3100', '3200')) as wages, sum("amount.sum") filter ("item.code" between '3100' and '4300') as added_up, max("amount.sum") filter ("item.code" = '4400') as their_total
from raw('income_*') group by all;

create table bank as select "demarcation.code" as code, year_of(filename) as year, max("amount.sum") as cash from raw('balance_*') where "item.code" = '0120' group by all;
create table cash_form as select "demarcation.code" as code, year_of(filename) as year, max("amount.sum") as cash from raw('cashflow_*') where "item.code" = '0430' group by all;

-- The form for unpaid accounts counts most municipalities twice when it is split by service. The split by customer adds up.
create table owed as select "demarcation.code" as code, year_of(filename) as year, case "item.code" when '2200' then 'Government' when '2300' then 'Business' when '2400' then 'Households' else 'Other' end as customer,
    sum("total_amount.sum") as owed, sum("g1_amount.sum") as over_a_year from raw('owed_*') where "item.code" in ('2200', '2300', '2400', '2500') group by all;

create table rules as select "demarcation.code" as code, "financial_year_end.year"::int as year, sum(amount) as against from raw('against_the_rules') group by all;
