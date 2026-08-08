# CLAUDE.md — Lincoln County Fair & Rodeo (iOS)

## What this is

A SwiftUI app for the Lincoln County Fair & Rodeo in Afton, Wyoming. Four tabs:

- **Now** — current conditions, then what's live, what starts within three hours, and what's left today.
- **Schedule** — day picker across the fair's run, a search field under it that searches every day, per-day forecast, full listings, ticket pricing on event detail.
- **Weather** — current card, seven-day trend chart, and the full run of NWS periods in prose.
- **Flag Code** — anthem and flag etiquette, opened to the national anthem.

Personal-use app. No App Store submission, no backend, no accounts, no analytics.

## Current state

Builds clean with no warnings and runs on the simulator against live NWS data. The
Xcode project exists and uses a **synchronized root group** — every file in the
`2026 Lincoln Co Fair/` folder is automatically a target member. You do not add
files to the project; you drop them in the folder.

Because of that, `README.md` and this file get copied into the app bundle. Harmless.

Shipping details that are already settled: the app icon is a generated 1024px PNG
(§8), the home-screen name is `LCWY Fair` via
`INFOPLIST_KEY_CFBundleDisplayName` in both build configs, and
`DEVELOPMENT_TEAM` is set, so device builds sign.

## Build and run

```bash
cd "/Users/JGK/Documents/XCode Projects/2026 Lincoln Co Fair"
xcodebuild -project "2026 Lincoln Co Fair.xcodeproj" \
           -scheme "2026 Lincoln Co Fair" \
           -destination 'platform=iOS Simulator,name=iPhone 17' build
```

**SourceKit lies about this project.** Editing any single file produces a wall of
`Cannot find 'FairTheme' in scope` / `Cannot find type 'FairEvent' in scope`
diagnostics, because it analyzes files in isolation. They are phantoms. The
`xcodebuild` result is the only signal — do not "fix" code in response to them.

To see a specific tab or a prefilled search without tap injection, copy the
project to a scratch dir and patch `RootTabView` to read `ProcessInfo` env vars,
then `SIMCTL_CHILD_TAB=2 xcrun simctl launch …`. Never patch the real sources for
a screenshot.

## Architecture

Files are **flat** in `2026 Lincoln Co Fair/` — there are no `Models/Services/Views`
folders, whatever older docs claim.

```
LincolnCountyFairApp.swift   @main, owns the four stores, injects via .environment
FairModels.swift             FairBook, FairEvent, EventCategory, TicketPrice, Venue, InfoNote, FairDay
ScheduleStore.swift          Loads bundled JSON, minute-ticking clock, derives now/soon/today
WeatherService.swift         NWS client + ForecastPeriod and its derived display values
WeatherStyle.swift           FairWx colour scale (ported from Weather Capt), Compass, WxRow
FavoritesStore.swift         UserDefaults-backed starred event IDs
EventReminders.swift         Local notifications, 5 min before a starred event
FairTheme.swift              Palette, type scale, RibbonShape, SectionHeading, formatters
NowView.swift                Now tab
ScheduleView.swift           Schedule tab, day picker, search
WeatherView.swift            Weather tab, WeeklyTrendChart, ForecastPeriodRow
FlagCodeView.swift           Flag Code tab (static text, no data dependency)
EventDetailView.swift        Event detail, ticket table, forecast range
FairInfoSheet.swift          Reference notes behind the info button
Components.swift             EventRow, CurrentWeatherCard, DayForecastStrip, EmptyNote
fair2026.json                All schedule data
```

Single source of truth is the JSON. Days are derived by grouping events — there is
no separate day list to keep in sync.

---

# Updating for next year's fair

This is the annual job. The fair publishes a book (`Fair_Book_Finial_4_26_26.pdf`
was the 2026 one, out in late April). Everything below assumes a fresh brochure.

## 0. The blast radius — read this first

The rollover is a **data swap plus four one-line edits**. Nothing else. Most of the
app has no idea what year it is, and the fastest way to break a working app is to
"helpfully" update code that didn't need updating.

**The complete list of things the rollover changes:**

