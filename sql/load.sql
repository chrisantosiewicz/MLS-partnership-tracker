-- load.sql: fill the tables from the files in data/.
--
-- CSVs are read as text (all_varchar) and cast here, so the types are decided
-- in one readable place instead of by DuckDB's type sniffing. TRIM + NULLIF
-- turns empty cells into real NULLs.

INSERT INTO dim_club
SELECT club_id, club_name, short_name, city, state_province, country,
       conference, wikipedia_article, asa_team_name
FROM read_csv('data/clubs.csv', header = true, all_varchar = true);

INSERT INTO dim_category
SELECT category_id, category_name, description
FROM read_csv('data/categories.csv', header = true, all_varchar = true);

INSERT INTO dim_asset
SELECT asset_id, asset_name, CAST(exclusive_per_club AS BOOLEAN), description
FROM read_csv('data/assets.csv', header = true, all_varchar = true);

INSERT INTO dim_brand
SELECT TRIM(brand_id),
       TRIM(brand_name),
       NULLIF(TRIM(parent_company), ''),
       NULLIF(TRIM(category_id), ''),
       NULLIF(TRIM(wikipedia_article), ''),
       NULLIF(TRIM(no_article_reason), ''),
       NULLIF(TRIM(notes), '')
FROM read_csv('data/brands.csv', header = true, all_varchar = true);

INSERT INTO stg_partnerships
SELECT TRIM(club_id),
       TRIM(brand_id),
       TRIM(asset_id),
       COALESCE(NULLIF(TRIM(kit_scope), ''), 'all'),
       CAST(NULLIF(TRIM(start_season), '') AS INTEGER),
       NULLIF(TRIM(start_season_basis), ''),
       CAST(NULLIF(TRIM(end_season), '') AS INTEGER),
       CAST(NULLIF(TRIM(start_date), '') AS DATE),
       CAST(NULLIF(TRIM(end_date), '') AS DATE),
       CAST(NULLIF(TRIM(reported_value_usd_per_year), '') AS DECIMAL(14, 2)),
       NULLIF(TRIM(reported_value_note), ''),
       NULLIF(TRIM(reported_value_source_url), ''),
       NULLIF(TRIM(source_type), ''),
       NULLIF(TRIM(source_url), ''),
       CAST(NULLIF(TRIM(date_checked), '') AS DATE),
       NULLIF(TRIM(notes), ''),
       NULLIF(TRIM(sold_by), '')
FROM read_csv('data/partnerships.csv', header = true, all_varchar = true);

INSERT INTO stg_asset_status
SELECT TRIM(club_id),
       TRIM(asset_id),
       CAST(NULLIF(TRIM(season), '') AS INTEGER),
       NULLIF(TRIM(status), ''),
       NULLIF(TRIM(seller), ''),
       NULLIF(TRIM(source_type), ''),
       NULLIF(TRIM(source_url), ''),
       CAST(NULLIF(TRIM(date_checked), '') AS DATE),
       NULLIF(TRIM(notes), '')
FROM read_csv('data/asset_status.csv', header = true, all_varchar = true);

INSERT INTO stg_official_partners
SELECT TRIM(club_id), TRIM(partner_name), TRIM(roster_brand_id),
       NULLIF(TRIM(designation), ''), NULLIF(TRIM(page_section), ''),
       NULLIF(TRIM(name_confidence), ''), NULLIF(TRIM(source_type), ''),
       NULLIF(TRIM(source_url), ''),
       CAST(NULLIF(TRIM(date_checked), '') AS DATE)
FROM read_csv('data/official_partners.csv', header = true, all_varchar = true);

INSERT INTO dim_roster_brand
SELECT TRIM(roster_brand_id), TRIM(brand_name),
       NULLIF(TRIM(category_id), ''), NULLIF(TRIM(brand_id), ''),
       NULLIF(TRIM(parent_company), ''),
       CAST(TRIM(league_partner) AS BOOLEAN),
       NULLIF(TRIM(notes), '')
