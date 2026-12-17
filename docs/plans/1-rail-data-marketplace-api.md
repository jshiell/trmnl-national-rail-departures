# Plan 1: Move to the Rail Data Marketplace departure board API

## Problem

The plugin must use the new National Rail JSON API (`ldbws-swagger-json.txt`) instead of the old SOAP API.

Today:

- `src/settings.yml` POSTs a SOAP envelope to `lite.realtime.nationalrail.co.uk/OpenLDBWS/ldb12.asmx` (`polling_verb`, `polling_url`, `polling_headers`, `polling_body`), with the key inside the body.
- `src/shared.liquid:6-7` sets `result` from the XML-shaped `Envelope.Body.GetDepBoardWithDetailsResponse.GetStationBoardResult` and counts its services; all four layouts read the data through `result.*`.
- The `api_key` help text and `README.md` point at the old OpenLDBWS registration.
- There are no tests.

New endpoint: `GET https://api1.raildata.org.uk/1010-live-departure-board-dep1_2/LDBWS/api/20220120/GetDepBoardWithDetails/{crs}` with the key in an `x-apikey` header.

Verified against the live API (SAC → STP and other stations, 2026-12-17):

- The provided key works for `GetDepBoardWithDetails`. The query `numRows=10&filterCrs=STP&filterType=to` is accepted.
- Response fields are at the root: `generatedAt`, `locationName`, `crs`, `filterLocationName`, `filtercrs`, `trainServices`.
- `trainServices` is absent when there are no services.
- `destination` is an array. `subsequentCallingPoints` is an array of `{ callingPoint: [...] }`.
- `isCancelled` is a boolean (the templates compare with the string `"true"`).
- `nrccMessages` is absent or an array of `{ "Value": "..." }`, sometimes containing HTML links.
- A bad station code returns 400 `{"Message": ...}`; a missing key returns 401 `{"fault": ...}`. Neither has `generatedAt`.
- Station codes are case-sensitive (upper case), as they are on the old API.
- The API replies with XML when the `Accept` header prefers it, so the request must ask for JSON.
- Response sizes for 10 rows: 41 KB at most across the filtered routes sampled (SAC → STP), 51 KB for an unfiltered Victoria board. `trmnlp` refuses more than 100 KB (`lib/trmnlp/renderer.rb:13,80-83`).

Verified from the `trmnl_preview` 0.35.2 source and a Liquid 5.14.1 spike:

- Templates render with `TRMNL::Liquid.new` (`trmnl-liquid` 0.8.2) on `[shared, layout].join` (`lib/trmnlp/renderer.rb:98,114-119`). The spike used plain Liquid; cycle tests re-check the behaviour under `trmnl-liquid`.

- A JSON object response becomes top-level template variables (`lib/trmnlp/poller.rb`).
- `polling_headers` accepts `name=value` pairs; a GET with an empty body adds nothing to the URL (`lib/trmnlp/config/plugin.rb`, `lib/trmnlp/outbound_request.rb`).
- `map: "callingPoint" | where: "crs", ...` searches across all calling point lists; `date` parses the new `generatedAt` format.

Unverified assumptions:

- The `1010-live-departure-board-dep1_2` path is the same for every subscriber to the product, so it can be hard-coded.
- Hosted TRMNL passes a 4xx response body to the templates, as `trmnlp` says it does. If it does not, the error message in cycle 7 will not appear there.
- Hosted TRMNL applies the same 100 KB limit, and its own `Accept` header may prefer XML.

## Decisions

- **Testing:** add a small Minitest harness that renders the layouts against JSON fixtures. Cancellations and delays cannot be reproduced live on demand. (User.)
- **Rejected request:** show "Unable to fetch departures – check your Rail Data Marketplace API key and station codes", so a stale key does not look like an empty timetable. (User.)
- **Split trains:** show both destinations joined with ` & ` (names in `full`/`half_horizontal`, CRS codes in `half_vertical`/`quadrant`). (User.)
- **Duplication:** port the four templates in place; no merge into `shared.liquid`. (User.)
- **Endpoint:** `GetDepBoardWithDetails`, not `GetDepartureBoard`: the Arrival column and fast train flag need calling points.
- **Old API:** removed entirely; no fallback.
- **Response format:** the request sends `accept=application/json`.
- **Rows:** `numRows` stays 10; measured responses are about half the size limit.
- **Test engine:** `trmnl-liquid` under Minitest, not `trmnlp test` (RSpec): Minitest was chosen and is the smaller change. (Review.)
- **API key field:** keep the `api_key` keyname and change only its help text. Existing users must enter a new key either way.
- **Keys:** never written to the repo. `.trmnlp.yml` keeps reading `NATIONAL_RAIL_API_KEY`, which now needs the new key.
- **Unchanged behaviour:** 10 rows, `filterType=to`, trains only, no upper-casing of station codes, and `half_horizontal` still showing "Expected Delayed".
- **Untracked files:** `mise.toml` and `ldbws-swagger-json.txt` stay untracked.

