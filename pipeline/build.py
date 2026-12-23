"""Turn the answers of the service into tables, check them, and write analysis/results.md. Uses data/raw if it is there, else the copy in data/snapshot."""
import sys
from pathlib import Path

import duckdb

ROOT = Path(__file__).resolve().parent.parent
RAW, COPY, OUT = ROOT / "data" / "raw", ROOT / "data" / "snapshot", ROOT / "data" / "report"
src = COPY if "--snapshot" in sys.argv or not RAW.exists() else RAW
con = duckdb.connect()
con.sql(f"create macro raw(f) as table from read_json('{src.as_posix()}/' || f || '.json.gz', filename = true, union_by_name = true)")
con.sql(r"create macro year_of(f) as regexp_extract(f, '_(\d{4})', 1)::int")
for f in sorted((ROOT / "sql").glob("*.sql")):
    con.sql(f.read_text(encoding="utf-8"))
one = lambda sql: con.sql(sql).fetchall()[0]
bad = 0


def check(name, ok, note=""):
    global bad
    bad += not ok
    print(("ok    " if ok else "FAIL  ") + name + (f" ({note})" if note else ""))


n = one("select count(*), count(distinct (code, year)), count(*) filter (result is null) from audits")
check("one audit result for each municipality and year, and every result is known", n[0] == n[1] and n[2] == 0, f"{n[0]:,}")
check("every municipality in the figures is on the list of places", one("select count(*) from (select code from audits union select code from spending union select code from bank union select code from owed) where code not in (select code from places)")[0] == 0)
n = one("select count(*) filter (abs(added_up - their_total) <= .005 * abs(their_total)), count(their_total) from spending")
check("our spending adds up to their total, where they give one", n[0] == n[1], f"{n[0]} of {n[1]}")
n = one("""select count(*) filter (abs(a - b) <= .01 * abs(b)), count(*) from (select sum(o.owed) as a, max(t.total) as b from owed o join (select "demarcation.code" as code, year_of(filename) as year, sum("total_amount.sum") as total from raw('owed_*') where "item.code" = '2600' group by all) t using (code, year) where t.total <> 0 group by code, year)""")
check("money owed adds up to the customer total", n[0] == n[1], f"{n[0]} of {n[1]}")
n = one("select count(*) filter (year = 2025), count(*) from money")
check("at least 230 municipalities in every year with figures", one("select min(n) from (select count(*) n from money group by year)")[0] >= 230, f"{n[0]} in 2025")
n = one("select count(*) filter (abs(b.cash - f.cash) <= .01 * abs(b.cash)), count(*) from bank b join cash_form f using (code, year) where year = 2025")
print(f"note  the cash flow form agrees with the balance sheet for {n[0]} of {n[1]} municipalities in 2025, so it isn't used")

OUT.mkdir(parents=True, exist_ok=True)
for t in ("towns", "houses", "next_year", "money", "owed_by_year", "owed", "hall", "trend", "flags"):
    con.sql(f"copy (from {t} order by all) to '{(OUT / t).as_posix()}.parquet' (format parquet)")
lines = ["# Results", "", "Written by `pipeline/build.py` from `analysis/queries.sql`. Years end in June: 2025 is July 2024 to June 2025.", ""]
for part in (ROOT / "analysis" / "queries.sql").read_text(encoding="utf-8").split(";\n"):
    if part.strip():
        head, sql = part.strip().split("\n", 1)
        title, *cols = [x.strip() for x in head.removeprefix("--").split("|")]
        lines += [f"## {title}", "", "| " + " | ".join(cols) + " |", "|" + "---|" * len(cols), *("| " + " | ".join("-" if v is None else str(v) for v in r) + " |" for r in con.sql(sql).fetchall()), ""]
(ROOT / "analysis" / "results.md").write_text("\n".join(lines), encoding="utf-8", newline="\n")
print("results: analysis/results.md written")
sys.exit(bad > 0)
