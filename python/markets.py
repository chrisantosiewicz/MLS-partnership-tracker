"""Download metro-area population for every MLS market.

Usage (from the repo root):
    python python/markets.py

Reads the market list from data/markets.csv (column census_area) and writes
data/raw/market_population.csv: one row per distinct metro area (Los Angeles
and New York each hold two clubs, so 28 areas for 30 clubs).

Sources (both public, free, no key):
  - US: Census Bureau, Population Estimates Program, Vintage 2025,
    metropolitan statistical area totals (July 1 estimates).
    https://www.census.gov/data/tables/time-series/demo/popest/2020s-total-metro-and-micro-statistical-areas.html
  - Canada: Statistics Canada, Table 17-10-0148-01, Population estimates,
    July 1, by census metropolitan area, 2021 boundaries.
    https://doi.org/10.25318/1710014801-eng
    Statistics Canada Open Licence: credit "Source: Statistics Canada".

Optional: set CENSUS_API_KEY (free from https://api.census.gov/data/key_signup.html)
to add median household income from the American Community Survey 1-year
estimates (table B19013). Without a key that column stays empty; the rest of
the file is unchanged.

The numbers change once a year (Census in March, Statistics Canada in
January), so .github/workflows/markets.yml runs this yearly and when the
market list changes, not daily.

Fails loudly if a market in data/markets.csv can't be matched to exactly one
row in the source: a silent miss would quietly drop a club from every
market-size ranking.
"""

import csv
import io
import os
import re
import zipfile
from datetime import datetime, timezone

import pandas as pd
import requests

import config

CENSUS_VINTAGE = 2025
CENSUS_URL = (
    "https://www2.census.gov/programs-surveys/popest/datasets/"
    f"2020-{CENSUS_VINTAGE}/metro/totals/cbsa-est{CENSUS_VINTAGE}-alldata.csv"
)
STATCAN_URL = "https://www150.statcan.gc.ca/n1/tbl/csv/17100148-eng.zip"
STATCAN_SOURCE = "https://doi.org/10.25318/1710014801-eng"
ACS_URL = "https://api.census.gov/data/{year}/acs/acs1"

METRO_SUFFIX = " Metro Area"   # how data/markets.csv writes US areas
OUTPUT_COLUMNS = config.MARKET_POPULATION_HEADER.strip().split(",")
TIMEOUT = 120


def load_markets() -> pd.DataFrame:
    """Distinct (census_area, country) pairs from data/markets.csv."""
    markets = pd.read_csv(config.DATA_DIR / "markets.csv", dtype=str)
    return (markets[["census_area", "country"]]
            .drop_duplicates()
            .sort_values("census_area")
            .reset_index(drop=True))


def census_name(area: str) -> str:
    """'Columbus, OH Metro Area' -> 'Columbus, OH' (the Census file's NAME)."""
    return area[: -len(METRO_SUFFIX)] if area.endswith(METRO_SUFFIX) else area


def parse_census(text: str, areas: list[str]) -> pd.DataFrame:
    """Population rows for the given US metro areas from the Census CSV.

    The file mixes metro totals, metropolitan divisions and counties; the
    metro total is the row whose LSAD is 'Metropolitan Statistical Area'.
    """
    df = pd.read_csv(io.StringIO(text), dtype=str)
    pop_col = f"POPESTIMATE{CENSUS_VINTAGE}"
    missing = [c for c in ["NAME", "LSAD", pop_col] if c not in df.columns]
    if missing:
        raise KeyError(f"Census file is missing columns {missing}; "
                       f"columns are {list(df.columns)[:12]}...")
    metros = df[df["LSAD"] == "Metropolitan Statistical Area"]

    rows = []
    for area in areas:
        match = metros[metros["NAME"] == census_name(area)]
        if len(match) != 1:
            raise ValueError(f"{area!r}: expected 1 Census metro row, found {len(match)}. "
                             "Check the name in data/markets.csv against the Census file.")
        rows.append({
            "area_name": area,
            "country": "USA",
            "population": int(match.iloc[0][pop_col]),
            "reference_date": f"{CENSUS_VINTAGE}-07-01",
            "source": f"US Census Bureau, Vintage {CENSUS_VINTAGE} population estimates",
            "source_url": CENSUS_URL,
        })
    return pd.DataFrame(rows)


