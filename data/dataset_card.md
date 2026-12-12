# Dataset card: Chicago Park District Event Permits

**Student:** Yvan Kenny RUHUMURIZA · **ID:** 29179 · **Group:** Tuesday · **Project:** EventPulse

## Source

| Item | Value |
|---|---|
| Dataset | Chicago Park District - Event Permits |
| Publisher | City of Chicago / Chicago Park District (attribution in `socrata_metadata.json`) |
| Download link | https://www.kaggle.com/datasets/chicago/chicago-park-district-event-permits (Kaggle mirror maintained by the City of Chicago from its open data portal, dataset id `pk66-w54g`) |
| Upstream | https://data.cityofchicago.org/d/pk66-w54g |
| Licence | Public open data of the City of Chicago, published for free reuse under the City of Chicago Data Portal Terms of Use. The `license` field in `socrata_metadata.json` is empty. **Copy the licence line shown on the Kaggle page here:** `<licence as shown on Kaggle>` |
| Format | CSV, comma-separated, UTF-8, header row, 9 columns (+ `socrata_metadata.json`, the publisher's column descriptions) |
| Size | 94,487 records (rows) × 9 columns; 16.9 MB after anonymisation (18.0 MB as downloaded) |
| Period covered | Reservation dates from 2012-01-07 to 2020-12-31 |
| Date collected | 2026-12-11 (downloaded from Kaggle) |
| File in this repo | `data/raw/chicago_park_event_permits_raw.csv` (never edited after anonymisation) |

**What one record represents:** one reservation line of an event permit. That is, one park facility (a field, grove, beach or hall) is reserved for one event, by one requestor, from a start date to an end date, with the permit's current status. A permit that uses several facilities, or several days, appears as several records.

## Columns

| # | Column | Meaning (from the publisher's metadata) | Example |
|---|---|---|---|
| 1 | Requestor | Person or account that applied for the permit | `REQ-00419` (anonymised) |
| 2 | Organization | Organization the permit is for; `--` when none was given | `Chicago Run` |
| 3 | Park Number | Park District number of the park that owns the facility | `21` |
| 4 | Park/Facility Name | Facility reserved inside the park | `Washington Picnic Grove 01` |
| 5 | Reservation Start Date | First day of the reservation | `2019-06-01T00:00:00.000` |
| 6 | Reservation End Date | Last day of the reservation | `2019-06-01T00:00:00.000` |
| 7 | Event Type | Permit category and type | `Permit - Athletic Event Level 5` |
| 8 | Event Description | Event name, often with the permit order number | `Chicago Run Spring Fun Run #26932` |
| 9 | Permit Status | Approved, Tentative, On Hold, Completed, Waiting Decision or Stage Denied | `Approved` |

## Anonymisation (personal data)

The downloaded file contained private people's names in **Requestor** (10,842 distinct real names, often written as "First Last Company"). It also had names in the **Event Description** of family events (weddings, birthdays, family picnics). Before the file was stored in `data/raw/`, the one-time script `data/anonymise_raw.ps1` made these changes:

- Every real requestor was replaced by a stable code `REQ-00001` … `REQ-10842`, numbered by first appearance. The accounts `Permit Holder Account`, `Place Holder Account` and `--` were kept because they are not people. The code → name mapping was not saved.
- 13,276 event descriptions were changed:
  - **Weddings, social rentals, picnics, commemorative permits, and any description mentioning a wedding, birthday, family, reunion, memorial and similar** got a generic label such as `Private wedding #28570`. The permit number was kept.
  - **In all other descriptions**, the requestor's own first and last name were replaced by `[name]`. This is a best-effort rule: it occasionally removes a word that is part of a business name (for example `Blazin' [name] Spin Classes`).
- Nothing else was changed. Row order, row count, parks, facilities, organizations, dates, event types and statuses are exactly as downloaded, so every quality issue below is still present.

The original download is kept on the author's computer outside the repository and is never committed.

## Data quality check (counts on the 94,487 raw rows; nothing fixed yet)

| # | Issue | Count | Fix planned in Phase IV |
|---|---|---|---|
| 1 | Exact duplicate rows (all 9 columns identical) | **7,060** extra copies (87,427 unique rows) | Keep one copy |
| 2 | Organization recorded as the placeholder `--` | **89,984** rows (95.2 %) | Store NULL (no organization) |
| 3 | Requestor recorded as `--` | **2** rows | Map to a system requestor `UNKNOWN` |
| 4 | Placeholder (system) requestor accounts | **9,713** rows (`Permit Holder Account` 5,501, `Place Holder Account` 4,212) | Keep and flag as system accounts |
| 5 | Park Number missing | **50** rows, all for facility `ALL LAKEFRONT` | Facility with no park (NULL) |
| 6 | Park Number stored as text | 94,437 values | Convert to NUMBER |
| 7 | Dates stored as ISO text with `T` and milliseconds (`2019-06-01T00:00:00.000`) | 2 columns × 94,487 values; 0 malformed, 0 with a time other than midnight | Convert with `TO_DATE(SUBSTR(x,1,10),'YYYY-MM-DD')` |
| 8 | End date before start date | **0** rows | CHECK constraint keeps it that way |
| 9 | Multi-day reservations (end date after start date) | **511** rows | Valid, kept |
| 10 | Same event, facility and start date with two different end dates | **3** reservations | Keep the latest end date |
| 11 | Event Type packs two facts (category + type) into one value | **59** types, **3** categories (`Permit`, `Administrative Reservation`, `Venue Rental`) | Split at the first ` - ` |
| 12 | Event Description embeds the permit order number `#nnnnn` | **53,317** rows; 12,085 distinct numbers | Extract to its own column |
| 13 | Event Description embeds the flag `(Non-exclusive Use)` | **38,527** rows | Extract to a Y/N column |
| 14 | Description becomes empty once the number and flag are removed | **1** event | Name it `Unnamed event` |
| 15 | Same event written with different spacing or flag (e.g. `UChicago Orientation` / `UChicago Orientation (Non-exclusive Use)`) | **52** events | Merge into one event (18,051 → 18,024 events; names differing only in letter case stay separate, as Oracle compares text case-sensitively) |
| 16 | Organization spelling variants | **2** groups, 4 spellings (`Event 360 Inc` / `Event 360 Inc.,`; `Nike Inc` / `Nike, Inc`) | Merge to one spelling |
| 17 | Requestor is not tied to one organization (the same requestor files for different organizations) | **384** requestors | Organization belongs to the event, not the requestor |
| 18 | Facility names with case or spacing variants | **0** | — |
| 19 | Facility linked to more than one park | **0** of 1,923 facilities | — |
| 20 | Approved facility-days booked by two or more different events (double-booking candidates; includes non-exclusive use) | **6,782** facility-days | Analysed in Phase V; blocked for new bookings by the Phase V/VI rules |

**Value distribution of Permit Status (raw rows):** Approved 81,773 · Tentative 12,525 · On Hold 101 · Completed 45 · Waiting Decision 30 · Stage Denied 13.

**Distinct values (unique rows):** 10,845 requestors · 623 organizations · 351 parks · 1,923 facilities · 59 event types · 18,051 event descriptions per requestor/organization/type · 87,424 reservations.
