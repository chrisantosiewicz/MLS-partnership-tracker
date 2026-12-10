# Data dictionary

Hand-maintained files live here. Files in `raw/` are written by the Python
ingestion scripts; don't edit them by hand.

## `partnerships.csv`: the core dataset

**Grain:** one row = one brand holding one asset, on one kit, at one club, for
one continuous span of seasons. A renewal with the same brand extends
`end_season` on the same row. A new brand on the same asset is a new row.

| Column | Meaning |
|--------|---------|
| `club_id` | Club code from `clubs.csv` |
| `brand_id` | Brand code from `brands.csv` |
| `asset_id` | `front_of_kit`, `sleeve`, `back_of_kit` or `stadium_naming` (see `assets.csv`) |
| `kit_scope` | `all` (every kit), `primary` or `secondary`. Used when a club has different partners on home and away kits |
| `start_season` | First season of the deal |
| `start_season_basis` | `announced` = the deal's real first season, from a source. `first_observed` = the first season we have a source for; the deal may be older |
| `end_season` | Last season the brand holds the asset. Blank = active, no announced end |
| `start_date`, `end_date` | Optional exact dates, when known. Override the season-based dates |
| `reported_value_usd_per_year` | Only if a published source reports it. Blank = not publicly reported |
| `reported_value_note` | How it was reported, e.g. "reported $75M over 8 years" |
| `reported_value_source_url` | Required whenever a value or note is filled |
| `source_type` | `primary` (club or brand announcement), `press` (news coverage) or `roundup` (a list covering many clubs) |
| `source_url` | Where the row was verified |
| `date_checked` | `YYYY-MM-DD`, the day the source was read |
| `notes` | Anything a reviewer should know: conflicts between sources, second sources |
| `sold_by` | Who sold the asset: `club`, or `stadium_owner` when the club plays in an external venue (an NFL or university stadium) whose naming rights belong to the venue, even when the venue shares an owner with the club. Kit assets are always `club` |

### Sourcing rules
1. Primary source first (club or brand announcement). Then credible press. A
   roundup is acceptable when two independent roundups agree; note the second
   one in `notes`.
2. When sources disagree, leave the row out and list it in `TO_VERIFY.md`
   under "to verify". A blank is better than a guess.
3. Upgrading a `roundup` row to a `primary` source, or `first_observed` to
   `announced`, is a normal edit: update the row and `date_checked`, and add a
   line to `CHANGELOG.md`.

## `asset_status.csv`: assets no current deal covers

**Grain:** one row = one club x asset x season with no current deal in
`partnerships.csv`. Together the two files describe every club x asset slot
exactly once (two tests check this), so "no partner" and "not researched yet"
can't look the same.

| Column | Meaning |
|--------|---------|
| `club_id`, `asset_id` | Keys from `clubs.csv` and `assets.csv` |
| `season` | Season the status applies to. The inventory mart reads the latest season in the file |
| `status` | `unsold`: a source says no brand holds the asset. `unknown`: no deal found and no source either way (say what was searched in `notes`) |
| `seller` | Who could sell it: `club`, or `stadium_owner` for a venue the club doesn't control (Soldier Field, BC Place) |
| `source_type`, `source_url`, `date_checked` | As in `partnerships.csv` |
| `notes` | What the source says, conflicts, and what would change the status |

When a deal is found, add it to `partnerships.csv` and delete the status row in
the same change.

## `official_partners.csv`, `roster_brands.csv`, `roster_sources.csv`: the partner roster

Every partner a club names on its own partner page, not only kit and stadium
deals. Read Dec 4, 2026, one page per club, names and designations only (no
logos), crediting each club through `source_url`. The MLS terms of service
allow personal, non-commercial use and bar automated collection for commercial
purposes; this is a non-commercial portfolio dataset, read a page at a time.

