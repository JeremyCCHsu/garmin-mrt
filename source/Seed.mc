import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

// Copies the timetable bundled with the app into Storage on first launch, or
// after installing a build whose bundled copy is newer than the stored one.
module Seed {
    function install() as Void {
        var index = WatchUi.loadResource(Rez.JsonData.SeedIndex) as Dictionary;
        if ((index["gen"] as Number) <= Store.number("gen")) {
            return;
        }
        var schedules = WatchUi.loadResource(Rez.JsonData.SeedSchedules) as Dictionary;
        var ids = schedules.keys();
        for (var i = 0; i < ids.size(); i++) {
            Store.saveSchedule(ids[i] as String, schedules[ids[i]] as Array);
        }
        Store.saveIndex(index);
    }
}
