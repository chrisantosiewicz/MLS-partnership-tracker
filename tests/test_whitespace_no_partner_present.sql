-- An open pair in mart_whitespace_opportunities must really be open: no
-- club-level roster partner and no current kit or stadium deal in that
-- category at that club. Catches a join that silently drops evidence.
SELECT w.club_id, w.category_id, 'roster partner' AS evidence, rb.brand_name
FROM mart_whitespace_opportunities AS w
JOIN stg_official_partners AS op ON op.club_id = w.club_id
JOIN dim_roster_brand      AS rb ON rb.roster_brand_id = op.roster_brand_id
WHERE rb.category_id = w.category_id AND NOT rb.league_partner
UNION ALL
SELECT w.club_id, w.category_id, 'current deal', b.brand_name
FROM mart_whitespace_opportunities AS w
JOIN partnership_history AS ph ON ph.club_id = w.club_id AND ph.is_current
JOIN dim_brand           AS b  ON b.brand_id = ph.brand_id
WHERE b.category_id = w.category_id;
