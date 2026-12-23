# Tableau Public build guide

You build this dashboard yourself: it is the Tableau evidence on your resume,
so the clicks and the design calls are yours. Everything around it (the daily
CSV feed, the Google Sheet sync script, the embed slot on the site) is already
in place. Time: about 6 hours over two or three sittings. Skill practised:
**6, writing for a business audience**, and the BI tooling line on partnership
and sports BI analyst postings. Power BI comes after this, as a rebuild of
the same dashboard (separate walkthrough).

## What you are building

One Tableau Public workbook, three dashboards, each answering one question a
partnerships team asks:

| Dashboard | Question | Main views |
|-----------|----------|------------|
| 1. Inventory | What do clubs still have to sell, and what is it worth? | status grid (club x asset), open-inventory table with benchmark ranges |
| 2. Whitespace | Where can a brand in category X still get in? | category penetration bars, ranked open clubs for the chosen category |
| 3. Club view | What should club Y sell next? | the club's category grid, its top open categories, its current partners |

The honesty rules from `CLAUDE.md` apply on every sheet: dollar figures say
"reported" or "estimate" and name the source; population is a stand-in for
reach, never "value"; "unknown" is never drawn as "available".

## How the data gets to Tableau

```
daily build (09:17 UTC) -> site/data/*.csv published with the site
    -> Google Sheet (Apps Script copies each CSV into a tab, ~12:00 UTC)
        -> Tableau Public (refreshes Google Sheets sources every 24 hours)
            -> embedded on site/opportunities.qmd
```

