import Toybox.Application;
import Toybox.Lang;
import Toybox.Time;

// On-flash layout. Each station is its own record so that showing one station
// never loads the whole day into RAM.
//   "days"       {"20261204" => schedule id}
//   "gen"        when the server generated "days" (epoch seconds)
//   "synced"     last successful download (epoch seconds)
//   "have"       ids of the schedules completely stored
//   "<id>.<n>"   [up, down] strings for station n; format: tools/fetch_timetable.py
(:background, :glance)
module Store {
    const STATION_COUNT = 22;

    function number(key as String) as Number {
        var v = Application.Storage.getValue(key);
        return v instanceof Number ? v : 0;
    }

    function days() as Dictionary {
        var v = Application.Storage.getValue("days");
        return v instanceof Dictionary ? v : {};
    }

    function have() as Array<String> {
        var v = Application.Storage.getValue("have");
        return v instanceof Array ? v as Array<String> : [] as Array<String>;
    }

    function station(id as String, n as Number) as Array<String>? {
        var v = Application.Storage.getValue(id + "." + n);
        return v instanceof Array ? v as Array<String> : null;
    }

    // Returns false if the table is malformed.
    function saveSchedule(id as String, table as Array) as Boolean {
        if (table.size() != STATION_COUNT) {
            return false;
        }
        for (var n = 0; n < STATION_COUNT; n++) {
            Application.Storage.setValue(id + "." + n, table[n] as Array<String>);
        }
        var ids = have();
        if (ids.indexOf(id) < 0) {
            ids.add(id);
            Application.Storage.setValue("have", ids);
        }
        return true;
    }

    // Call only once every schedule in `index` is stored, so "days" never
    // points at missing data even if a download is cut off half way.
    function saveIndex(index as Dictionary) as Void {
        var days = index["days"] as Dictionary<String, String>;
        Application.Storage.setValue("days", days);
        Application.Storage.setValue("gen", index["gen"] as Number);

        var used = days.values();
        var ids = have();
        var keep = [] as Array<String>;
        var drop = [] as Array<String>;
        for (var i = 0; i < ids.size(); i++) {
            (used.indexOf(ids[i]) >= 0 ? keep : drop).add(ids[i]);
        }
        Application.Storage.setValue("have", keep);
        for (var i = 0; i < drop.size(); i++) {
            for (var n = 0; n < STATION_COUNT; n++) {
                Application.Storage.deleteValue(drop[i] + "." + n);
            }
        }
    }
}