FROM read_csv('data/roster_brands.csv', header = true, all_varchar = true);

INSERT INTO stg_roster_sources
SELECT TRIM(club_id), NULLIF(TRIM(coverage), ''), NULLIF(TRIM(source_url), ''),
       CAST(NULLIF(TRIM(date_checked), '') AS DATE),
       CAST(NULLIF(TRIM(partners_listed), '') AS INTEGER),
       NULLIF(TRIM(notes), '')
FROM read_csv('data/roster_sources.csv', header = true, all_varchar = true);

INSERT INTO dim_market
SELECT TRIM(club_id), TRIM(market_name), TRIM(country), TRIM(census_area),
       TRIM(stadium_name),
       CAST(NULLIF(TRIM(stadium_capacity), '') AS INTEGER),
       NULLIF(TRIM(capacity_source_url), ''),
       CAST(NULLIF(TRIM(date_checked), '') AS DATE),
       NULLIF(TRIM(notes), '')
FROM read_csv('data/markets.csv', header = true, all_varchar = true);

INSERT INTO stg_rate_card
SELECT TRIM(value_id), TRIM(asset_id), TRIM(scope),
       NULLIF(TRIM(club_id), ''), NULLIF(TRIM(brand_id), ''), NULLIF(TRIM(tier), ''),
       TRIM(basis),
       CAST(NULLIF(TRIM(low_usd_per_year), '') AS DECIMAL(14, 2)),
       CAST(NULLIF(TRIM(high_usd_per_year), '') AS DECIMAL(14, 2)),
       CAST(NULLIF(TRIM(total_value_usd), '') AS DECIMAL(14, 2)),
       CAST(NULLIF(TRIM(term_years), '') AS INTEGER),
       NULLIF(TRIM(value_note), ''), NULLIF(TRIM(publisher), ''),
       NULLIF(TRIM(cited_source), ''), NULLIF(TRIM(source_url), ''),
       CAST(NULLIF(TRIM(published_date), '') AS DATE),
       CAST(NULLIF(TRIM(date_checked), '') AS DATE),
       NULLIF(TRIM(notes), '')
FROM read_csv('data/rate_card.csv', header = true, all_varchar = true);

INSERT INTO stg_rate_card_tiers
SELECT TRIM(tier), TRIM(club_id), NULLIF(TRIM(source_url), ''),
       CAST(NULLIF(TRIM(date_checked), '') AS DATE)
FROM read_csv('data/rate_card_tiers.csv', header = true, all_varchar = true);

-- Raw files written by the Python ingestion scripts.
INSERT INTO stg_market_population
SELECT area_name, country,
       CAST(NULLIF(population, '') AS BIGINT),
       CAST(NULLIF(reference_date, '') AS DATE),
       source, source_url,
       CAST(NULLIF(median_household_income_usd, '') AS INTEGER),
       CAST(NULLIF(income_year, '') AS INTEGER),
       NULLIF(income_source_url, ''),
       CAST(NULLIF(fetched_at, '') AS TIMESTAMP)
FROM read_csv('data/raw/market_population.csv', header = true, all_varchar = true);

INSERT INTO fact_pageviews_daily
SELECT article, view_date, views
FROM read_parquet('data/raw/pageviews.parquet');

-- Map ASA team names to our club ids. A LEFT JOIN keeps the match even when a
-- name doesn't map, so tests/test_matches_map_to_clubs.sql can report it.
INSERT INTO dim_match
SELECT m.game_id,
       m.kickoff_utc,
       CAST(m.kickoff_utc AS DATE),
       m.season,
       home.club_id,
       away.club_id,
       m.home_score,
       m.away_score,
       m.status
FROM read_parquet('data/raw/matches.parquet') AS m
LEFT JOIN dim_club AS home ON home.asa_team_name = m.home_team_name
LEFT JOIN dim_club AS away ON away.asa_team_name = m.away_team_name;