Why the Google Sheet: Tableau Public only auto-refreshes Google Sheets
sources; a CSV or Excel source is frozen at publish time
([Tableau Public FAQ](https://help.tableau.com/current/pro/desktop/en-us/public_faq.htm)).
Why a script instead of `=IMPORTDATA()`: import functions only re-check a URL
while the sheet is open
([Google](https://support.google.com/docs/answer/12188454)), so a sheet
nobody opens goes stale.

The files (one grain each; keys in bold):

| Tab | Grain | Use it for |
|-----|-------|------------|
| `clubs` | **club_id** | conference, metro population, stadium, roster coverage |
| `current_deals` | **club_id, brand_id, asset_id** (+ kit_scope) | who holds each asset |
| `asset_inventory` | **club_id, asset_id** | sold / unsold / unknown grid |
| `open_inventory` | **club_id, asset_id** | unsold assets with benchmark range |
| `category_presence` | **club_id, category_id** | the club x category grid |
| `category_penetration` | **category_id** | share of clubs with a partner |
| `whitespace_opportunities` | **club_id, category_id** | ranked open pairs |
| `rate_card` | **value_id** | every published dollar figure |
| `official_partners` | **club_id, roster_brand_id** | the full partner roster |

## Step 1. Install Tableau Public (20 min)

1. Download Tableau Public for Windows from public.tableau.com (free) and
   create a Tableau Public account. Use a profile name you'd put on a resume.
2. Open it once and sign in.

## Step 2. Make the Google Sheet (20 min)

1. In Google Drive, create a blank sheet named `MLS Partnership Tracker data`.
2. Extensions > Apps Script. Replace the editor's contents with
   [`docs/tableau/sync_sheet.gs`](tableau/sync_sheet.gs). Save.
3. Choose `syncAll` in the function menu and Run. Approve the permissions
   (it fetches URLs and edits this sheet). Nine tabs and `_sync_log` appear.
   Spot-check: `clubs` has 30 rows, `asset_inventory` 120.
4. Run `installDailyTrigger` once. Check Triggers (clock icon): one daily
   trigger for `syncAll`.
5. The CSV URLs work only after this branch is merged and the daily build has
   run once. Before that, test with a local build: `python python/build.py`,
   `python python/export_tableau.py`, then File > Import each
   `site/data/*.csv` into its tab by hand.

## Step 3. Connect and model the data (45 min)

1. Tableau Public: Connect > **Google Drive** (the old "Google Sheets"
   connector is retired), sign in, pick the sheet.
2. Drag `clubs` onto the canvas first. It is the hub.
3. Add the others as **relationships** (noodles, not joins), each to `clubs`
   on `club_id`, except:
   - `category_penetration` relates to `category_presence` on `category_id`.
   - `rate_card` stands alone (no club key on most rows). Leave it
     unrelated and use it as its own data source if Tableau insists.
4. Every table must come from the Google Sheet, or the 24-hour refresh
   stops working for the whole source.
5. Check field types: `population`, `*_usd_*`, `opportunity_score` are
   numbers; `penetration`, `demand`, `market_size` are numbers you'll format
   as percentages; `date_checked` and `published_date` are dates.

**Ask yourself (interview question):** why relationships and not joins? Hint:
join `clubs` to `asset_inventory` and `category_presence` at once and count
clubs.

## Step 4. Calculated fields (45 min)

Write each one yourself. Expected results are given so you can check.

| Field | Formula idea | Check |
|-------|--------------|-------|
| `Status group` | in `asset_inventory`: "Sold" when status = sold; "Unsold, club can sell" when unsold and seller = club; "Unsold, venue owner sells" when unsold and seller = stadium_owner; else "Unknown" | Back-of-kit: 5 sold, 25 unknown |
| `Benchmark label` | `"$" + STR(ROUND([benchmark_low_usd_per_year]/1e6,1)) + "M–$" + ...` with a "more than" branch when the high is null | Sporting KC stadium: $6.7M–$10M |
| `Benchmark mid` | average of low and high; null when high is null | Dallas sleeve: 1.6M |
| `Demand weight` (parameter) | float 0 to 1, step 0.1, default 0.6 | |
| `Score (adjustable)` | `ROUND(100 * ([Demand weight] * [demand] + (1 - [Demand weight]) * [market_size]))` | at 0.6, equals `opportunity_score` on every row |
| `Category` (parameter) | list from `category_name`, default "Technology & Software" | |
| `In chosen category` | `[category_name] = [Category]` | |

The adjustable score is the strongest interview moment in the workbook: drag
the weight and show which picks survive. Pairs that stay on top at 0.4 and at
0.8 are robust; pairs that move are a judgment call, and you can say so.

## Step 5. Sheets (2 to 2.5 h)

Colors: reuse the site's palette so the embed looks native. Categorical
slot 1 blue `#257de0`, slot 2 orange `#f47230`, slot 3 aqua `#00b894`,
slot 4 yellow `#f2a600`, gray `#8c8c8c` for unknown. One hue light to dark
(`#cce3fd` to `#0f4a96`) for anything continuous. Font: Tableau's default is
fine; set titles to sentence case.

1. **Inventory grid.** Rows `short_name`, columns `asset_name`, mark type
   Square, color `Status group` (blue sold, orange club can sell, aqua venue
   owner sells, gray unknown). Tooltip: brand names, seller, source date.
   Sort clubs by number of sold assets.
2. **Open inventory table.** From `open_inventory`, filter `status = unsold`.
   Columns: club, asset, `Benchmark label`, `benchmark_basis`,
   `benchmark_publisher`. Add a URL action on `benchmark_source_url`.
3. **Penetration bars.** `category_penetration`: `category_name` by
   `penetration`, sorted descending, one blue. Reference line at the median.
   Tooltip: `multi_club_brands`, `league_partners` ("not counted").
4. **Open clubs for a category.** `whitespace_opportunities` filtered by
   `In chosen category`. Bars of `Score (adjustable)` by `short_name`;
   color by `pair_confidence` (blue "no unclear partners", gray "check").
   Label with population in millions.
5. **Club category grid.** `category_presence`, rows `category_name`,
   color `presence` (blue has a partner, white no partner found, light gray
   unknown). Filter: one club (parameter or filter action).
6. **Rate card.** `rate_card` as a text table: asset, applies to (club /
   tier), `low`/`high`, basis, publisher. Title: "Public figures, not prices".
7. **KPI tiles (BANs).** Open pairs, clubs with a full partner list, assets
   confirmed unsold, published figures. Compare with the Opportunities page.

## Step 6. Dashboards (1 to 1.5 h)

Size: Automatic width is fragile in an embed; use Fixed 1200 x 900 (Tableau
Public's phone layout can come later).

- **1. Inventory:** KPI tiles across the top, grid left (two thirds), open
  inventory and rate card stacked right. Title states the finding, e.g. "Only
  5 of 30 back-of-kit patches are announced".
- **2. Whitespace:** `Category` parameter control top left, penetration bars
  left (click a bar to set the parameter: Dashboard > Actions > Change
  Parameter), open clubs right, `Demand weight` slider under it.
- **3. Club view:** club selector, the category grid, the club's top 5 open
  categories with lookalike brands, its current deals.
- Every dashboard: a footer text box with "Sources: club partner pages,
  Census Bureau, Statistics Canada, SponsorUnited, Front Office Sports.
  Dollar figures are reported or estimated, never confirmed. Data: CC BY 4.0,
  github.com/chrisantosiewicz/MLS-partnership-tracker".

## Step 7. Publish and embed (30 min)

1. File > Save to Tableau Public. In the save dialog, tick the option to keep
   the data in sync with Google Sheets (if you miss it, turn on data sync in
   the viz's settings on your Tableau Public profile). Tableau then refreshes
   every 24 hours; you can't pick the time
   ([FAQ](https://help.tableau.com/current/pro/desktop/en-us/public_faq.htm)).
2. On the published viz: Share > copy the link. It looks like
   `https://public.tableau.com/views/<Workbook>/<Dashboard>`.
3. In `site/charts.py`, set `TABLEAU_VIZ_URL` to that link (without the
   `?:...` query string). Commit on a branch, open a PR. The Opportunities
   page swaps its placeholder for the live dashboard (Tableau Embedding API
   v3, [docs](https://help.tableau.com/current/api/embedding_api/en-us/docs/embedding_api_basic.html)).
4. Add the Tableau Public profile link to the README and your resume.

## Step 8. Check it (20 min)

- [ ] Every number on dashboard 1 matches the Opportunities page.
- [ ] `Score (adjustable)` at 0.6 equals `opportunity_score` (make a sheet
      of the difference; it should be all zeros).
- [ ] No title or tooltip says "value", "worth" or "price" without
      "reported" or "estimate" next to it.
- [ ] Next morning: `_sync_log` shows today's date, and Tableau Public
      shows the refreshed data (or click Request Update).

## Questions to be ready for

1. Why do league partners not count toward a club's categories?
2. What does "unknown" mean on the inventory grid, and why isn't it orange?
3. Why only 23 clubs in the penetration denominator?
4. Where does the $1.6M sleeve figure come from, and how much would you trust it?
5. A brand in insurance asks for three clubs to call. Walk through the
   dashboard and defend the list, including the weight you chose.
