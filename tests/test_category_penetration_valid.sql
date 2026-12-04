-- Penetration is a share of covered clubs: between 0 and 1, with the
-- numerator never above the denominator, and the denominator equal to the
-- number of clubs with full partner-page coverage. Also one row per
-- club x category in the presence mart.
SELECT category_id, clubs_with_partner, clubs_covered, penetration, 'bad share' AS problem
FROM mart_category_penetration
WHERE penetration NOT BETWEEN 0 AND 1
   OR clubs_with_partner > clubs_covered
   OR clubs_covered <> (SELECT COUNT(*) FROM stg_roster_sources WHERE coverage = 'partner_page')
UNION ALL
SELECT category_id, NULL, COUNT(*), NULL, 'presence rows <> clubs'
FROM mart_club_category_presence
GROUP BY category_id
HAVING COUNT(*) <> (SELECT COUNT(*) FROM dim_club);
