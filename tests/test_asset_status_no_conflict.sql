-- An asset can't be both covered by a current deal and listed as unsold or
-- unknown in data/asset_status.csv (latest season). Returns the conflicts.
SELECT s.club_id, s.asset_id, s.status, ph.brand_id
FROM stg_asset_status AS s
JOIN partnership_history AS ph
  ON ph.club_id = s.club_id AND ph.asset_id = s.asset_id AND ph.is_current
WHERE s.season = (SELECT MAX(season) FROM stg_asset_status);
