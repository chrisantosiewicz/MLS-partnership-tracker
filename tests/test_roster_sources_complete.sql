-- data/roster_sources.csv has one row per club, an allowed coverage value,
-- a source for every club it claims to cover, and a count that matches the
-- roster rows.
SELECT c.club_id, rs.coverage, rs.partners_listed, COUNT(op.club_id) AS rows_in_roster
FROM dim_club AS c
LEFT JOIN stg_roster_sources    AS rs USING (club_id)
LEFT JOIN stg_official_partners AS op USING (club_id)
GROUP BY c.club_id, rs.coverage, rs.partners_listed, rs.source_url
HAVING rs.coverage IS NULL
    OR rs.coverage NOT IN ('partner_page', 'announcements', 'none')
    OR (rs.coverage <> 'none' AND rs.source_url IS NULL)
    OR COALESCE(rs.partners_listed, 0) <> COUNT(op.club_id);
