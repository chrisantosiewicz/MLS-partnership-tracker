-- data/markets.csv has exactly one row per club, with a stadium capacity in
-- a plausible MLS range and a source for it, and a known country.
SELECT c.club_id, m.census_area, m.country, m.stadium_capacity, m.capacity_source_url
FROM dim_club AS c
LEFT JOIN dim_market AS m USING (club_id)
WHERE m.club_id IS NULL
   OR m.country NOT IN ('USA', 'Canada')
   OR m.country <> c.country
   OR m.stadium_capacity NOT BETWEEN 15000 AND 80000
   OR m.capacity_source_url IS NULL
UNION ALL
-- ...and no market row for a club that isn't in clubs.csv.
SELECT m.club_id, m.census_area, m.country, m.stadium_capacity, m.capacity_source_url
FROM dim_market AS m
ANTI JOIN dim_club AS c USING (club_id);
