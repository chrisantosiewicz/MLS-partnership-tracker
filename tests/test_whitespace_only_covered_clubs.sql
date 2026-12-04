-- "No partner" is only knowable where we read the full partner page. A
-- club with announcement-only or no roster coverage must never appear as
-- open, and has_partner must be NULL (unknown) for its missing categories.
SELECT w.club_id, w.category_id, rs.coverage, 'open pair at uncovered club' AS problem
FROM mart_whitespace_opportunities AS w
JOIN stg_roster_sources AS rs USING (club_id)
WHERE rs.coverage <> 'partner_page'
UNION ALL
SELECT p.club_id, p.category_id, p.roster_coverage, 'FALSE at uncovered club'
FROM mart_club_category_presence AS p
WHERE p.has_partner = FALSE AND p.roster_coverage <> 'partner_page';
