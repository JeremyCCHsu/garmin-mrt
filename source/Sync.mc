import Toybox.Application;
import Toybox.Background;
import Toybox.Communications;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;

// Downloads index.json, then only the schedules we do not have yet. Requests
// travel over Bluetooth through the Garmin Connect app on the phone.
(:background)
class Sync {
    private var _done as Method(ok as Boolean) as Void;
    private var _index as Dictionary = {};
    private var _pending as Array<String> = [] as Array<String>;

    static function baseUrl() as String {
        var v = Application.Properties.getValue("BaseUrl");
        return v instanceof String ? v : "";
    }

    static function isDue(maxAgeHours as Number) as Boolean {
        return baseUrl().length() > 0
            && Time.now().value() - Store.number("synced") > maxAgeHours * 3600;
    }

    function initialize(done as Method(ok as Boolean) as Void) {
        _done = done;
    }

    function start() as Void {
        get("/index.json", method(:onIndex));
    }

    function onIndex(code as Number, data as Dictionary or String or Null) as Void {
        if (code != 200 || !(data instanceof Dictionary)
                || !(data["days"] instanceof Dictionary) || !(data["gen"] instanceof Number)) {
            _done.invoke(false);
            return;
        }
        _index = data;
        var have = Store.have();
        var ids = (data["days"] as Dictionary).values();
        for (var i = 0; i < ids.size(); i++) {
            var id = ids[i] as String;
            if (have.indexOf(id) < 0 && _pending.indexOf(id) < 0) {
                _pending.add(id);
            }
        }
        next();
    }

    function onSchedule(code as Number, data as Dictionary or String or Null) as Void {
        var table = data as Object?; // a JSON array at runtime, which the API type omits
        if (code != 200 || !(table instanceof Array)
                || !Store.saveSchedule(_pending[0], table as Array)) {
            _done.invoke(false);
            return;
        }
        _pending = _pending.slice(1, null);
        next();
    }

    private function next() as Void {
        if (_pending.size() > 0) {
            get("/s/" + _pending[0] + ".json", method(:onSchedule));
            return;
        }
        Store.saveIndex(_index);
        Application.Storage.setValue("synced", Time.now().value());
        _done.invoke(true);
    }

    private function get(path as String,
            callback as Method(code as Number, data as Dictionary or String or Null) as Void) as Void {
        Communications.makeWebRequest(baseUrl() + path, null, {
            :method => Communications.HTTP_REQUEST_METHOD_GET,
            :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON
        }, callback);
    }
}

(:background)
class SyncService extends System.ServiceDelegate {
    private var _sync as Sync?;

    function initialize() {
        ServiceDelegate.initialize();
    }

    function onTemporalEvent() as Void {
        if (!Sync.isDue(17)) {
            Background.exit(null);
            return;
        }
        var sync = new Sync(method(:onDone));
        _sync = sync;
        sync.start();
    }

    function onDone(ok as Boolean) as Void {
        Background.exit(ok);
    }
}
