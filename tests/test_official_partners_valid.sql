-- data/official_partners.csv: keys exist, coded columns use allowed values,
-- every row has a source and a check date, one row per club x brand.
SELECT op.club_id, op.roster_brand_id, op.partner_name
FROM stg_official_partners AS op
LEFT JOIN dim_club         AS c USING (club_id)
LEFT JOIN dim_roster_brand AS rb USING (roster_brand_id)
WHERE c.club_id IS NULL
   OR rb.roster_brand_id IS NULL
   OR op.name_confidence NOT IN ('high', 'low')
   OR op.source_type NOT IN ('partner_page', 'announcement')
   OR op.source_url IS NULL
   OR op.date_checked IS NULL OR op.date_checked > CURRENT_DATE
UNION ALL
SELECT club_id, roster_brand_id, 'duplicate'
FROM stg_official_partners
GROUP BY club_id, roster_brand_id
HAVING COUNT(*) > 1;
