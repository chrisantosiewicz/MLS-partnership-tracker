-- schema.sql: every table in the warehouse, created empty.
--
-- Layers
--   dim_*   one row per thing (club, brand, category, asset, match)
--   stg_*   the hand-maintained CSV as typed rows, before any business rules
--   fact_*  one row per measurement (article x day)
--   partnership_history and the marts are built later by sql/models/.
--
-- Keys: primary keys are enforced so a duplicate id stops the build with a
-- clear error. Foreign keys are NOT declared; referential checks live in
-- tests/ instead, so a bad row shows up in the test report rather than
-- crashing the load.

CREATE TABLE dim_club (
    club_id            VARCHAR PRIMARY KEY,   -- project code, e.g. 'CHI'
    club_name          VARCHAR NOT NULL,
    short_name         VARCHAR NOT NULL,
    city               VARCHAR NOT NULL,
    state_province     VARCHAR NOT NULL,
    country            VARCHAR NOT NULL,
    conference         VARCHAR NOT NULL,
    wikipedia_article  VARCHAR NOT NULL,      -- title as used by the Pageviews API
    asa_team_name      VARCHAR NOT NULL       -- name used by American Soccer Analysis
);

CREATE TABLE dim_category (
    category_id    VARCHAR PRIMARY KEY,
    category_name  VARCHAR NOT NULL,
    description    VARCHAR
);

CREATE TABLE dim_asset (
    asset_id            VARCHAR PRIMARY KEY,
    asset_name          VARCHAR NOT NULL,
    exclusive_per_club  BOOLEAN NOT NULL,     -- true = only one brand at a time
    description         VARCHAR
);

CREATE TABLE dim_brand (
    brand_id           VARCHAR PRIMARY KEY,   -- slug, e.g. 'carvana'
    brand_name         VARCHAR NOT NULL,
    parent_company     VARCHAR,
    category_id        VARCHAR,               -- checked against dim_category in tests
    wikipedia_article  VARCHAR,               -- null only when no_article_reason says why
    no_article_reason  VARCHAR,
    notes              VARCHAR
);

-- One row = one brand holding one asset (on one kit) at one club for one
-- continuous span. A renewal with the same brand extends end_season on the
-- same row. A new brand on the same asset is a new row.
CREATE TABLE stg_partnerships (
    club_id                      VARCHAR,
    brand_id                     VARCHAR,
    asset_id                     VARCHAR,
    kit_scope                    VARCHAR,     -- 'all', 'primary' or 'secondary' kit
    start_season                 INTEGER,
    start_season_basis           VARCHAR,     -- 'announced' or 'first_observed'
    end_season                   INTEGER,     -- null = still active / no announced end
    start_date                   DATE,        -- optional, when the exact date is known
    end_date                     DATE,
    reported_value_usd_per_year  DECIMAL(14, 2),  -- null = not publicly reported
    reported_value_note          VARCHAR,     -- e.g. 'reported $50M over 10 years'
    reported_value_source_url    VARCHAR,
    source_type                  VARCHAR,     -- 'primary', 'press' or 'roundup'
    source_url                   VARCHAR,
    date_checked                 DATE,
    notes                        VARCHAR,
    sold_by                      VARCHAR      -- 'club' or 'stadium_owner' (an external venue, e.g. an NFL stadium)
);

-- One row = one club x asset x season that NO current deal covers: an asset
-- confirmed unsold, or one we couldn't confirm either way. Sold assets live in
-- stg_partnerships, so a slot is described in exactly one of the two places
-- (tests/test_asset_status_no_conflict.sql, test_asset_inventory_complete.sql).
CREATE TABLE stg_asset_status (
    club_id       VARCHAR,
    asset_id      VARCHAR,
    season        INTEGER,
    status        VARCHAR,     -- 'unsold' (a source says no brand holds it) or 'unknown'
    seller        VARCHAR,     -- 'club' or 'stadium_owner': who could sell it
    source_type   VARCHAR,     -- 'primary', 'press' or 'roundup'
    source_url    VARCHAR,
    date_checked  DATE,
    notes         VARCHAR
);

-- The official-partner roster: every partner a club's own partner page (or,
-- for a few clubs, its partnership news page) names. Wider than
-- stg_partnerships (all partners, not just kit and stadium) but thinner: a
-- logo says the deal is current on date_checked, nothing about start, end or
-- value. One row = one club x roster brand, as read on date_checked.
CREATE TABLE stg_official_partners (
    club_id          VARCHAR,
    partner_name     VARCHAR,     -- as shown on the page (logo alt text cleaned up)
    roster_brand_id  VARCHAR,     -- key into dim_roster_brand
    designation      VARCHAR,     -- the club's own words, e.g. 'Official Pickle'
    page_section     VARCHAR,     -- tier heading on the page, e.g. 'Founding Partners'
    name_confidence  VARCHAR,     -- 'high', or 'low' when the logo text was unclear
    source_type      VARCHAR,     -- 'partner_page' or 'announcement'
    source_url       VARCHAR,
    date_checked     DATE
);

