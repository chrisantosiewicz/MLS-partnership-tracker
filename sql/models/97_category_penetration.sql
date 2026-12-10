-- Category penetration: which sponsor categories each club has ANY partner
-- in, using the full official-partner roster, not just kit and stadium deals.
--
-- Rules (docs/DECISIONS.md, 2026-12-04):
--   1. Club-level partners only. A league partner (dim_roster_brand.
--      league_partner, e.g. Audi, Coca-Cola) appears on many club pages
--      because MLS sold it centrally; counting it would make the category
--      look "taken" at a club that never sold it.
--   2. A current kit or stadium deal always counts, league partner or not:
--      the club sold that asset itself.
--   3. "No partner" is only knowable where we read the club's full partner
--      page (stg_roster_sources.coverage = 'partner_page'). Elsewhere a
--      missing category is unknown, so has_partner is NULL, not FALSE.
--   4. Uncategorised roster brands (category_id NULL) and the 'other'
--      category are left out: they can't support a category claim.
-- "Has a partner" is not exclusivity: many categories (food, alcohol)
-- carry several partners per club. FALSE means "no partner found", which
-- is the strongest whitespace signal this data can give.

-- 1. Grain: one row per club x category (30 clubs x 20 categories).
CREATE TABLE mart_club_category_presence AS
WITH roster_evidence AS (    -- one row per club x category x brand, club-level only
    SELECT op.club_id, rb.category_id, rb.brand_name
    FROM stg_official_partners AS op
    JOIN dim_roster_brand      AS rb USING (roster_brand_id)
    WHERE NOT rb.league_partner
      AND rb.category_id IS NOT NULL
),
deal_evidence AS (           -- one row per club x category x brand with a current tracked deal
    SELECT ph.club_id, b.category_id, b.brand_name
    FROM partnership_history AS ph
    JOIN dim_brand AS b USING (brand_id)
    WHERE ph.is_current
),
evidence AS (                -- one row per club x category x brand; UNION drops duplicates
    SELECT club_id, category_id, brand_name FROM roster_evidence
    UNION
    SELECT club_id, category_id, brand_name FROM deal_evidence
),
by_pair AS (                 -- one row per club x category with any evidence
    SELECT club_id, category_id,
           COUNT(*)                                          AS partner_count,
           STRING_AGG(brand_name, ', ' ORDER BY brand_name)  AS partners
    FROM evidence
    GROUP BY club_id, category_id
)
SELECT
    c.club_id,
    c.short_name,
    rs.coverage                                     AS roster_coverage,
    cat.category_id,
    cat.category_name,
    CASE WHEN bp.club_id IS NOT NULL THEN TRUE
         WHEN rs.coverage = 'partner_page' THEN FALSE
         ELSE NULL END                              AS has_partner,
    COALESCE(bp.partner_count, 0)                   AS partner_count,
    bp.partners
FROM dim_club AS c
CROSS JOIN dim_category AS cat
LEFT JOIN stg_roster_sources AS rs USING (club_id)
LEFT JOIN by_pair            AS bp ON bp.club_id = c.club_id AND bp.category_id = cat.category_id
WHERE cat.category_id <> 'other';

-- 2. Grain: one row per category.
-- penetration = share of the clubs whose full partner page we read that
-- have at least one club-level partner in the category. Low penetration is
-- a league-wide opening for a brand in that category; high penetration is
-- proven demand, which makes the clubs WITHOUT one the targets (step 98).
CREATE TABLE mart_category_penetration AS
WITH covered AS (
    SELECT club_id FROM stg_roster_sources WHERE coverage = 'partner_page'
),
presence AS (
    SELECT p.category_id, p.category_name,
           COUNT(*)                                    AS clubs_covered,
           COUNT(*) FILTER (WHERE p.has_partner)       AS clubs_with_partner,
           SUM(p.partner_count)                        AS club_partner_rows
    FROM mart_club_category_presence AS p
    JOIN covered USING (club_id)
    GROUP BY p.category_id, p.category_name
),
brand_reach AS (             -- club-level brands in the category, with how many clubs (all 30)
    SELECT rb.category_id, rb.brand_name, COUNT(DISTINCT op.club_id) AS n_clubs
    FROM stg_official_partners AS op
    JOIN dim_roster_brand      AS rb USING (roster_brand_id)
    WHERE NOT rb.league_partner AND rb.category_id IS NOT NULL
    GROUP BY rb.category_id, rb.brand_name
),
league AS (                  -- league-level partners in the category (context: a league
                             -- deal can limit what a club may sell in that category)
    SELECT category_id, STRING_AGG(brand_name, ', ' ORDER BY brand_name) AS league_partners
    FROM dim_roster_brand
    WHERE league_partner AND category_id IS NOT NULL
    GROUP BY category_id
)
SELECT
    pr.category_id,
    pr.category_name,
    pr.clubs_covered,
    pr.clubs_with_partner,
    pr.clubs_with_partner / pr.clubs_covered                      AS penetration,
    pr.club_partner_rows,
    (SELECT COUNT(*) FROM brand_reach AS b
     WHERE b.category_id = pr.category_id)                        AS distinct_club_brands,
    (SELECT STRING_AGG(b.brand_name || ' (' || b.n_clubs || ')', ', '
                       ORDER BY b.n_clubs DESC, b.brand_name)
     FROM brand_reach AS b
     WHERE b.category_id = pr.category_id AND b.n_clubs >= 2)     AS multi_club_brands,
    l.league_partners
FROM presence AS pr
LEFT JOIN league AS l USING (category_id);
