-- Every open asset a club can sell gets a benchmark with a source, and no
-- asset owned by an outside venue gets one (it isn't the club's to price).
SELECT club_id, asset_id, seller, benchmark_label
FROM mart_open_inventory
WHERE (club_can_sell AND (benchmark_low_usd_per_year IS NULL OR benchmark_source_url IS NULL))
   OR (NOT club_can_sell AND benchmark_low_usd_per_year IS NOT NULL);
