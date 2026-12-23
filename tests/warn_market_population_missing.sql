-- Warns for each market area with no population row: python/markets.py
-- hasn't run since the area was added (or changed name). Market-size
-- columns in the whitespace ranking are empty for these clubs until it does.
SELECT m.club_id, m.census_area
FROM dim_market AS m
LEFT JOIN stg_market_population AS p ON p.area_name = m.census_area
WHERE p.population IS NULL;
