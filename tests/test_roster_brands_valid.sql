-- data/roster_brands.csv: a category, when given, is an allowed one; a
-- brand_id, when given, exists in brands.csv; an uncategorised brand says why.
SELECT rb.roster_brand_id, rb.category_id, rb.brand_id
FROM dim_roster_brand AS rb
LEFT JOIN dim_category AS cat USING (category_id)
LEFT JOIN dim_brand    AS b   ON b.brand_id = rb.brand_id
WHERE (rb.category_id IS NOT NULL AND cat.category_id IS NULL)
   OR (rb.brand_id IS NOT NULL AND b.brand_id IS NULL)
   OR (rb.category_id IS NULL AND rb.notes IS NULL);