**What a row proves:** the club listed the brand as a partner on
`date_checked`. It says nothing about start, end, value or what the brand
bought. Club pages often show league-wide partners too, so
`roster_brands.league_partner` marks brands on MLS's own partner list
(https://www.mlssoccer.com/about/official-partners).

`official_partners.csv` (one row per club x brand)

| Column | Meaning |
|--------|---------|
| `partner_name` | As shown on the page, with file-name alt text turned into the brand it names |
| `roster_brand_id` | Key into `roster_brands.csv` |
| `designation` | The club's own words, when the page gives them ("Official Pickle") |
| `page_section` | The tier heading the logo sits under ("Founding Partners") |
| `name_confidence` | `low` when the logo text was unclear (an acronym or a file name). Low rows stay in, but read them with care |
| `source_type` | `partner_page`, or `announcement` for clubs with only a news page (CLT, SKC) |

`roster_brands.csv` (one row per brand): `category_id` follows the coding rule
below; blank when the name was too unclear to code. When the logo text alone
was unclear, the category comes from the club page's link to the partner's
own site, and `notes` names the business and the link (e.g. "Ramos Law
(ramoslaw.com), linked from COL partner page"). One company listed under two
names gets one `roster_brand_id`.
`brand_id` links to `brands.csv` when the brand is also a kit or stadium
sponsor.

`roster_sources.csv` (one row per club): `coverage` is `partner_page` (a full
list), `announcements` (a news page: incomplete, and some deals may have
ended) or `none` (NE, POR, STL, TOR, VAN publish no list; not collected yet).
Analysis that calls a category "open" at a club uses only `partner_page`
clubs.

## `markets.csv`: each club's market and stadium

One row per club (30). `census_area` is the exact name the population source
uses: the Census Bureau metropolitan statistical area name plus " Metro Area"
for US clubs, the Statistics Canada census metropolitan area (CMA) name for
Montréal, Toronto and Vancouver. Two clubs share a metro in Los Angeles (LA,
LAFC) and New York (NYC, RBNY), so join population on `census_area`.

| Column | Meaning |
|--------|---------|
| `market_name` | Plain-English market name for the page |
| `census_area` | Must match the source exactly, or `python/markets.py` stops with an error |
| `stadium_name`, `stadium_capacity` | Home stadium and its MLS capacity (NFL stadiums: the MLS configuration) |
| `capacity_source_url` | Where the capacity came from (Wikipedia's list of MLS stadiums) |

Population and income are not typed here: `python/markets.py` fetches them
into `raw/market_population.csv` (below). No club valuations: the only
complete public list (Sportico) is paywalled.

## `rate_card.csv` and `rate_card_tiers.csv`: what assets are worth

Every public dollar figure for an MLS sponsorship asset, one row each, and
which clubs a source puts in each price tier.

| Column | Meaning |
|--------|---------|
| `scope` | `deal` (one club's deal), `club_tier` (a price band for a named group of clubs), `league_average`, `league_new_deals` (average of deals signed that year), `league_range` |
| `basis` | `reported`: a deal value from the press, usually from unnamed sources. `estimate`: an analyst's projection (e.g. SponsorUnited). Neither is what a club was paid |
| `low_usd_per_year`, `high_usd_per_year` | The figure per year. Equal for a point value; `high` empty for "more than $X" |
| `total_value_usd`, `term_years` | Deal rows: the reported total and length. Per year = total / term, a straight line; real deals often escalate |
| `value_note` | The source's own words, in quotes |
| `publisher`, `cited_source` | Who published the page, and who they credit (e.g. Front Office Sports, citing Sportico) |

Rules:
1. Copy the number exactly as published, with its words in `value_note`.
   "Nearly $100M" stays "nearly" and goes in `notes`.
2. A `deal` row also needs `reported_value_note` and
   `reported_value_source_url` on the matching row of `partnerships.csv`
   (`tests/test_rate_card_matches_partnerships.sql`).
3. The page shows `basis` and the source next to every figure.

## `brands.csv`

| Column | Meaning |
|--------|---------|
| `brand_id` | Short code used as the key |
| `brand_name` | Name as it appears on the kit or stadium |
| `parent_company` | Owner, when different from the brand |
| `category_id` | From `categories.csv`. A category belongs to the brand, not the deal. Coding rule below |
| `wikipedia_article` | Exact English Wikipedia title used for pageviews. Blank only if `no_article_reason` is filled |
| `no_article_reason` | Why there's no article ("No English Wikipedia article found", "Article title not yet confirmed") |
| `notes` | Free text |

## `clubs.csv`

| Column | Meaning |
|--------|---------|
| `club_id` | Short code used as the key (e.g. `CHI`). Project convention, not an official MLS code |
| `club_name`, `short_name` | Full name, and name for chart labels |
| `city`, `state_province`, `country` | Where the club plays home matches |
| `conference` | Eastern or Western (2026) |
| `wikipedia_article` | English Wikipedia title for pageviews |
| `asa_team_name` | Team name in the American Soccer Analysis API (checked against its teams endpoint on 2026-10-26) |

### Category coding rule
1. Code the brand's main business, as its parent company describes it (annual
   report or "about" page), not what the deal promotes.
2. Banks, credit unions and payment companies are `banking_financial`,
   including digital-only banks (Nu, Inter&Co) and PayPal.
   `crypto_fintech` is for crypto exchanges and non-bank investing or trading
   apps.
3. A health insurer is `insurance`; a hospital system or clinic is
   `health_care`, even when the two share a parent (Select Health and
   Intermountain Health).
4. Software sold to businesses is `technology`, even when the buyers are banks
   (Q2).
5. When a brand fits two categories, pick one, and write the other in `notes`.

## `categories.csv` and `assets.csv`

The allowed lists. Add a category only when no existing one fits, and note
why in `CHANGELOG.md`.

## `raw/` (written by the pipeline)

| File | Written by | Grain |
|------|-----------|-------|
| `pageviews.parquet` | `python/wiki_pageviews.py` | article x UTC day |
| `matches.parquet` | `python/asa_matches.py` | MLS match |
| `market_population.csv` | `python/markets.py` (yearly, `.github/workflows/markets.yml`) | metro area |

`market_population.csv` holds July 1 population for each `census_area`: US
Census Bureau Vintage 2025 metro estimates and Statistics Canada table
17-10-0148-01 (credit: "Source: Statistics Canada"). Median household
income (ACS 1-year, table B19013) is filled only when the `CENSUS_API_KEY`
repository secret is set.
