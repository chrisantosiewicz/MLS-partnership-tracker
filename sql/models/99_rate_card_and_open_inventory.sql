-- Rate card and open inventory: "what is an unsold asset at this club
-- plausibly worth, and what is that number based on?"
--
-- Every dollar figure here comes from data/rate_card.csv and carries its
-- basis ('reported' deal value or analyst 'estimate') and source. None is
-- what a club was paid or will be paid; the page must say so.

-- 1. mart_rate_card. Grain: one row per published figure.
CREATE TABLE mart_rate_card AS
SELECT
    r.value_id,
    r.asset_id,
    a.asset_name,
    r.scope,
    r.club_id,
    c.short_name                                       AS club_short_name,
    b.brand_name,
    r.tier,
    r.basis,
    r.low_usd_per_year,
    r.high_usd_per_year,
    -- A single figure for sorting and charts: the midpoint of a range, or
    -- the figure itself. Open-ended ("more than $X") rows have no midpoint.
    CASE WHEN r.high_usd_per_year IS NULL THEN NULL
         ELSE (r.low_usd_per_year + r.high_usd_per_year) / 2 END  AS mid_usd_per_year,
    r.total_value_usd,
    r.term_years,
    r.value_note,
    r.publisher,
    r.cited_source,
    r.source_url,
    r.published_date,
    r.date_checked,
    r.notes
FROM stg_rate_card AS r
JOIN dim_asset      AS a USING (asset_id)
LEFT JOIN dim_club  AS c USING (club_id)
LEFT JOIN dim_brand AS b USING (brand_id);

-- 2. mart_open_inventory. Grain: one row per club x asset that no current
-- deal covers (status 'unsold' or 'unknown' in mart_asset_inventory).
--
-- club_can_sell: FALSE when the asset belongs to an outside venue owner
-- (e.g. Soldier Field); those rows stay in the table so the page can say why
-- they aren't a club opportunity, but they get no benchmark.
--
-- Benchmark, first match wins:
--   back_of_kit    the club's SponsorUnited tier if it is named in one,
--                  else the tiers 3-5 range ("remaining 21 clubs")
--   sleeve         SponsorUnited's league-average estimate
--   front_of_kit   SponsorUnited's league-average estimate
--   stadium_naming the range of reported per-year values of MLS stadium
--                  deals in the rate card (lowest to highest)
CREATE TABLE mart_open_inventory AS
WITH open_slots AS (
    SELECT i.club_id, i.short_name, i.asset_id, i.asset_name, i.status,
           i.seller, i.source_url AS status_source_url, i.status_notes
    FROM mart_asset_inventory AS i
    WHERE i.status IN ('unsold', 'unknown')
),
club_tier AS (               -- one row per club named in a tier
    SELECT t.club_id, r.asset_id, r.tier AS benchmark_label,
           r.low_usd_per_year, r.high_usd_per_year, r.basis,
           r.publisher, r.source_url
    FROM stg_rate_card_tiers AS t
    JOIN stg_rate_card       AS r ON r.tier = t.tier
),
asset_default AS (           -- one row per asset
    SELECT asset_id,
           COALESCE(tier, 'League average') AS benchmark_label,
           low_usd_per_year, high_usd_per_year, basis, publisher, source_url
    FROM stg_rate_card
    WHERE (asset_id = 'back_of_kit' AND tier = 'SponsorUnited tiers 3-5')
       OR (asset_id IN ('sleeve', 'front_of_kit') AND scope = 'league_average')
    UNION ALL
    SELECT 'stadium_naming',
           'Reported MLS stadium deals (' || COUNT(*) || ')',
           MIN(low_usd_per_year), MAX(high_usd_per_year), 'reported',
           STRING_AGG(DISTINCT publisher, ', '),
           -- Several deals: point to the first; mart_rate_card lists them all.
           MIN(source_url)
    FROM stg_rate_card
    WHERE asset_id = 'stadium_naming' AND scope = 'deal'
)
SELECT
    o.club_id,
    o.short_name,
    o.asset_id,
    o.asset_name,
    o.status,
    o.seller,
    COALESCE(o.seller, 'club') = 'club'                           AS club_can_sell,
    m.market_name,
    p.population,
    m.stadium_capacity,
    CASE WHEN COALESCE(o.seller, 'club') = 'club'
         THEN COALESCE(ct.benchmark_label, d.benchmark_label) END  AS benchmark_label,
    CASE WHEN COALESCE(o.seller, 'club') = 'club'
         THEN COALESCE(ct.low_usd_per_year, d.low_usd_per_year) END   AS benchmark_low_usd_per_year,
    CASE WHEN COALESCE(o.seller, 'club') = 'club'
         THEN COALESCE(ct.high_usd_per_year, d.high_usd_per_year) END AS benchmark_high_usd_per_year,
    CASE WHEN COALESCE(o.seller, 'club') = 'club'
         THEN COALESCE(ct.basis, d.basis) END                      AS benchmark_basis,
    CASE WHEN COALESCE(o.seller, 'club') = 'club'
         THEN COALESCE(ct.publisher, d.publisher) END              AS benchmark_publisher,
    CASE WHEN COALESCE(o.seller, 'club') = 'club'
         THEN COALESCE(ct.source_url, d.source_url) END            AS benchmark_source_url,
    o.status_source_url,
    o.status_notes
FROM open_slots AS o
LEFT JOIN dim_market            AS m  USING (club_id)
LEFT JOIN stg_market_population AS p  ON p.area_name = m.census_area
LEFT JOIN club_tier             AS ct ON ct.club_id = o.club_id AND ct.asset_id = o.asset_id
LEFT JOIN asset_default         AS d  ON d.asset_id = o.asset_id;