| # | What | Where |
|---|---|---|
| 1 | The schedule data | new `fairYYYY.json` (§3) |
| 2 | The loader's default resource name | `ScheduleStore.swift:24` (§3) |
| 3 | Three navigation titles | `NowView.swift:31`, `ScheduleView.swift:34`, `WeatherView.swift:36` (§7) |
| 4 | The app icon's two digits | `Assets.xcassets/AppIcon.appiconset/AppIcon.png` (§8) |
| 5 | Known data caveats | the table at the bottom of this file (§9) |

**Do not touch these while doing a rollover.** They are year-independent and each
one is a working feature that a schedule update can only damage:

- `WeatherService.swift` — NWS client. Reads lat/lon from the JSON's `location`
  block; never hardcodes a year. If the forecast breaks after a rollover you
  changed `location`, not the weather code.
- `WeatherStyle.swift` / `FairTheme.swift` — colour scales and type. The palette is
  deliberate (see **Constraints**). A new year is not a redesign.
- `FlagCodeView.swift` — static text, zero data dependency. It cannot be affected
  by a schedule change. If you find yourself editing it, stop.
- `FavoritesStore.swift` / `EventReminders.swift` — keyed on event id (§4). The
  rollover interacts with them only through ids, never by editing these files.
- `Components.swift`, `EventDetailView.swift`, `FairInfoSheet.swift` — presentation
  only. New data flows through them unchanged.
- The target name, scheme name, bundle id, and the folder called
  `2026 Lincoln Co Fair`. These contain "2026" and are **not** user-visible on
  device. Renaming them breaks the Xcode project for no benefit. The home-screen
  name comes from `INFOPLIST_KEY_CFBundleDisplayName` (currently `LCWY Fair`),
  which is deliberately year-free and never needs changing.

If a rollover produced a diff touching anything outside the five-row table above,
that diff is wrong.

## 1. Where the brochure goes

Drop the PDF in the **project root**, one level above the sources:

```
2026 Lincoln Co Fair/               ← project root, PDF goes here
├── Fair_Book_2027.pdf              ← here
├── 2026 Lincoln Co Fair.xcodeproj
└── 2026 Lincoln Co Fair/           ← sources; do NOT put the PDF here
```

Not in the sources folder — the synchronized group would ship a 20 MB PDF inside
the app.

Read it with the Read tool's `pages` parameter (max 20 pages per call).

## 2. Which pages carry what

In the 2026 book the schedule data was spread across five places. Expect the same
shape, not the same page numbers:

| Content | 2026 page |
|---|---|
| Main Event Schedule | 6 |
| Ticket Packages / season passes | 7 |
| Complimentary Daily Entertainment (Big Top, Tiny Top) | 8 |
| Carnival hours and wristband pricing | 9 |
| Judging Schedule (livestock, exhibits) | 10 |
| Parking, gate hours, camping, contacts → `notes` | back matter |

## 3. Where the parsed data goes

Write a **new** file, `fairYYYY.json`, beside `fair2026.json`. Keep the old year's
file — it costs nothing and it's the only record of what was published.

Then point the loader at it — item 2 of the five:

```swift
// ScheduleStore.swift:24
init(resourceName: String = "fair2027") {   // was "fair2026"
```

The old file stays in the bundle and stays harmless: nothing loads it once the
default changes. Do **not** delete it, and do **not** try to make the app pick a
file dynamically — one default, changed once a year, is the whole design.

The top-level keys outside `events` carry real weight. Copy them forward and
change only what the new book actually changed:

```json
{
  "fairName": "Lincoln County Fair & Rodeo",
  "year": 2027,                      ← drives the "that's a wrap" copy
  "timeZoneIdentifier": "America/Denver",
  "location": { "name": "Afton", "latitude": 42.7255, "longitude": -110.9316,
                "address": "Lincoln County Fairgrounds, Afton, WY 83110" },
  "venues": [ … ], "events": [ … ], "notes": [ … ]
}
```

- **`location`** is what the Weather tab geocodes. The fairgrounds have not moved.
  Leave the coordinates alone — they resolve to NWS gridpoint RIW 32,105 at zero
  distance.
- **`timeZoneIdentifier`** stays `America/Denver`. It drives day grouping; change
  it and every event lands on the wrong day.
