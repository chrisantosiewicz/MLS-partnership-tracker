-- Every club x asset has a deal or a status row: no slot is silently missing.
-- A slot nobody has researched should be in data/asset_status.csv as
-- 'unknown' with the search that came up empty, not absent.
SELECT club_id, asset_id
FROM mart_asset_inventory
WHERE source_url IS NULL;
