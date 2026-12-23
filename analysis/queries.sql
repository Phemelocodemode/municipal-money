-- How do the audits go? | Year | Clean | Good, with findings | Qualified | Failed | Not finished
select year, count(*) filter (result = 'Clean'), count(*) filter (result = 'Good, with findings'), count(*) filter (result = 'Qualified'), count(*) filter (result = 'Failed'), count(*) filter (result = 'Not finished') from audits where year >= 2016 group by year order by year;

-- Where are the clean audits? | Province | Municipalities | Clean in 2025 | Failed or not finished
select province, count(*), count(*) filter (result = 'Clean'), count(*) filter (result in ('Failed', 'Not finished')) from audits join places using (code) where year = 2025 group by province order by 3 desc, 1;

-- What happens the year after? Since 2016 | This year | Clean next year | Good, with findings | Qualified | Failed or not finished | Times seen
select this_year, format('{:.0f}%', 100 * coalesce(sum(share) filter (next_year = 'Clean'), 0)), format('{:.0f}%', 100 * coalesce(sum(share) filter (next_year = 'Good, with findings'), 0)), format('{:.0f}%', 100 * coalesce(sum(share) filter (next_year = 'Qualified'), 0)),
    format('{:.0f}%', 100 * coalesce(sum(share) filter (next_year in ('Failed', 'Not finished')), 0)), sum(times)::int from next_year where this_year <> 'Not finished' group by this_year order by sum(share) filter (next_year = 'Clean') desc nulls last, this_year;

-- How long does the cash last? | Year | Municipalities | Middle one, in days | Under 30 days | Overdrawn
select year, count(*), round(median(days))::int, format('{} ({:.0f}%)', count(*) filter (days < 30), 100.0 * count(*) filter (days < 30) / count(*)), count(*) filter (days < 0) from money group by year order by year;

-- The eight metros | Metro | Days of cash, 2020 | Days of cash, 2025 | Audit in 2025
select name, max(round(days)::int) filter (year = 2020), max(round(days)::int) filter (year = 2025), max(result) filter (year = 2025) from card join places using (code) where kind = 'Metro' group by name order by 3 desc;

-- Do good books and cash go together? 2025 | Audit | Municipalities | Middle one, days of cash | Under 30 days
select result, count(*), round(median(days))::int, format('{:.0f}%', 100.0 * count(*) filter (days < 30) / count(*)) from card where year = 2025 and days is not null and result <> 'Not finished' group by result order by 3 desc;

-- Who owes the municipalities? 2025, without Johannesburg, which didn't send this form | Customer | Billion rand | Share | Older than a year
select customer, format('{:.0f}', sum(owed) / 1e9), format('{:.0f}%', 100 * sum(owed) / sum(sum(owed)) over ()), format('{:.0f}%', 100 * sum(over_a_year) / sum(owed)) from owed where year = 2025 group by customer order by sum(owed) desc;

-- How fast does that grow? Only municipalities that sent the form in all five years | Year | Municipalities | Billion rand
select year, max(places), format('{:.0f}', sum(owed) / 1e9) from owed_by_year group by year order by year;

-- Money spent against the rules | Year | Billion rand | Biggest single amount, billion
select year, format('{:.0f}', sum(against) / 1e9), format('{:.1f}', max(against) / 1e9) from rules where year >= 2020 group by year order by year;