- **`venues`** is a lookup table for the detail screen, not a display list. Add new
  venues the book introduces; keep the old ones even if unused this year.

## 4. The schema

Every event takes this shape. **Do not restructure it.** If the book gives you
something new, add it as an optional field and default it to nil.

```json
{
  "id": "fri-rodeo-night-2",
  "title": "Rodeo — Night Two",
  "start": "2027-08-06T19:00:00-06:00",
  "end": "2027-08-06T22:00:00-06:00",
  "venue": "Grandstand",
  "category": "rodeo",
  "performerRole": null,
  "details": "Gates open at 6:00.",
  "tickets": [
    { "label": "Adult", "price": 15, "note": null },
    { "label": "Under 6", "price": null, "note": "Free with a paying adult" }
  ],
  "ticketURL": null
}
```

Rules that will bite you if you break them:

- **`start` / `end`** — ISO 8601 with an explicit offset, no fractional seconds.
  August in Wyoming is `-06:00` (MDT). A malformed date fails the whole file.
- **`end` may be null.** Such events are treated as one hour long when deciding
  what's "happening now". Set an explicit end for anything long-running (exhibit
  hall hours, carnival) or it drops off the Now tab early.
- **`id` must be unique** and is the key for starred events *and their scheduled
  notifications*. Changing an id after someone has starred it silently unstars it
  and orphans its reminder.
- **Prefix every new year's ids with the year** — `2027-fri-rodeo-night-2`, not
  `fri-rodeo-night-2`. The 2026 ids have no prefix, and this is the one way a
  rollover can silently corrupt a feature it never touched: stars live in
  `UserDefaults` under `starredEventIDs` and survive app updates, so a 2027 event
  that happens to reuse a 2026 id arrives **already starred**, with a reminder
  scheduled for an event the user never picked. The fair reuses event names year
  over year, so collisions are likely, not hypothetical. Year-prefixing makes every
  2027 id a miss against the stored 2026 set, which is the correct clean slate.
  `EventReminders.reconcile` then drops the orphaned 2026 notifications on its own.
- **`venue`** must match a `venues[].name` exactly or the detail screen won't find
  its description.
- **`price: null`** renders as "Free", not "$0".
- **`category`** is one of `rodeo`, `grandstand`, `livestock`, `exhibit`, `music`,
  `food`, `kids`, `contest`, `general`. Drives the icon only.
- **`performerRole`** — see below.
- **`notes`** appear behind the info button on the Schedule tab.
- **Adding an optional field is the only safe way to extend this.** If the 2027
  book carries something the schema has no room for, add it as an optional on
  `FairEvent` defaulted to nil — every 2026 event then still decodes. And if it
  holds text a user might type, add it to `ScheduleView.matches()` in the same
  edit, or it silently won't be searchable (this has already happened once).

## 5. Performer roles — the part the brochure won't finish

`performerRole` is the italic line under a performer's name ("Comedy Hypnotist",
"Stunt Dog Show"). The fair book mostly does **not** state it. In 2026 only three
acts carried it, and only because it was baked into the printed title
("Hypnotist, Richard Baker"). Everything else was a bare name.

The order of resort:

1. **The brochure.** If the printed title embeds the act, split it: title becomes
   the name, the descriptor becomes `performerRole`. Use the book's own word.
2. **The fair's own entertainment pages.** These carried a one-line description of
   every Big Top act in 2026 and are the best source:
   - <https://www.lincolncountyfair.info/p/fair-fun/big-top-entertainment>
   - <https://www.lincolncountyfair.info/p/fair-fun/tiny-top-entertainment>
3. **Web search on the performer's own site.** Next year's lineup will be new
   people, so expect to do this. Search the act name plus "fair" or "entertainer".
   Booking agency and personal sites are reliable; confirm it's the right person
   before writing it in.
4. **Leave it null.** Absent renders nothing, which is correct. A wrong label on a
   real performer in an app people read at the fairgrounds is worse than a blank.

Keep the value short and title-cased — it sits on one line in a list row.

**Say which ones you couldn't source.** Don't quietly guess.

Two things worth checking while you're on those pages:

- **Acts on the website that aren't in the book.** In 2026 the site listed
  Pick & Hammer, Makayla Renee, Peter Irish, The Everly Set, Roy McCoy, and a
  mariachi band — none of which were in the transcribed schedule.