## Cycles (one commit each, suite green at every commit)

Every layout test runs against all four layouts, with a per-layout table of expected text: station names or CRS codes, "Expected" or "Exp", "On time" shown or blank, "From X to Y" or "SAC to STP", and "on" or "-" in the timestamp. The live config switches in cycle 9, so the plugin only works end to end from that commit on; do not `trmnlp push` before then.

Fixtures are hand-trimmed copies of real responses in `test/fixtures/`; shapes not seen live (split destinations, several calling point lists) follow the swagger schemas. The helper renders `[shared, layout].join` with `TRMNL::Liquid.new` and strict filters. It offers exact per-cell text for each table row, and the raw markup for icons and HTML checks.

1. **Test harness (guard).**
   - Test: `test/layout_test.rb` – with `{}` data each layout renders its table headers. Passes on today's templates.
   - Files: `Gemfile` (`trmnl-liquid ~> 0.8.2`, `minitest`, `rake`), `Gemfile.lock`, `Rakefile`, `test/test_helper.rb`, `test/layout_test.rb`, `.gitignore` (add `_build/`, `.bundle/`).
2. **Departure rows and title bar from the JSON root.**
   - Test: std, destination, platform, status, arrival (on time and estimated) per cell; title bar and timestamp; fast train icon in the raw markup.
   - Change: drop `result` from `shared.liquid` and set `result_count = trainServices | size`; in the layouts `result.X` becomes `X`, with `destination[0]` and `subsequentCallingPoints[0].callingPoint`. Station messages do not render until cycle 3.
   - Files: `src/shared.liquid`, the four layouts, test, `test/fixtures/departures.json`.
3. **Station messages.**
   - Test: one and several `nrccMessages` show their text and the raw markup has no `<a `; with none, the raw markup has no alert icon.
   - Change: `nrccMessages | map: "Value" | join: " " | strip_html`.
   - Files: four layouts, test, fixture.
4. **Cancelled arrival.**
   - Test: for a calling point with `isCancelled: true`, the Arrival cell is exactly "Cancelled" (today it is "Est Cancelled").
   - Change: compare with boolean `true`.
   - Files: four layouts, test, fixture.
5. **Split destinations.**
   - Test: two destinations show as "A & B" (or "AAA & BBB").
   - Change: `destination | map: "locationName"` (or `"crs"`) `| join: " & "`.
   - Files: four layouts, test, fixture.
6. **Arrival across several calling point lists.**
   - Test: the filter station is in the second list; its time still shows.
   - Change: `subsequentCallingPoints | map: "callingPoint" | where: "crs", filtercrs | first`.
   - Files: four layouts, test, fixture.
7. **Rejected request.**
   - Test: the 401 body, the 400 body and `{}` show the error message, a "National Rail Departures" title and no timestamp.
   - Change: branch on `generatedAt`.
   - Files: four layouts, test, fixtures.
8. **No services (guard).**
   - Test: a successful response (with `generatedAt`) and no `trainServices` shows "No services scheduled", not the error. Covered by cycles 2 and 7.
   - Files: test, fixture.
9. **Poll the new API.**
   - Test: `test/settings_test.rb` – `settings.yml` rendered with sample fields gives verb `get`, the URL above with `?numRows=10&filterCrs=STP&filterType=to`, headers `x-apikey=<key>` and `accept=application/json`, and an empty body.
   - Change: `polling_verb`, `polling_url`, `polling_headers`, and `polling_body: ''` (kept as a key, not deleted).
   - Files: `src/settings.yml`, `test/settings_test.rb`.
10. **Docs (no test).**
    - Change: registration instructions for the Rail Data Marketplace (<https://raildata.org.uk>, "Live Departure Board" product) in the `author_bio` and `api_key` help text; `README.md` prerequisites, the Ruby 4 requirement and how to run tests.
    - Files: `src/settings.yml`, `README.md`.

## Verification

- `bundle exec rake test`.
- With `NATIONAL_RAIL_API_KEY` set to the new key, run `trmnlp build` (SAC → STP) and check all four rendered layouts show live rows.
- After merging, the user runs `trmnlp push` and re-enters the API key in the plugin settings.

## Tests touched by user-visible text

None (the repo has no tests).

## Deviations

- Cycle 1 (commit "Add layout test harness"): `Gemfile` also lists `base64`, which `liquid` 5.14.1 needs on Ruby 4 but does not declare.
- Cycles 3–8 (commits "Show station messages from the new API" to "Cover a board with no scheduled services"): test data for each variant is built in `test/layout_test.rb` from `departures.json`; no further fixture files were added.
- Verification (no code change): `trmnlp build` timed out because Ruby could not open a connection to `api1.raildata.org.uk` from the sandbox (`curl` could). The live build was run with a throwaway shim, outside the repo, that sent `trmnlp`'s polling request through `curl`.
