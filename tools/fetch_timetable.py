#!/usr/bin/env python3
"""Turn the Taoyuan Metro website's per-date timetables into compact JSON.

Output (static files, host anywhere over HTTPS):
  index.json        {"gen": epoch, "days": {"20261204": "<id>", ...}}
  s/<id>.json       [[up, down], ...]  one pair per station, A1..A22 order

<id> is a hash of the schedule, so identical days share one file and the watch
only downloads a schedule it has never seen.

up = towards A1, down = towards A22. Each is a string with 3 chars per train:
  2 chars  base-36 minutes after 05:00 of the service day (00:10 -> 19h10m)
  1 char   train type, the site's "desNN" class (see TYPES)

Standard library only.
"""
import argparse, datetime as dt, hashlib, json, pathlib, re, sys, time
import urllib.request

BASE = "https://www.tymetro.com.tw/tymetro-new/tw/_pages/travel-guide/timetable-"
STATIONS = ["A1", "A2", "A3", "A4", "A5", "A6", "A7", "A8", "A9", "A10", "A11",
            "A12", "A13", "A14a", "A15", "A16", "A17", "A18", "A19", "A20",
            "A21", "A22"]
# 1 express (A1-A13)  2 peak express via A18, A21  3 commuter
# 4 extra commuter that ends at the airport  5 peak skip-stop commuter
TYPES = "12345"
# Every service starts, ends or stops at one of these, so two dates on which
# these three pages match are treated as the same schedule.
PROBES = ["A1", "A13", "A22"]
DIGITS = "0123456789abcdefghijklmnopqrstuvwxyz"
TAIPEI = dt.timezone(dt.timedelta(hours=8))


def fetch(station, date):
    req = urllib.request.Request(BASE + station, headers={
        "Cookie": f"tymetro_new_chdate={date.isoformat()}",
        "User-Agent": "Mozilla/5.0 (timetable-sync)"})
    for attempt in range(4):
        try:
            with urllib.request.urlopen(req, timeout=60) as r:
                html = r.read().decode("utf-8", "replace")
            break
        except OSError:
            if attempt == 3:
                raise
            time.sleep(5 * (attempt + 1))
    time.sleep(0.3)  # be polite
    # The site silently falls back to today if it rejects the cookie.
    picked = re.search(r'id="timetable_date"[^>]*\bvalue="([^"]*)"', html)
    if not picked or picked[1] != date.isoformat():
        raise ValueError(f"{station} {date}: page is for {picked and picked[1]}")
    return html


def parse(html, where=""):
    """Return [up, down], each a sorted list of (minutes after 05:00, type)."""
    result = []
    for direction in ("up", "down"):
        body = re.search(rf'<tbody class="{direction}">(.*?)</tbody>', html, re.S)
        if not body:
            raise ValueError(f"{where}: no '{direction}' table; site layout changed?")
        trains = []
        for row in re.findall(r"<tr>(.*?)</tr>", body[1], re.S):
            hour = int(re.search(r'<th scope="row">\s*(\d+)', row)[1])
            cells = re.findall(r'class="\w*span des0(\d)"[^>]*>\s*<i[^>]*>\s*(\d\d)', row)
            if len(cells) != len(re.findall(r"<i[ >]", row)):
                raise ValueError(f"{where}: unrecognised train cell in hour {hour}")
            for kind, minute in cells:
                if kind not in TYPES:
                    raise ValueError(f"{where}: unknown train type des0{kind}")
                trains.append((((hour - 5) % 24) * 60 + int(minute), kind))
        result.append(sorted(trains))
    return result


def encode(trains):
    return "".join(DIGITS[m // 36] + DIGITS[m % 36] + kind for m, kind in trains)


def get(station, date):
    return parse(fetch(station, date), f"{station} {date}")


def fix_mislabelled(table):
    """Relabel "commuter" trains that skip the next station as type 2.

    The site marks the first northbound train (A22 05:33) as an all-stops
    commuter, yet it runs A22-A21-A18-A13 and is an express from A13 on. The
    watch relies on the type to know where a train stops. Works back from the
    destination so that the correction carries to every earlier station.
    """
    last = len(table) - 1
    for direction, step, order in ((0, -1, range(2, last + 1)),
                                   (1, 1, range(last - 2, -1, -1))):
        for n in order:
            ahead = [m for m, kind in table[n + step][direction] if kind == "3"]
            table[n][direction] = [
                (m, "2" if kind == "3" and not any(0 < a - m <= 12 for a in ahead) else kind)
                for m, kind in table[n][direction]]


def build(start, days):
    index, schedules, by_probe = {}, {}, {}
    for n in range(days):
        date = start + dt.timedelta(days=n)
        probe = {s: get(s, date) for s in PROBES}
        if not any(d for pair in probe.values() for d in pair):
            print(f"{date}: not published yet, stopping", file=sys.stderr)
            break
        key = json.dumps(probe)
        if key not in by_probe:
            table = [probe.get(s) or get(s, date) for s in STATIONS]
            fix_mislabelled(table)
            table = [[encode(d) for d in pair] for pair in table]
            for s, (up, down) in zip(STATIONS, table):
                if (s != "A1" and len(up) < 90) or (s != "A22" and len(down) < 90):
                    raise ValueError(f"{s} {date}: suspiciously few trains")
            blob = json.dumps(table, separators=(",", ":"))
            by_probe[key] = hashlib.sha256(blob.encode()).hexdigest()[:8]
            schedules[by_probe[key]] = table
        index[date.strftime("%Y%m%d")] = by_probe[key]
        print(date, date.strftime("%a"), by_probe[key], file=sys.stderr)
    if not index:
        raise ValueError("no timetable found")
    return {"gen": int(time.time()), "days": index}, schedules


def dump(path, obj):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(obj, separators=(",", ":")))


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--days", type=int, default=14)
    ap.add_argument("--out", type=pathlib.Path, help="directory for hosted files")
    ap.add_argument("--seed", type=pathlib.Path,
                    help="directory for the copy bundled into the watch app")
    args = ap.parse_args()
    # The site only offers today onwards.
    index, schedules = build(dt.datetime.now(TAIPEI).date(), args.days)
    if args.out:
        for sid, table in schedules.items():
            dump(args.out / "s" / f"{sid}.json", table)
        for old in (args.out / "s").glob("*.json"):
            if old.stem not in schedules:
                old.unlink()
        dump(args.out / "index.json", index)
    if args.seed:
        dump(args.seed / "seed_index.json", index)
        dump(args.seed / "seed_schedules.json", schedules)


if __name__ == "__main__":
    main()
