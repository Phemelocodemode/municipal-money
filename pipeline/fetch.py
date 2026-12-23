"""Get the numbers from National Treasury's Municipal Money service (municipaldata.treasury.gov.za). It is public and needs no key.

Each request is one table and one year. A year that is already in data/raw is not asked for again, unless you say --fresh.
"""
import gzip
import json
import sys
import time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import requests

ROOT = Path(__file__).resolve().parent.parent
RAW = ROOT / "data" / "raw"
API = "https://municipaldata.treasury.gov.za/api/cubes"
YEARS = range(2020, 2026)                                    # 2025 is the year to June 2025. 2019 is too thin to use
AUDITED = "amount_type.code:AUDA|period_length.length:year"
session = requests.Session()
session.headers["User-Agent"] = "data-pipeline/1.0"


def pull(job):
    name, url, params = job
    out = RAW / f"{name}.json.gz"
    if out.exists() and "--fresh" not in sys.argv:
        return f"{name}: already here"
    rows, page = [], 1
    while True:
        for wait in (2, 6, 15, None):                        # try again when the service is busy
            try:
                r = session.get(url, params={**params, "page": page, "pagesize": 10_000}, timeout=90)
                if r.status_code < 500:
                    break
            except requests.RequestException as e:
                r = e
            if wait is None:
                raise SystemExit(f"{name}: the service didn't answer ({r})")
            time.sleep(wait)
        r.raise_for_status()
        body = r.json()
        new = body.get("cells", body.get("data"))
        rows += new
        total = body.get("total_cell_count", body.get("total_fact_count"))
        if len(rows) >= total or not new:
            break
        page += 1
    if len(rows) != total:
        raise SystemExit(f"{name}: got {len(rows)} of {total} rows")
    out.write_bytes(gzip.compress(json.dumps(rows).encode(), mtime=0))
    return f"{name}: {len(rows):,} rows"


def main():
    RAW.mkdir(parents=True, exist_ok=True)
    jobs = [("municipalities", f"{API}/municipalities/facts", {}),
            ("audits", f"{API}/audit_opinions/facts", {}),
            ("against_the_rules", f"{API}/uifwexp/facts", {})]
    for y in YEARS:
        for table, cube in (("income", "incexp_v2"), ("cashflow", "cflow_v2"), ("balance", "financial_position_v2")):
            jobs.append((f"{table}_{y}", f"{API}/{cube}/aggregate", {"drilldown": "demarcation.code|item.code|item.label", "cut": f"financial_year_end.year:{y}|{AUDITED}"}))
        jobs.append((f"owed_{y}", f"{API}/aged_debtor_v2/aggregate", {"drilldown": "demarcation.code|item.code|item.label", "cut": f"financial_year_end.year:{y}|{AUDITED}"}))
    with ThreadPoolExecutor(3) as pool:                      # three at a time, to be polite
        for line in pool.map(pull, jobs):
            print(line, flush=True)


if __name__ == "__main__":
    main()
