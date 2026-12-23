-- data/asset_status.csv: coded columns use allowed values, keys exist, and
-- every row has a source and a check date. Returns the bad rows.
SELECT s.*
FROM stg_asset_status AS s
LEFT JOIN dim_club  AS c USING (club_id)
LEFT JOIN dim_asset AS a USING (asset_id)
WHERE c.club_id IS NULL
   OR a.asset_id IS NULL
   OR s.season IS NULL
   OR s.status IS NULL OR s.status NOT IN ('unsold', 'unknown')
   OR s.seller IS NULL OR s.seller NOT IN ('club', 'stadium_owner')
   OR s.source_type IS NULL OR s.source_type NOT IN ('primary', 'press', 'roundup')
   OR s.source_url IS NULL
   OR s.date_checked IS NULL OR s.date_checked > CURRENT_DATE;
