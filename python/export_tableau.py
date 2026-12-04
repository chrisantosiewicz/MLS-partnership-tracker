"""Export the sponsorship marts as flat CSV files for Tableau Public (and
anyone who wants the data without running the pipeline).

Usage (from the repo root, after python/build.py):
    python python/export_tableau.py

Writes site/data/*.csv. Quarto copies that folder into the published site
(see `resources` in site/_quarto.yml), so each file has a stable public URL:
    https://chrisantosiewicz.github.io/MLS-partnership-tracker/data/<name>.csv
A Google Sheet pulls those URLs daily (docs/tableau/sync_sheet.gs) and
Tableau Public refreshes from the sheet, so the dashboard stays current
without a paid Tableau licence. Full walkthrough: docs/TABLEAU_GUIDE.md.

Each export is one query with one grain, named and documented in EXPORTS.
Keys (club_id, category_id, asset_id) are kept so Tableau can relate the
files. Every file is checked: a file with no rows or a missing key column
stops the script, so a broken mart never silently empties the dashboard.
"""

import sys
from dataclasses import dataclass

import duckdb

import config

DB_PATH = config.REPO_ROOT / "tracker.duckdb"
OUT_DIR = config.REPO_ROOT / "site" / "data"


@dataclass(frozen=True)
class Export:
    name: str
    grain: str
    keys: tuple[str, ...]
    sql: str


EXPORTS = [
    Export("clubs", "one row per club", ("club_id",), """
        SELECT c.club_id, c.club_name, c.short_name, c.conference, c.city,
               c.state_province, c.country, m.market_name, m.census_area,
               p.population AS metro_population, p.reference_date AS population_date,
               m.stadium_name, m.stadium_capacity,
               rs.coverage AS roster_coverage, rs.partners_listed
        FROM dim_club AS c
        LEFT JOIN dim_market            AS m  USING (club_id)
        LEFT JOIN stg_market_population AS p  ON p.area_name = m.census_area
        LEFT JOIN stg_roster_sources    AS rs USING (club_id)
        ORDER BY c.club_id
    """),
    Export("current_deals", "one row per current tracked deal (club x brand x asset x kit)",
           ("club_id", "brand_id", "asset_id"), """
        SELECT ph.club_id, ph.brand_id, b.brand_name, b.parent_company,
               b.category_id, cat.category_name, ph.asset_id, a.asset_name,
               ph.kit_scope, ph.valid_from, ph.start_season_basis, sp.sold_by,
               ph.source_url, ph.date_checked
        FROM partnership_history AS ph
        JOIN dim_brand    AS b   USING (brand_id)
        JOIN dim_category AS cat USING (category_id)
        JOIN dim_asset    AS a   USING (asset_id)
        LEFT JOIN (SELECT DISTINCT club_id, brand_id, asset_id, kit_scope, sold_by
                   FROM stg_partnerships) AS sp
               USING (club_id, brand_id, asset_id, kit_scope)
        WHERE ph.is_current
        ORDER BY ph.club_id, ph.asset_id
    """),
    Export("asset_inventory", "one row per club x asset", ("club_id", "asset_id"), """
        SELECT club_id, short_name, asset_id, asset_name, status, seller,
               brand_names, category_ids, source_url, date_checked
        FROM mart_asset_inventory
        ORDER BY club_id, asset_id
    """),
    Export("open_inventory", "one row per unsold or unknown club x asset",
           ("club_id", "asset_id"), """
        SELECT club_id, short_name, asset_id, asset_name, status, seller, club_can_sell,
               market_name, population, stadium_capacity, benchmark_label,
               benchmark_low_usd_per_year, benchmark_high_usd_per_year, benchmark_basis,
               benchmark_publisher, benchmark_source_url
        FROM mart_open_inventory
        ORDER BY club_id, asset_id
    """),
    Export("category_presence", "one row per club x category", ("club_id", "category_id"), """
        SELECT club_id, short_name, roster_coverage, category_id, category_name,
               CASE WHEN has_partner THEN 'Has a partner'
                    WHEN NOT has_partner THEN 'No partner found'
                    ELSE 'Unknown (no full partner list)' END AS presence,
               partner_count, partners
        FROM mart_club_category_presence
        ORDER BY club_id, category_id
    """),
    Export("category_penetration", "one row per category", ("category_id",), """
        SELECT category_id, category_name, clubs_covered, clubs_with_partner,
               ROUND(penetration, 3) AS penetration,
               club_partner_rows, distinct_club_brands, multi_club_brands, league_partners
        FROM mart_category_penetration
        ORDER BY penetration DESC
    """),
    Export("whitespace_opportunities", "one row per open club x category",
           ("club_id", "category_id"), """
        SELECT club_id, short_name, category_id, category_name, clubs_with_partner,
               clubs_covered, ROUND(demand, 3) AS demand, market_name, population,
               stadium_capacity, ROUND(market_size, 3) AS market_size, opportunity_score, score_basis, pair_confidence,
               uncategorised_partners, lookalike_brands
        FROM mart_whitespace_opportunities
        ORDER BY opportunity_score DESC
    """),
    Export("rate_card", "one row per published dollar figure", ("value_id", "asset_id"), """
        SELECT value_id, asset_id, asset_name, scope, club_id, brand_name, tier, basis,
               low_usd_per_year, high_usd_per_year, mid_usd_per_year, total_value_usd,
               term_years, value_note, publisher, cited_source, source_url, published_date
        FROM mart_rate_card
        ORDER BY asset_id, low_usd_per_year DESC
    """),
    Export("official_partners", "one row per club x roster partner",
           ("club_id", "roster_brand_id"), """
        SELECT op.club_id, op.roster_brand_id, rb.brand_name, rb.category_id,
               cat.category_name, rb.league_partner, op.designation, op.page_section,
               op.source_url, op.date_checked
        FROM stg_official_partners AS op
        JOIN dim_roster_brand      AS rb USING (roster_brand_id)
        LEFT JOIN dim_category     AS cat USING (category_id)
        ORDER BY op.club_id, rb.brand_name
    """),
]


def export_all(con: duckdb.DuckDBPyConnection, out_dir=OUT_DIR) -> dict[str, int]:
    """Write every export; return {name: rows}. Raises on an empty file or
    a missing key column."""
    out_dir.mkdir(parents=True, exist_ok=True)
    counts = {}
    for e in EXPORTS:
        df = con.execute(e.sql).fetchdf()
        missing = [k for k in e.keys if k not in df.columns]
        if missing:
            raise KeyError(f"{e.name}: key column(s) {missing} missing from the export")
        if df.empty:
            raise ValueError(f"{e.name}: export has no rows; is the mart empty?")
        df.to_csv(out_dir / f"{e.name}.csv", index=False, lineterminator="\n")
        counts[e.name] = len(df)
    return counts


if __name__ == "__main__":
    if not DB_PATH.exists():
        sys.exit("tracker.duckdb not found: run python python/build.py first")
    with duckdb.connect(str(DB_PATH), read_only=True) as connection:
        for name, rows in export_all(connection).items():
            print(f"export site/data/{name}.csv  {rows} rows")
