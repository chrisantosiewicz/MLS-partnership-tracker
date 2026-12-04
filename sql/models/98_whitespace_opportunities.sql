-- mart_whitespace_opportunities: "which club should a brand in category X
-- call first?" and, the other way round, "which categories should club Y
-- sell next?"
--
-- Grain: one row per club x category where the club has NO club-level
-- partner in the category (mart_club_category_presence.has_partner = FALSE,
-- so only clubs whose full partner page we read) and at least 3 other
-- covered clubs do. Fewer than 3 is too thin to call "proven demand".
--
-- Two inputs, kept as separate columns so a reader can re-sort by either:
--   demand       = penetration of the category across covered clubs
--                  (0.9 = 9 in 10 clubs we read sell it)
--   market_size  = PERCENT_RANK of the club's metro population among the
--                  30 clubs (1.0 = largest metro). NULL until markets.py
--                  has run for the area.
-- opportunity_score = round(100 * (0.6 * demand + 0.4 * market_size)).
-- The weights are a judgment call, not a model: demand gets more weight
-- because it is observed for this exact category, while population is a
-- coarse proxy for how much a sponsor could reach. Without population the
-- score falls back to demand alone, and score_basis says so.
--
-- uncategorised_partners: the club's roster partners we couldn't assign a
-- category (unclear logo text, unknown local business). Any of them could
-- be in this category, so an open pair at a club with some is "check these
-- names first", not a confirmed gap; pair_confidence says which.
--
-- lookalike_brands: club-level brands in the category at 2+ other clubs,
-- the proven MLS buyers to call first. None are claimed to be in talks.

CREATE TABLE mart_whitespace_opportunities AS
WITH market AS (             -- one row per club
    SELECT m.club_id, m.market_name, m.census_area, m.stadium_capacity,
           p.population, p.median_household_income_usd
    FROM dim_market AS m
    LEFT JOIN stg_market_population AS p ON p.area_name = m.census_area
),
market_ranked AS (           -- rank only clubs with a population, so a missing one isn't ranked smallest
    SELECT club_id, PERCENT_RANK() OVER (ORDER BY population) AS market_size
    FROM market
    WHERE population IS NOT NULL
),
brand_reach AS (             -- one row per category x club-level brand, with its clubs
    SELECT rb.category_id, rb.brand_name,
           LIST(DISTINCT op.club_id)    AS club_ids,
           COUNT(DISTINCT op.club_id)   AS n_clubs
    FROM stg_official_partners AS op
    JOIN dim_roster_brand      AS rb USING (roster_brand_id)
    WHERE NOT rb.league_partner AND rb.category_id IS NOT NULL
    GROUP BY rb.category_id, rb.brand_name
),
uncategorised AS (           -- one row per club with uncategorised roster partners
    SELECT op.club_id,
           COUNT(*)                                             AS n,
           STRING_AGG(rb.brand_name, ', ' ORDER BY rb.brand_name) AS names
    FROM stg_official_partners AS op
    JOIN dim_roster_brand      AS rb USING (roster_brand_id)
    WHERE rb.category_id IS NULL
    GROUP BY op.club_id
),
open_pairs AS (
    SELECT p.club_id, p.short_name, p.category_id, p.category_name,
           cp.clubs_with_partner, cp.clubs_covered, cp.penetration AS demand
    FROM mart_club_category_presence AS p
    JOIN mart_category_penetration   AS cp USING (category_id)
    WHERE p.has_partner = FALSE
      AND cp.clubs_with_partner >= 3
)
SELECT
    o.club_id,
    o.short_name,
    o.category_id,
    o.category_name,
    o.clubs_with_partner,
    o.clubs_covered,
    o.demand,
    m.market_name,
    m.population,
    m.median_household_income_usd,
    m.stadium_capacity,
    mr.market_size,
    CAST(ROUND(100 * CASE WHEN mr.market_size IS NULL THEN o.demand
                          ELSE 0.6 * o.demand + 0.4 * mr.market_size END) AS INTEGER)
                                                     AS opportunity_score,
    CASE WHEN mr.market_size IS NULL THEN 'demand only'
         ELSE 'demand and market size' END           AS score_basis,
    COALESCE(u.n, 0)                                 AS uncategorised_partners,
    u.names                                          AS uncategorised_partner_names,
    CASE WHEN COALESCE(u.n, 0) = 0 THEN 'no unclear partners'
         ELSE 'check unclear partners first' END     AS pair_confidence,
    (SELECT STRING_AGG(b.brand_name || ' (' || b.n_clubs || ' clubs)', '; '
                       ORDER BY b.n_clubs DESC, b.brand_name)
     FROM brand_reach AS b
     WHERE b.category_id = o.category_id
       AND b.n_clubs >= 2
       AND NOT list_contains(b.club_ids, o.club_id))  AS lookalike_brands
FROM open_pairs AS o
LEFT JOIN market        AS m  USING (club_id)
LEFT JOIN market_ranked AS mr USING (club_id)
LEFT JOIN uncategorised AS u  USING (club_id);
