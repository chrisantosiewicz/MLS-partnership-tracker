-- One status row per club x asset x season.
SELECT club_id, asset_id, season, COUNT(*) AS rows
FROM stg_asset_status
GROUP BY club_id, asset_id, season
HAVING COUNT(*) > 1;
