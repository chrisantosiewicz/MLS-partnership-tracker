-- Every figure in data/rate_card.csv says what kind of number it is and
-- where it came from, and its numbers hang together.
SELECT value_id, 'bad basis or scope' AS problem
FROM stg_rate_card
WHERE basis NOT IN ('reported', 'estimate')
   OR scope NOT IN ('deal', 'club_tier', 'league_average', 'league_new_deals', 'league_range')
UNION ALL
SELECT value_id, 'missing source, note or check date'
FROM stg_rate_card
WHERE source_url IS NULL OR value_note IS NULL OR publisher IS NULL OR date_checked IS NULL
UNION ALL
SELECT value_id, 'low missing, not positive, or above high'
FROM stg_rate_card
WHERE low_usd_per_year IS NULL OR low_usd_per_year <= 0
   OR high_usd_per_year < low_usd_per_year
UNION ALL
SELECT r.value_id, 'unknown asset'
FROM stg_rate_card AS r ANTI JOIN dim_asset AS a USING (asset_id)
UNION ALL
-- A deal row names its club and brand, is 'reported', and its per-year
-- value is the total over the term (within 1%, for rounding).
SELECT value_id, 'deal row incomplete or per-year <> total / term'
FROM stg_rate_card
WHERE scope = 'deal'
  AND (club_id IS NULL OR brand_id IS NULL OR basis <> 'reported'
       OR total_value_usd IS NULL OR term_years IS NULL
       OR ABS(low_usd_per_year - total_value_usd / term_years) > 0.01 * low_usd_per_year)
UNION ALL
SELECT value_id, 'club_tier row without a tier'
FROM stg_rate_card
WHERE scope = 'club_tier' AND tier IS NULL;