- **Name spellings that disagree.** The 2026 book printed "Richard Baker"; the
  fair's site says "Richard Barker". Flag conflicts, don't silently pick one.

## 6. Validate before building

Faster than waiting for a simulator launch to tell you the JSON is bad:

```bash
cd "2026 Lincoln Co Fair"
python3 - <<'EOF'
import json, datetime, collections, glob
YEAR = 2027
d = json.load(open(f'fair{YEAR}.json'))

assert d['year'] == YEAR, f"top-level year is {d['year']}"
assert d['timeZoneIdentifier'] == 'America/Denver'

ids = [e['id'] for e in d['events']]
dupes = [k for k, v in collections.Counter(ids).items() if v > 1]
assert not dupes, f"duplicate ids: {dupes}"

# Year-prefix every id, and prove no id collides with a prior year's —
# a collision silently inherits that year's stars and reminders.
unprefixed = [i for i in ids if not i.startswith(f"{YEAR}-")]
assert not unprefixed, f"ids missing the {YEAR}- prefix: {unprefixed[:5]}"
for old in glob.glob('fair*.json'):
    if old.endswith(f'{YEAR}.json'): continue
    clash = set(ids) & {e['id'] for e in json.load(open(old))['events']}
    assert not clash, f"ids collide with {old}: {sorted(clash)[:5]}"

cats = {"rodeo","grandstand","livestock","exhibit","music","food","kids","contest","general"}
venues = {v['name'] for v in d['venues']}
for e in d['events']:
    assert e['category'] in cats, f"bad category on {e['id']}"
    assert e['venue'] in venues, f"venue not defined: {e['venue']}"
    assert e['start'].endswith('-06:00'), f"not MDT: {e['id']}"
    s = datetime.datetime.fromisoformat(e['start'])
    assert s.year == YEAR, f"wrong year on {e['id']}"
    if e['end']:
        assert datetime.datetime.fromisoformat(e['end']) > s, f"end before start: {e['id']}"

days = collections.Counter(datetime.datetime.fromisoformat(e['start']).date() for e in d['events'])
print(f"OK — {len(ids)} events over {len(days)} days")
for k in sorted(days): print("  ", k, days[k])
EOF
```

## 7. The three navigation titles

The only hardcoded year left in Swift. Three identical strings, one per tab:

```
NowView.swift:31        .navigationTitle("2026 Lincoln Co Fair")
ScheduleView.swift:34   .navigationTitle("2026 Lincoln Co Fair")
WeatherView.swift:36    .navigationTitle("2026 Lincoln Co Fair")
```

Verify you got all three and nothing else:

```bash
grep -rn "2026" --include="*.swift" .
```

After the edit that grep should return only two lines, both harmless and both
correct to leave alone: a doc comment in `FairModels.swift` and the sample date
inside the decode-failure message in `ScheduleStore.swift`.

(A one-time improvement, if you want to retire this step forever: these could read
`book.year` from the JSON. Do it as its own change, not folded into a rollover.)

## 8. The app icon

The icon is generated, not drawn — it spells out the year, so it needs the two
digits changed. Regenerate rather than editing pixels:

```bash
cat > /tmp/icon.svg <<'SVG'
<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">
  <rect width="1024" height="1024" fill="#14532D"/>
  <g fill="#FFFFFF" font-family="Helvetica" font-weight="bold" text-anchor="middle">
    <text x="512" y="320" font-size="272">LCWY</text>
    <text x="512" y="880" font-size="660">27</text>
  </g>
</svg>
SVG
rsvg-convert -w 1024 -h 1024 /tmp/icon.svg \
  -o "2026 Lincoln Co Fair/Assets.xcassets/AppIcon.appiconset/AppIcon.png"
```

`rsvg-convert` is MacPorts (`/opt/local/bin`). The font sizes are tuned so neither
line touches the edges — iOS masks the corners, and text at the full nominal
percentage gets clipped. Change the digits, not the geometry.

`Contents.json` already carries `"filename" : "AppIcon.png"` on the universal
entry. Leave the dark and tinted slots empty; iOS derives those.

## 9. Then check the rest

