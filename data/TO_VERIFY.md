# To verify

The research queue. When sources disagree, the row stays out of the CSVs and
goes here (sourcing rule 2 in `README.md`). Remove an item once it's settled
and the CSV change is in `../CHANGELOG.md`.

## Missing rows
- Chicago Fire's planned stadium is McDonald's Park (opening 2028). Add it
  when the club moves.

## Sources disagree or unclear
- Portland away-kit front (Tillamook?). Nov 25: Bank of America replaced
  Tillamook on the front from 2026 and Tillamook moved to the sleeve (already
  in the CSV; headline of the release as carried by Barchart: "BofA Becomes
  Front of Jersey Partner, Tillamook to Remain on Kit With Sleeve Patch",
  https://www.barchart.com/story/news/36532149/portland-timbers-enter-multi-year-community-impact-partnership-with-bank-of-america).
  Still unconfirmed: whether Bank of America is on the secondary
  kit too, so the BofA row stays `kit_scope = primary`. A Barchart copy of the
  BofA release returned no text; find the club's own release.
- Magellan Corporation: which company, which category.
- Orlando sleeve: English Wikipedia's 2026 season table lists Exploria; the
  forsoccer.com roundup and the club's 2026 kit release name no sleeve
  partner. `asset_status.csv` says unsold; a match photo would settle it.
- Stade Saputo (MTL): named for the Saputo family, who helped fund it. Is it a
  paid naming deal with Saputo Inc.? `unknown` in `asset_status.csv` until a
  source says.

## Back-of-kit (new asset from the 2026 All-Star break)
- 25 clubs are `unknown` in `asset_status.csv`: no announcement found on
  Dec 4, 2026. Check each club's news page and a recent match photo; move a
  club to `partnerships.csv` (sold) or to `unsold` with the source.
- Inter Miami (Nu): confirm whether the patch is on every kit or only the
  Cénit third kit (the row is `all`, from Sportico).

## Brands
- DUDE Wipes and El Mexicano: confirm Wikipedia titles (added Dec 4).
- Confirm Wikipedia titles for brands marked "Article title not yet confirmed"
  in `brands.csv`, plus every title the daily run's `warn_` test lists.
- Puyallup Tribe: check the Wikipedia title.
- Intermountain Health (may still be "Intermountain Healthcare") and Select
  Health: confirm titles. Apollo (Apollo.io): confirm title.
- New stadium brands: confirm the titles the next daily run's `warn_` test
  lists (pageviews for them start on that run).

## Checked Nov 25 (no CSV change)
- Sporting KC stadium: KC Soccer Journal (Dec 14, 2025) says the new 2026 name
  "is not yet known". English Wikipedia now titles the article "Sporting Park",
  which suggests an unsponsored name. No row until a naming partner is
  announced.

## Upgrades
- San Jose history: Habbas Law held the sleeve from Saturday, May 3 (2025
  season), on both kits
  (https://www.sjearthquakes.com/news/san-jose-earthquakes-and-habbas-law-announce-official-sleeve-partnership).
  Apollo's release (debut ahead of July 25, 2026) doesn't mention Habbas Law.
  Still needed: a source saying whether Habbas Law's patch carried into 2026
  before Apollo. Without it the row would need a guessed end date, so it stays
  out (checked Nov 25).
- Change some `first_observed` rows to `announced`, with real start seasons
  (needed for as-of history before 2026).

## Phase 2-4 (Dec 4)
- Uncategorised roster brands: 32 left after the Dec 4 pass (116 coded from
  each club page's link to the partner's own site). The rest have no link,
  a shortened link (San Diego), or a business that spans categories
  (Southwestern Family of Companies, ROE). Open pairs at a club with any of
  them stay flagged "check unclear partners first".
- SportsPro (Feb 19 2026) quotes SponsorUnited: new venue naming deals in
  2025 "exceeded US$14 million per year". Average or single deal? The
  SponsorUnited report would say.
- SponsorUnited back-of-kit tiers 3-5 don't name their clubs. If a club is
  named in a later report, add it to `rate_card_tiers.csv`.
- Sportico's back-of-kit article: publication date not shown on the page
  read; fill `published_date` in `rate_card.csv`.
