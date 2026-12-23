-- mart_asset_inventory: the state of every major asset at every club, today.
--
-- Grain: one row per club x asset (30 clubs x 4 assets = 120 rows).
-- status:
--   'sold'    a current deal in partnership_history covers it
--   'unsold'  stg_asset_status cites a source saying no brand holds it
--   'unknown' neither: no current deal and no source either way
-- seller says who could sell an unsold asset: the club, or an outside venue
-- owner (Soldier Field, BC Place). Only club-sold, unsold assets are a club
-- sales opportunity; the page must not call the others "available".
--
-- Status rows come from the latest season in stg_asset_status, so the mart
-- keeps building after New Year; warn_asset_status_season_current.sql says
-- when that season is out of date.

CREATE TABLE mart_asset_inventory AS
WITH status_season AS (
    SELECT MAX(season) AS season FROM stg_asset_status
),
sold AS (                    -- one row per club x asset with a current deal
    SELECT ph.club_id,
           ph.asset_id,
           STRING_AGG(b.brand_name, ' / ' ORDER BY ph.kit_scope)   AS brand_names,
           STRING_AGG(DISTINCT b.category_id, ', ')                AS category_ids,
           MAX(p.sold_by)                                          AS seller,
           MIN(ph.source_url)                                      AS source_url,
           MAX(ph.date_checked)                                    AS date_checked
    FROM partnership_history AS ph
    JOIN dim_brand AS b USING (brand_id)
    JOIN stg_partnerships AS p
      ON p.club_id = ph.club_id AND p.brand_id = ph.brand_id
     AND p.asset_id = ph.asset_id AND p.kit_scope = ph.kit_scope
    WHERE ph.is_current
    GROUP BY ph.club_id, ph.asset_id
),
open_slots AS (              -- one row per club x asset with a status row
    SELECT s.club_id, s.asset_id, s.status, s.seller, s.source_url,
           s.date_checked, s.notes
    FROM stg_asset_status AS s
    JOIN status_season AS ss USING (season)
)
SELECT
    c.club_id,
    c.short_name,
    a.asset_id,
    a.asset_name,
    CASE WHEN sd.club_id IS NOT NULL THEN 'sold'
         ELSE COALESCE(o.status, 'unknown') END                   AS status,
    COALESCE(sd.seller, o.seller)                                 AS seller,
    sd.brand_names,
    sd.category_ids,
    COALESCE(sd.source_url, o.source_url)                         AS source_url,
    COALESCE(sd.date_checked, o.date_checked)                     AS date_checked,
    o.notes                                                       AS status_notes
FROM dim_club AS c
CROSS JOIN dim_asset AS a
LEFT JOIN sold       AS sd ON sd.club_id = c.club_id AND sd.asset_id = a.asset_id
LEFT JOIN open_slots AS o  ON o.club_id  = c.club_id AND o.asset_id  = a.asset_id;