- Re-read the **Known data caveats** table below and redo those judgement calls
  against the new book rather than copying last year's answers forward. Last
  year's answers are recorded so you can see what was decided, not so you can
  inherit it.
- Work the **Verification** checklist at the bottom with the clock frozen inside
  the new fair's run. The date-dependent states are the ones a rollover breaks.

---

## Constraints

**No dependencies.** No SPM, no CocoaPods. Foundation, SwiftUI, UIKit, Charts,
UserNotifications.

**Don't swap the weather provider.** `api.weather.gov` is keyless and correct for
Wyoming. It needs a `User-Agent` identifying the app or it 403s — that constant is
in `WeatherService.swift`. The Afton coordinates resolve to gridpoint RIW 32,105
at zero distance; they don't need adjusting.

**The colour system is deliberate.** Newsprint background, timber green, wheat
gold for prices. **Barn red (`FairTheme.live`) is reserved for `LiveRibbon` and
nothing else.** `FairTheme.sky` is rain, `FairWx` is the weather value scale
ported from Weather Capt — its breakpoints are Weather Capt's and shouldn't drift.

**Search must cover every field a user would type.** `ScheduleView.matches()` —
when you add a text field to `FairEvent`, add it there too. This broke once:
moving "Hypnotist" out of the title into `performerRole` made it unsearchable.

## Known data caveats

Transcription decisions, not bugs. Confirm against the fair office before changing.

| Item | Status |
|---|---|
| Grandstand seating tiers | The book prints four bare prices per night with no seating labels. Recorded as Tier 1–4 ascending. |
| Rodeo Repeater price | Book contradicts itself: $49 on p. 6, $50 on p. 7. Arithmetic favors $50, which is what's in the file. |
| Grandstand end times | Not published. Estimated at 3 hours so events don't vanish from the Now tab at 8pm. |
| Five livestock events | Book schedules them as "following Goat" etc. Estimated starts, book wording preserved in `details`. |
| Tiny Top 6:30 row | Decorative text overlaps the grid in the source PDF. Slots omitted. |
| Friday rodeo billed "PCRA" | Transcribed as printed. Probably a typo for PRCA. |
| "Richard Baker" | Book's spelling. The fair's website says "Barker". Unresolved. |

## Verification

Outside the fair's run the Now tab looks identical to an empty screen, so freeze
the clock:

```swift
let store = ScheduleStore()
store.overrideNow(ISO8601DateFormatter().date(from: "2026-08-06T19:30:00-06:00")!)
```

- [ ] JSON decodes — no error banner on any tab
- [ ] Weather card populates; pull-to-refresh re-fetches
- [ ] Opening straight onto Schedule still fills the day forecast card
- [ ] Airplane mode: schedule renders, weather shows the offline message, no hang
- [ ] Frozen mid-rodeo: the NOW ribbon shows in barn red
- [ ] Frozen an hour before: rodeo under "Starting soon" with a countdown
- [ ] Frozen late at night: empty-state note, not a blank screen
- [ ] Frozen before/after the fair: "opens in N days" / "that's a wrap"
- [ ] Day picker shows every day and auto-scrolls to today
- [ ] Search finds a performer by name, by role, and by venue
- [ ] Free events render "Free", not "$0" — check the Parade and Family Movie Night
- [ ] Starring persists across a cold launch
- [ ] Starring schedules a reminder; unstarring cancels it
- [ ] Info button opens the sheet with its collapsible notes
- [ ] Dark mode legible on all four tabs
- [ ] Dynamic Type at XXL doesn't clip event rows

After a rollover, add these four:

- [ ] No stale stars — install over the previous year's build, star nothing, and
      confirm the Schedule tab shows zero starred events (this is the id-collision
      check from §4, and it only reproduces on an upgrade, never a clean install)
- [ ] Notification Settings shows no reminders for events that no longer exist
- [ ] All three tab titles read the new year
- [ ] Home screen icon reads the new two digits and still says "LCWY Fair"

## Still open

`project.yml` is dead weight from an XcodeGen setup that was never used — it
describes a folder layout that doesn't exist. Not yet built: home screen widget,
fairgrounds map (`Venue` carries optional lat/lon for it), remote schedule
updates, iPad layout.
