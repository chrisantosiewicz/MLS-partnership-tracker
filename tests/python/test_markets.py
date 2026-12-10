"""Unit tests for markets.py. No network: source files are faked as small
tables shaped like the real Census and Statistics Canada downloads."""

import pandas as pd
import pytest

import markets

CENSUS_CSV = (
    "CBSA,MDIV,STCOU,NAME,LSAD,ESTIMATESBASE2020,POPESTIMATE2024,POPESTIMATE2025\n"
    "18140,,,\"Columbus, OH\",Metropolitan Statistical Area,2138926,2225377,2251000\n"
    "18140,,39049,\"Franklin County, OH\",County or equivalent,1323807,1356303,1370000\n"
    "31080,,,\"Los Angeles-Long Beach-Anaheim, CA\",Metropolitan Statistical Area,13200998,12927614,12950000\n"
    "31080,11244,,\"Anaheim-Santa Ana-Irvine, CA\",Metropolitan Division,3186989,3170435,3172000\n"
)


def statcan_table(**overrides):
    rows = [
        # REF_DATE, GEO, Gender, Age group, VALUE
        ("2024", "Toronto (CMA), Ontario", "Total - gender", "All ages", "7106379"),
        ("2025", "Toronto (CMA), Ontario", "Total - gender", "All ages", "7105387"),
        ("2025", "Toronto (CMA), Ontario", "Men+", "All ages", "3500000"),
        ("2025", "Toronto (CMA), Ontario", "Total - gender", "0 to 4 years", "350000"),
        ("2025", "Montréal (CMA), Quebec", "Total - gender", "All ages", "4500000"),
        ("2025", "Montréal (CMA), Quebec part, Quebec", "Total - gender", "All ages", "1"),
    ]
    df = pd.DataFrame(rows, columns=["REF_DATE", "GEO", "Gender", "Age group", "VALUE"])
    return df.rename(columns=overrides)


def test_census_name_strips_metro_suffix():
    assert markets.census_name("Columbus, OH Metro Area") == "Columbus, OH"
    assert markets.census_name("Toronto") == "Toronto"


def test_parse_census_takes_metro_total_not_county_or_division():
    out = markets.parse_census(CENSUS_CSV, ["Columbus, OH Metro Area",
                                            "Los Angeles-Long Beach-Anaheim, CA Metro Area"])
    assert out["population"].tolist() == [2251000, 12950000]
    assert out["area_name"].tolist() == ["Columbus, OH Metro Area",
                                         "Los Angeles-Long Beach-Anaheim, CA Metro Area"]
    assert set(out["reference_date"]) == {"2025-07-01"}


def test_parse_census_fails_loudly_on_unknown_area():
    with pytest.raises(ValueError, match="Columbus, GA"):
        markets.parse_census(CENSUS_CSV, ["Columbus, GA Metro Area"])


def test_parse_statcan_takes_latest_year_total_all_ages():
    out = markets.parse_statcan(statcan_table(), ["Toronto", "Montréal"])
    assert out["population"].tolist() == [7105387, 4500000]
    assert set(out["reference_date"]) == {"2025-07-01"}


def test_parse_statcan_accepts_older_sex_column():
    table = statcan_table(Gender="Sex")
    table["Sex"] = table["Sex"].replace({"Total - gender": "Both sexes"})
    out = markets.parse_statcan(table, ["Toronto"])
    assert out["population"].tolist() == [7105387]


def test_parse_statcan_fails_loudly_on_missing_cma():
    with pytest.raises(ValueError, match="Vancouver"):
        markets.parse_statcan(statcan_table(), ["Vancouver"])


def test_parse_acs_income_drops_missing_codes():
    payload = [
        ["NAME", "B19013_001E", "metropolitan statistical area/micropolitan statistical area"],
        ["Columbus, OH Metro Area", "84000", "18140"],
        ["Tiny, ZZ Micro Area", "-666666666", "99999"],
    ]
    assert markets.parse_acs_income(payload) == {"Columbus, OH": 84000}


def test_add_income_only_for_us_rows_with_a_value():
    pop = pd.DataFrame({"area_name": ["Columbus, OH Metro Area", "Toronto"],
                        "country": ["USA", "Canada"], "population": [1, 2]})
    out = markets.add_income(pop, {"Columbus, OH": 84000}, 2025, "https://x")
    assert out["median_household_income_usd"].tolist() == [84000, pd.NA]
    assert out["income_year"].tolist() == [2025, pd.NA]
    assert out["income_source_url"].iloc[0] == "https://x"
    assert pd.isna(out["income_source_url"].iloc[1])


def test_output_columns_match_raw_file_header():
    import config
    assert markets.OUTPUT_COLUMNS[0] == "area_name"
    assert ",".join(markets.OUTPUT_COLUMNS) + "\n" == config.MARKET_POPULATION_HEADER
