# Lincoln County Fair & Rodeo — iOS app

SwiftUI, iOS 17+, no backend. Two tabs: **Now** (current weather plus what's happening this hour) and **Schedule** (day picker, daily forecast, full listings with grandstand pricing).

## Setting up the Xcode project

1. New Xcode project → iOS → App. Interface **SwiftUI**, language **Swift**, product name `LincolnCountyFair`. Delete the generated `ContentView.swift` and `LincolnCountyFairApp.swift`.
2. Drag the `Models`, `Services`, `Views`, `Theme` folders and `LincolnCountyFairApp.swift` into the project. Check **Copy items if needed** and **Create groups**.
3. Drag `Resources/fair2026.json` in as well, and confirm it lands in **Target → Build Phases → Copy Bundle Resources**. If it isn't there the app will show a load error naming the file.
4. Set the deployment target to iOS 17.0 or later — the code uses the `@Observable` macro.
5. In `WeatherService.swift`, change `userAgent` to something that identifies you, e.g. `"LincolnCountyFairApp/1.0 (joe@yourdomain.com)"`. The National Weather Service rejects requests with a generic or missing User-Agent.

No `Info.plist` keys or entitlements are needed. Outbound HTTPS to `api.weather.gov` works without an ATS exception.

## The schedule data

`fair2026.json` is fully populated from *Fair_Book_Finial_4_26_26.pdf* — 120 events across July 31 to August 8, 2026, drawn from the Main Event Schedule (p. 6), Ticket Packages (p. 7), Complimentary Daily Entertainment (p. 8), Carnival hours (p. 9), and the Judging Schedule (p. 10). Reference material from elsewhere in the book is in `notes`, shown behind the info button on the Schedule tab.

### Things transcription had to decide

Five judgement calls are baked into the file. Each is recoverable by editing the JSON.

- **Grandstand seating tiers are unlabeled.** The book prints four prices per night (`$17 $19 $22 $25`) with no seating names anywhere. They're recorded as Tier 1 through Tier 4 in ascending order, with a note pointing at the fair site. The concert is the one night with named tiers, so those are used verbatim.
- **The Rodeo Repeater price contradicts itself.** Page 6 says $49, page 7 says $50. The arithmetic favors $50 — three GA nights at $17 + $20 + $20 is $57, and the page 7 graphic promises a $7 saving. The file uses $50 and the note records both.
- **No end times are published for grandstand nights.** They're set to three hours so events stay on the Now tab through the evening rather than vanishing at 8:00 pm.
- **Five livestock events are listed as "following" another show** rather than at a clock time. They carry estimated starts, with the book's exact wording in `details` so nobody is misled.
- **The Tiny Top 6:30 row was unreadable** — decorative text overlaps the grid. Those slots are omitted.

Each event takes this shape:

```json
{
  "id": "fri-rodeo-night-2",
  "title": "Rodeo — Night Two",
  "start": "2026-08-07T19:00:00-06:00",
  "end": "2026-08-07T22:00:00-06:00",
  "venue": "Grandstand",
  "category": "rodeo",
  "details": "Gates open at 6:00.",
  "tickets": [
    { "label": "Adult", "price": 15, "note": null },
    { "label": "Under 6", "price": null, "note": "Free with a paying adult" }
  ],
  "ticketURL": null
}
```

Rules worth knowing:

- **Dates** must be ISO 8601 with an explicit offset and no fractional seconds. August in Wyoming is `-06:00` (MDT). A malformed date fails the whole file, and the error message names the field.
- **`id`** must be unique across the file. It's the key for starred events, so changing an id after someone has starred that event silently unstars it.
- **`end`** may be `null`. Events without an end are treated as one hour long when deciding what's "happening now" — set an explicit end for anything long-running like exhibit hall hours, or it'll drop off the Now tab early.
- **`venue`** must match a name in the `venues` array exactly, or the detail screen won't find its description. The validator below catches this.
- **`price`** of `null` renders as "Free" rather than "$0".
- **`category`** is one of: `rodeo`, `grandstand`, `livestock`, `exhibit`, `music`, `food`, `kids`, `contest`, `general`. It drives the icon only.
- **`notes`** entries appear behind the info button on the Schedule tab. Title plus body, collapsed by default.

Days are derived automatically by grouping events, so there's no separate day list to keep in sync. Add an event on a new date and a new day chip appears.

## Validating the file before you build

Faster than waiting for a simulator launch to tell you the JSON is bad:

```bash
python3 - <<'EOF'
import json, datetime
d = json.load(open('Resources/fair2026.json'))
ids = [e['id'] for e in d['events']]
assert len(ids) == len(set(ids)), "duplicate event ids"
cats = {"rodeo","grandstand","livestock","exhibit","music","food","kids","contest","general"}
venues = {v['name'] for v in d['venues']}
for e in d['events']:
    assert e['category'] in cats, f"bad category on {e['id']}"
    assert e['venue'] in venues, f"venue not defined: {e['venue']}"
    s = datetime.datetime.fromisoformat(e['start'])
    if e['end']:
        assert datetime.datetime.fromisoformat(e['end']) > s, f"end before start: {e['id']}"
print(f"OK — {len(ids)} events")
EOF
```

## Testing the Now tab out of season

The Now tab is the hard one to test, since it looks identical to an empty screen in February. `ScheduleStore.overrideNow(_:)` freezes the clock:

```swift
let store = ScheduleStore()
store.overrideNow(ISO8601DateFormatter().date(from: "2026-08-06T19:30:00-06:00")!)
```

That lands mid-PRCA rodeo on Thursday. Drop it in a preview to see the live ribbon, the "starting soon" countdowns, and the rest-of-day list all populated at once.

## Notes on the weather

`api.weather.gov` is keyless and US-only. The flow is a one-time `/points/{lat},{lon}` lookup to resolve the gridpoint, cached for the session, then `/forecast/hourly` for the Now tab and `/forecast` for the daily strip. Responses are cached for 15 minutes; NWS only updates hourly, so polling harder just burns battery. Pull to refresh on the Now tab forces a fetch.

The coordinates in `location` are approximate for Afton. If the fairgrounds sit in a different NWS grid cell than what you get, adjust them — Star Valley's terrain means the gridpoint matters more here than it would on flat ground.

## Not built yet

Notifications, a home screen widget, and a fairgrounds map are all deliberately out of scope for v1. The `venues` array already carries optional lat/lon if you want to add a map later, and `InfoNote` is there for the parking/gate-hours material at the back of the book but isn't surfaced in any view yet.