-- One row per brand in the roster, with its category. Kept apart from
-- dim_brand so the daily pageviews job doesn't fetch ~1,000 articles;
-- brand_id links the ~60 that are also kit or stadium sponsors.
CREATE TABLE dim_roster_brand (
    roster_brand_id  VARCHAR PRIMARY KEY,
    brand_name       VARCHAR NOT NULL,
    category_id      VARCHAR,     -- null = not categorised (unclear name)
    brand_id         VARCHAR,     -- dim_brand key when the brand is also there
    parent_company   VARCHAR,
    league_partner   BOOLEAN NOT NULL,  -- on MLS's own league partner list
    notes            VARCHAR
);

-- How complete the roster is for each club.
CREATE TABLE stg_roster_sources (
    club_id          VARCHAR PRIMARY KEY,
    coverage         VARCHAR,     -- 'partner_page', 'announcements' or 'none'
    source_url       VARCHAR,
    date_checked     DATE,
    partners_listed  INTEGER,
    notes            VARCHAR
);

-- Rate card: every public dollar figure for an MLS sponsorship asset
-- (data/rate_card.csv). basis says what kind of number it is:
--   'reported'  a specific deal's value as reported by the press (the club
--               and brand rarely confirm it)
--   'estimate'  an analyst's market estimate (e.g. SponsorUnited), not a deal
-- Never present either as what a club was actually paid.
CREATE TABLE stg_rate_card (
    value_id           VARCHAR PRIMARY KEY,
    asset_id           VARCHAR,
    scope              VARCHAR,     -- 'deal', 'club_tier', 'league_average', 'league_new_deals', 'league_range'
    club_id            VARCHAR,     -- deal rows only
    brand_id           VARCHAR,     -- deal rows only
    tier               VARCHAR,     -- club_tier rows only, e.g. 'SponsorUnited tier 2'
    basis              VARCHAR,     -- 'reported' or 'estimate'
    low_usd_per_year   DECIMAL(14, 2),
    high_usd_per_year  DECIMAL(14, 2),   -- null = open-ended ("more than")
    total_value_usd    DECIMAL(14, 2),   -- deal rows: the reported total
    term_years         INTEGER,
    value_note         VARCHAR,     -- the source's own words
    publisher          VARCHAR,     -- who published the page we read
    cited_source       VARCHAR,     -- who the publisher credits for the number
    source_url         VARCHAR,
    published_date     DATE,
    date_checked       DATE,
    notes              VARCHAR
);

-- Which clubs SponsorUnited names in each back-of-kit price tier.
CREATE TABLE stg_rate_card_tiers (
    tier          VARCHAR,
    club_id       VARCHAR,
    source_url    VARCHAR,
    date_checked  DATE
);

-- One row per club: its home market and stadium (data/markets.csv). Two
-- clubs share a metro in Los Angeles and New York, so join population on
-- census_area, not club_id.
CREATE TABLE dim_market (
    club_id              VARCHAR PRIMARY KEY,
    market_name          VARCHAR NOT NULL,   -- plain-English name, e.g. 'Dallas-Fort Worth'
    country              VARCHAR NOT NULL,
    census_area          VARCHAR NOT NULL,   -- Census metro area or Statistics Canada CMA name
    stadium_name         VARCHAR NOT NULL,
    stadium_capacity     INTEGER,            -- MLS configuration
    capacity_source_url  VARCHAR,
    date_checked         DATE,
    notes                VARCHAR
);

-- One row per metro area, written yearly by python/markets.py
-- (data/raw/market_population.csv). Empty until the first fetch.
CREATE TABLE stg_market_population (
    area_name                    VARCHAR PRIMARY KEY,
    country                      VARCHAR,
    population                   BIGINT,
    reference_date               DATE,        -- July 1 of the estimate year
    source                       VARCHAR,
    source_url                   VARCHAR,
    median_household_income_usd  INTEGER,     -- US only, needs CENSUS_API_KEY
    income_year                  INTEGER,
    income_source_url            VARCHAR,
    fetched_at                   TIMESTAMP
);

-- One row per MLS match from American Soccer Analysis.
CREATE TABLE dim_match (
    match_id        VARCHAR PRIMARY KEY,
    kickoff_utc     TIMESTAMP,
    match_date_utc  DATE,        -- UTC calendar date, same clock as pageviews
    season          INTEGER,
    home_club_id    VARCHAR,     -- null if the ASA team name isn't in dim_club
    away_club_id    VARCHAR,
    home_score      INTEGER,
    away_score      INTEGER,
    status          VARCHAR
);

-- One row per Wikipedia article per UTC day.
CREATE TABLE fact_pageviews_daily (
    article    VARCHAR NOT NULL,
    view_date  DATE NOT NULL,
    views      BIGINT NOT NULL
    -- No primary key on purpose: tests/test_pageviews_no_duplicates.sql
    -- reports duplicate article-days instead of the load crashing.
);
