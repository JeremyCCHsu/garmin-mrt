# Airport MRT (桃園機場捷運) for Forerunner 965

Shows the next three trains from the closest station (Linkou if there is no position).
Page 1: to Taipei Main Station. Page 2: to Taoyuan HSR. Swipe or UP/DOWN to switch,
START to refresh position and timetable.
The last page adds a route: START, pick the origin, pick the destination. Each route (up to 8) gets
its own page, lists only trains that stop at the destination, and stays until deleted (hold UP on it). English and Traditional Chinese, following the watch language.

Purple bar = express, blue bar = local. An orange **Airport / 到機場** label means the
train ends at the airport and does *not* reach the page's destination.
Times are scheduled, not live.

The top line shows where the station came from: GPS OK, Last fix (no new fix within 60 s) or
No GPS (Linkou). The bottom line is only about the timetable.

The app also has a glance; it lists only trains that reach the named destination.

## How it works

    tymetro.com.tw --(daily GitHub Action)--> GitHub Pages --(Garmin Connect on phone)--> watch

- `tools/fetch_timetable.py` condenses the official per-date pages (22 pages, ~250 KB each, per day)
  into one ~11 KB file per *distinct* schedule plus a date -> schedule index. Holidays come from the website.
- The watch checks the small index when opened (if > 12 h old) and in the background, and downloads
  only schedules it lacks. No custom phone app: Garmin Connect relays the requests.
- Each station is a separate Storage record, so about 1 KB of timetable is in RAM at a time.
- A timetable is bundled in the app, so it works with no hosting until that copy runs out ("Valid to").
  After that it borrows the same weekday and shows "Estimated".

## Install on the watch

    make build          # creates bin/airmrt.prg (and a signing key if there is none)

Copy `bin/airmrt.prg` to `GARMIN/Apps/` over USB (macOS needs an MTP tool such as OpenMTP).
`make test` runs the unit tests in the simulator; `make seed` refreshes the bundled timetable.

## Daily updates

Already on for this repository: https://jeremycchsu.github.io/garmin-mrt/index.json
To host your own copy:

1. Push this folder to a **public** GitHub repository (free Pages needs public).
2. Settings > Pages > Source: **GitHub Actions**. Then Actions > Update timetable > Run workflow.
3. Put `https://<user>.github.io/<repo>` in `BaseUrl` in `resources/settings/properties.xml`,
   `make build`, and copy the app again. (Settings of sideloaded apps cannot be edited from the phone.)

Any HTTPS host that serves `docs/` with a JSON content type works too.

Timetable: Taoyuan Metro Corporation. Station coordinates: OpenStreetMap contributors (ODbL).
