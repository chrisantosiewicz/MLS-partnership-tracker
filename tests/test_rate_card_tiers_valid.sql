-- Each club is in at most one tier, the club exists, and the tier has a
-- price row in the rate card.
SELECT t.club_id, t.tier, 'unknown club or tier' AS problem
FROM stg_rate_card_tiers AS t
WHERE t.club_id NOT IN (SELECT club_id FROM dim_club)
   OR t.tier NOT IN (SELECT tier FROM stg_rate_card WHERE tier IS NOT NULL)
UNION ALL
SELECT club_id, STRING_AGG(tier, ', '), 'club in more than one tier'
FROM stg_rate_card_tiers
GROUP BY club_id
HAVING COUNT(*) > 1;
