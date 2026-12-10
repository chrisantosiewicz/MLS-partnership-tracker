-- A reported deal value lives in two places: the note on the deal row in
-- data/partnerships.csv and the numbers in data/rate_card.csv. Each must
-- have the other, with the same source page.
SELECT p.club_id, p.brand_id, p.asset_id, 'note in partnerships, no rate card row' AS problem
FROM stg_partnerships AS p
WHERE p.reported_value_note IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM stg_rate_card AS r
                  WHERE r.scope = 'deal' AND r.club_id = p.club_id
                    AND r.brand_id = p.brand_id AND r.asset_id = p.asset_id
                    AND r.source_url = p.reported_value_source_url)
UNION ALL
SELECT r.club_id, r.brand_id, r.asset_id, 'rate card deal with no partnerships row'
FROM stg_rate_card AS r
WHERE r.scope = 'deal'
  AND NOT EXISTS (SELECT 1 FROM stg_partnerships AS p
                  WHERE p.club_id = r.club_id AND p.brand_id = r.brand_id
                    AND p.asset_id = r.asset_id AND p.reported_value_note IS NOT NULL);