def parse_statcan(table: pd.DataFrame, areas: list[str]) -> pd.DataFrame:
    """Latest July 1 population for the given Canadian CMAs from table
    17-10-0148-01 (already read into a DataFrame).

    GEO looks like 'Toronto (CMA), Ontario'. The table is split by gender
    and age group; the total is the 'Total' gender row for 'All ages'.
    """
    gender_col = next((c for c in ["Gender", "Sex"] if c in table.columns), None)
    needed = ["REF_DATE", "GEO", "Age group", "VALUE"]
    missing = [c for c in needed if c not in table.columns] + ([] if gender_col else ["Gender"])
    if missing:
        raise KeyError(f"Statistics Canada table is missing columns {missing}; "
                       f"columns are {list(table.columns)}")

    totals = table[(table["Age group"] == "All ages")
                   & table[gender_col].str.startswith(("Total", "Both"))]
    latest = totals["REF_DATE"].astype(str).max()
    totals = totals[totals["REF_DATE"].astype(str) == latest]

    rows = []
    for area in areas:
        # Exactly 'Name (CMA), Province': excludes rows for the part of a
        # CMA in one province, like 'Ottawa - Gatineau (CMA), Ontario part, Ontario'.
        pattern = rf"^{re.escape(area)} \(CMA\), [^,]+$"
        match = totals[totals["GEO"].str.match(pattern)]
        if len(match) != 1:
            raise ValueError(f"{area!r}: expected 1 Statistics Canada CMA row for "
                             f"{latest}, found {len(match)}.")
        rows.append({
            "area_name": area,
            "country": "Canada",
            "population": int(float(match.iloc[0]["VALUE"])),
            "reference_date": f"{latest[:4]}-07-01",
            "source": "Statistics Canada, Table 17-10-0148-01",
            "source_url": STATCAN_SOURCE,
        })
    return pd.DataFrame(rows)


def parse_acs_income(payload: list[list[str]]) -> dict[str, int]:
    """ACS API rows -> {census NAME without ' Metro Area': median income}.

    The API returns a header row then data rows like
    ['Columbus, OH Metro Area', '81234', '18140']. Negative values are
    the API's codes for 'not available' and are dropped.
    """
    header, *data = payload
    name_i, value_i = header.index("NAME"), header.index("B19013_001E")
    out = {}
    for row in data:
        value = row[value_i]
        if value is not None and value.lstrip("-").isdigit() and int(value) > 0:
            out[census_name(row[name_i])] = int(value)
    return out


def fetch_census(session: requests.Session, areas: list[str]) -> pd.DataFrame:
    response = session.get(CENSUS_URL, timeout=TIMEOUT)
    response.raise_for_status()
    # Census files are Latin-1 (e.g. 'Cañon City'), not UTF-8.
    return parse_census(response.content.decode("latin-1"), areas)


def fetch_statcan(session: requests.Session, areas: list[str]) -> pd.DataFrame:
    response = session.get(STATCAN_URL, timeout=TIMEOUT)
    response.raise_for_status()
    with zipfile.ZipFile(io.BytesIO(response.content)) as z:
        data_name = next(n for n in z.namelist()
                         if n.endswith(".csv") and "MetaData" not in n)
        with z.open(data_name) as f:
            table = pd.read_csv(f, dtype=str, encoding="utf-8-sig")
    return parse_statcan(table, areas)


def fetch_income(session: requests.Session, key: str) -> tuple[dict[str, int], int | None, str | None]:
    """Median household income by metro from the newest ACS 1-year release
    that answers. Returns ({}, None, None) if none does."""
    this_year = datetime.now(timezone.utc).year
    for year in range(this_year - 1, this_year - 4, -1):
        url = ACS_URL.format(year=year)
        params = {
            "get": "NAME,B19013_001E",
            "for": "metropolitan statistical area/micropolitan statistical area:*",
            "key": key,
        }
        response = session.get(url, params=params, timeout=TIMEOUT)
        if response.status_code == 200:
            return parse_acs_income(response.json()), year, url
    print("WARN  no ACS 1-year release answered; income left empty")
    return {}, None, None


def add_income(population: pd.DataFrame, income: dict[str, int],
               year: int | None, url: str | None) -> pd.DataFrame:
    out = population.copy()
    values = [income.get(census_name(a)) if c == "USA" else None
              for a, c in zip(out["area_name"], out["country"])]
    out["median_household_income_usd"] = pd.array(values, dtype="Int64")
    has_value = out["median_household_income_usd"].notna()
    out["income_year"] = pd.array([year if v else None for v in has_value], dtype="Int64")
    out["income_source_url"] = [url if v else None for v in has_value]
    return out


def main() -> None:
    markets = load_markets()
    us_areas = markets.loc[markets["country"] == "USA", "census_area"].tolist()
    ca_areas = markets.loc[markets["country"] == "Canada", "census_area"].tolist()

    session = requests.Session()
    session.headers["User-Agent"] = config.USER_AGENT

    population = pd.concat([fetch_census(session, us_areas),
                            fetch_statcan(session, ca_areas)], ignore_index=True)

    key = os.environ.get("CENSUS_API_KEY", "").strip()
    income, year, url = fetch_income(session, key) if key else ({}, None, None)
    out = add_income(population, income, year, url)
    out["fetched_at"] = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    out = out[OUTPUT_COLUMNS].sort_values("area_name")

    config.RAW_DIR.mkdir(parents=True, exist_ok=True)
    out.to_csv(config.MARKET_POPULATION_FILE, index=False,
               lineterminator="\n", quoting=csv.QUOTE_MINIMAL)
    print(f"Wrote {len(out)} areas to {config.MARKET_POPULATION_FILE.relative_to(config.REPO_ROOT)}"
          f" ({out['median_household_income_usd'].notna().sum()} with income)")


if __name__ == "__main__":
    main()
