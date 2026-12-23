# Municipal money: clean books, empty tanks and unpaid accounts

What do South Africa's own public figures say about its 257 municipalities? A pipeline that pulls them from National
Treasury's web service, cleans them, and puts them in a Power BI report where you can look up any municipality. Built with
Python, **a public web API**, **DuckDB SQL** and **Power BI**.

**The data is real.** It comes from [Municipal Money](https://municipaldata.treasury.gov.za), a public service of National
Treasury, fetched on 23 December 2026. Years end in June, so 2025 is July 2024 to June 2025. Built with AI assistance (Claude
Code).

![Power BI: a town of 257 houses coloured by audit result](docs/report-page-1.png)

## The main findings

**1. Fewer failures, but no more clean audits.** 25 of 243 municipalities failed their audit in 2016, and 13 of 257 in 2025. Clean audits went
from 48 to 39, and 21 of those 39 are in the Western Cape. Results stick: 76% of clean audits were clean again a year later,
and of 723 qualified audits not one was clean the year after.

**2. Half have less than a month of cash.** If no more money came in, 125 of 254 municipalities would run dry within 30 days.
In 2020 it was 43% of them, and now it's 49%. Among the metros, Cape Town had 107 days and Ekurhuleni 12.

**3. Customers owe more every year.** In the 169 municipalities that sent the form every year, unpaid accounts grew from R131
billion in 2021 to R214 billion in 2025. Across all that sent it in 2025, households owe 69%, and government itself 7%.

Clean audits and cash go together: the middle municipality with a clean audit had 102 days of cash, and with a qualified one 20.
That doesn't show that one causes the other.

All results: [analysis/results.md](analysis/results.md). The questions in SQL: [analysis/queries.sql](analysis/queries.sql)

## Real data has real problems

| What I found | What I did |
|---|---|
| Cash on the cash flow form matches the balance sheet for only 2 of 253 municipalities | Used the balance sheet, and left that form out |
| Unpaid accounts split by service count most municipalities about twice | Used the split by customer, which adds up every time |
| Some labels sit on the wrong line: "Liabilities" is the total of the long-term assets | Checked each line by adding up, and gave it my own name |
| No totals for spending before 2023 | Added up the parts. Where a total exists, it matches 740 out of 740 times |
| Johannesburg last sent the unpaid accounts form in 2021 | Said so, and compared years only for places that sent all of them |

## How it works

```
web service -> data/raw (one file per table and year) -> clean tables -> answers -> Power BI
```

| Part | What it does |
|---|---|
| `pipeline/fetch.py` | Asks for one table and year at a time, page by page. It tries again when the service is busy, stops if rows are missing, and skips what it already has |
| `sql/1_clean.sql` | One row per municipality and year, under clear names |
| `sql/2_answers.sql` | Days of cash, what happens after each audit result, unpaid accounts over time |
| `pipeline/build.py` | Runs the SQL, checks that the sums add up, and writes the results |

## The Power BI report

[`powerbi/MunicipalMoney.pbip`](powerbi/) has three pages. The houses, water towers and town hall are drawn by DAX measures, with
no custom visuals. On the last page you can type in any municipality.

![Power BI: water towers show days of cash](docs/report-page-2.png)
![Power BI: a town hall for any municipality](docs/report-page-3.png)

## Limits

- The figures are what each municipality sent in. A strange number can be a real problem or a mistake on a form.
- Days of cash is a picture of one day, 30 June. Some of that money may already be promised to projects, and long-term investments
  aren't counted.
- "Spent against the rules" is unauthorised, irregular, or fruitless and wasteful spending. It doesn't mean that money was stolen.

## Run it

Tested with Python 3.13 on Windows and Linux.

```
python -m venv .venv
.venv\Scripts\activate
pip install -r requirements.txt
python pipeline/build.py --snapshot
```

That uses the copy of the data in `data/snapshot`. For the newest figures, run `python pipeline/fetch.py` and then
`python pipeline/build.py`. To open the report, set the `DataFolder` parameter in Power BI to the full path of your
`data\report` folder.
