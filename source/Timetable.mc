import Toybox.Lang;
import Toybox.Time;
import Toybox.Time.Gregorian;

(:glance)
class Train {
    var wait as Number;       // minutes from now
    var clock as String;      // "HH:MM", Taipei time
    var type as Char;         // '1'..'5', see tools/fetch_timetable.py
    var airportOnly as Boolean; // ends at the airport, before the page's destination

    function initialize(w as Number, minute as Number, t as Char, a as Boolean) {
        wait = w;
        var m = minute + 300;
        clock = ((m / 60) % 24).format("%02d") + ":" + (m % 60).format("%02d");
        type = t;
        airportOnly = a;
    }
}

// A service day runs 05:00-05:00 Taipei time, whatever timezone the watch is
// in, so trains after midnight belong to the previous date as on the website.
(:glance)
class Timetable {
    var estimated as Boolean = false; // today's date is not covered by our data

    private var _days as Dictionary = {};

    function initialize() {
        reload();
    }

    function reload() as Void {
        _days = Store.days();
    }

    // Last date covered, as "MM/DD", or "" if there is no data.
    function validTo() as String {
        var last = 0;
        var keys = _days.keys();
        for (var i = 0; i < keys.size(); i++) {
            var n = (keys[i] as String).toNumber();
            if (n != null && n > last) {
                last = n;
            }
        }
        return last == 0 ? "" : (last / 100 % 100).format("%02d") + "/" + (last % 100).format("%02d");
    }

    // Next `count` trains from station `from` in the direction of station `to`;
    // with `stopping`, only those that call at `to`.
    function next(from as Number, to as Number, now as Number, count as Number, stopping as Boolean) as Array<Train> {
        var trains = [] as Array<Train>;
        var t = now + 3 * 3600; // +8 h timezone, -5 h service-day start
        var day = t / 86400;
        var minute = t % 86400 / 60;
        estimated = false;
        // Today, then tomorrow's first trains once today's run out.
        for (var d = 0; d < 2 && trains.size() < count; d++) {
            var id = scheduleFor(day + d);
            var pair = id == null ? null : Store.station(id, from);
            if (pair == null) {
                continue;
            }
            var s = pair[to < from ? 0 : 1].toCharArray();
            for (var i = 0; i + 2 < s.size() && trains.size() < count; i += 3) {
                var m = digit(s[i]) * 36 + digit(s[i + 1]);
                var wait = m + d * 1440 - minute;
                if (wait >= 0 && (!stopping || callsAt(s[i + 2], to, to < from))) {
                    trains.add(new Train(wait, m, s[i + 2], endsBefore(s[i + 2], from, to)));
                }
            }
        }
        return trains;
    }

    // Types 1 (southbound) and 4 (both ways) terminate at the airport: A13
    // southbound, A12 northbound. No other type stops short.
    private function endsBefore(type as Char, from as Number, to as Number) as Boolean {
        if (to > from) {
            return (type == '1' || type == '4') && to > 12;
        }
        return type == '4' && to < 11;
    }

    // Stopping patterns by type; checked against the official timetable data.
    function callsAt(type as Char, n as Number, northbound as Boolean) as Boolean {
        switch (type) {
            case '1': // A1 A3 A8 A12 A13
                return n == 0 || n == 2 || n == 7 || n == 11 || n == 12;
            case '2': // the same, A18 and A21
                return n == 0 || n == 2 || n == 7 || n == 11 || n == 12 || n == 17 || n == 20;
            case '4': // all stops, but ends at the airport
                return northbound ? n >= 11 : n <= 12;
            case '5': // A21 A18 A13 A12, then A9 to A1
                return n <= 8 || n == 11 || n == 12 || n == 17 || n == 20;
        }
        return true;
    }

    private function digit(c as Char) as Number {
        var n = c.toNumber();
        return n >= 97 ? n - 87 : n - 48; // 'a'..'z' or '0'..'9'
    }

    // Outside the covered dates, borrow the closest same weekday.
    private function scheduleFor(day as Number) as String? {
        var id = _days[dateKey(day)];
        for (var w = 7; id == null && w <= 364; w += 7) {
            id = _days[dateKey(day - w)];
            if (id == null) {
                id = _days[dateKey(day + w)];
            }
            if (id != null) {
                estimated = true;
            }
        }
        return id as String?;
    }

    private function dateKey(day as Number) as String {
        var g = Gregorian.utcInfo(new Time.Moment(day * 86400), Time.FORMAT_SHORT);
        return g.year.format("%04d") + (g.month as Number).format("%02d") + g.day.format("%02d");
    }
}
