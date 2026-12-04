-- Warns when data/asset_status.csv hasn't been reviewed for the current
-- season yet (e.g. after New Year). The mart still builds from the latest
-- season on file; this is a reminder to re-check the open slots.
SELECT MAX(season) AS latest_status_season,
       YEAR(CURRENT_DATE) AS current_year
FROM stg_asset_status
HAVING MAX(season) < YEAR(CURRENT_DATE);
