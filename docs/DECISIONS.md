# Decisions

Standing decisions, one line each. Add new ones at the bottom with a date.
When a decision changes, edit the line and note the old version.

- Licenses: MIT for code, CC BY 4.0 for `data/`. (Oct 26)
- Changes go in through pull requests that Chris reviews. (Oct 26)
- Deal grain: club × brand × asset × kit × continuous span. Category belongs to the brand. (Oct 26)
- Home/away splits recorded with `kit_scope`; the league-wide Apple TV left-sleeve patch is not recorded (it's a league asset, not a club sale). (Oct 26)
- v0 rows use `start_season_basis = first_observed` (2026) until real start seasons are sourced. (Oct 26)
- A bad Wikipedia title only warns; every other data test fails the daily build. (Oct 26)
- Match day for attention = UTC date two hours after kickoff (`attention_date_utc`), to match Wikimedia's UTC days. Was: UTC date of kickoff (Oct 26), which put most of a 7:30 pm ET match on the wrong day; median lift was understated (+24% vs +38%). (Nov 25)
- Repo layout follows ICM (github.com/RinDig/icm-architect, MIT): `CLAUDE.md` routes, each folder has a `CONTEXT.md`, the repo is the only home for project files. (Nov 4)
- Site is light theme only; dark mode was built and removed as not worth the upkeep. (Nov 25)
- Whitespace ("open categories") is a research list from the three tracked assets only. The site never says a club lacks a partner in a category. (Nov 25)
- Every club x asset slot is described once: a current deal in `partnerships.csv`, or a row in `asset_status.csv` (`unsold` with a source, or `unknown`). Absence is never implied by a missing row. (Dec 4)
- Back-of-kit is a fourth tracked asset from the 2026 All-Star break. (Dec 4)
- Category coding rule written in `data/README.md`; PayPal moved from `crypto_fintech` to `banking_financial` under it. Was: PayPal in `crypto_fintech` (Oct 26). (Dec 4)
- The official-partner roster lives in its own files (`official_partners.csv`, `roster_brands.csv`), not `brands.csv`, so the daily job doesn't fetch pageviews for ~1,000 brands. Read by hand from club pages, names only, credited per club. A category is called "open" at a club only when the club publishes a full partner list. (Dec 4)
- Brands on MLS's own partner list are flagged `league_partner` and left out of club-level category counts, because they appear on most clubs' pages through the league deal. (Dec 4)
- Market size = July 1 metro population (Census Vintage 2025, Statistics Canada 17-10-0148-01), fetched yearly by `python/markets.py` in its own workflow, not daily. Clubs that share a metro get the same population. No valuations (paywalled). (Dec 4)
- Whitespace v2 uses the full roster: a club-category pair is "open" only at a club with a full partner page, no club-level partner in the category, and 3+ other covered clubs with one. Score = 0.6 x demand + 0.4 x market-size rank, shown next to both inputs; the weights are a judgment call. Pairs at clubs with uncategorised partners are flagged "check unclear partners first". The Nov 25 three-asset whitespace mart stays for the club profiles. (Dec 4)
- Dollar figures live in `data/rate_card.csv` with `basis` (`reported` or `estimate`) and a source; open assets get a benchmark range from it, never a single "value". Assets owned by an outside venue get no benchmark. (Dec 4)
