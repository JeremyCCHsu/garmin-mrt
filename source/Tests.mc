import Toybox.Lang;
import Toybox.Test;

// Checked against the official website's pages for the bundled dates.
(:test)
module Tests {
    // Epoch seconds for a Taipei time in December 2026.
    function at(day as Number, hour as Number, minute as Number) as Number {
        return 1796054400 + (day - 1) * 86400 + hour * 3600 + minute * 60;
    }

    function clocks(from as Number, to as Number, now as Number, stopping as Boolean) as String {
        var trains = new Timetable().next(from, to, now, 3, stopping);
        var s = "";
        for (var i = 0; i < trains.size(); i++) {
            s += trains[i].clock + "/" + trains[i].type + (trains[i].airportOnly ? "! " : " ");
        }
        return s;
    }

    (:test)
    function weekdayMorning(logger as Test.Logger) as Boolean {
        Seed.install();
        var s = clocks(Stations.LINKOU, Stations.TAIPEI, at(4, 7, 31), false);
        logger.debug(s);
        return s.equals("07:36/3 07:40/5 07:45/3 ");
    }

    (:test)
    function afterMidnightThenTomorrow(logger as Test.Logger) as Boolean {
        Seed.install();
        // 00:05 on Sat still belongs to Friday's service; then Saturday's first trains.
        var s = clocks(Stations.LINKOU, Stations.HSR, at(5, 0, 5), false);
        logger.debug(s);
        return s.equals("00:09/4! 06:11/3 06:26/3 ");
    }

    (:test)
    function uncoveredDateIsEstimated(logger as Test.Logger) as Boolean {
        Seed.install();
        var t = new Timetable();
        return t.next(Stations.LINKOU, Stations.TAIPEI, at(4 + 140, 7, 31), 3, false).size() == 3 && t.estimated;
    }

    (:test)
    function savedRouteSkipsNonStoppingTrains(logger as Test.Logger) as Boolean {
        Seed.install();
        // A1 to A9 at 18:09: the 18:15 express does not call at Linkou.
        var a = clocks(0, 8, at(4, 18, 9), true);
        // A18 to A15 at 05:40: the 05:47 runs non-stop to A13.
        var b = clocks(17, 14, at(4, 5, 40), true);
        var c = clocks(17, 12, at(4, 5, 40), true);
        logger.debug(a + "| " + b + "| " + c);
        return a.equals("18:19/4 18:23/3 18:34/4 ") && b.find("06:02/3") == 0 && c.find("05:47/2") == 0;
    }

    (:test)
    function routesAreStoredAndDeleted(logger as Test.Logger) as Boolean {
        var before = Routes.all();
        Routes.save([] as Array<Array<Number>>);
        var ok = Routes.add(8, 0) == 0 && Routes.add(0, 8) == 1 && Routes.add(8, 0) == 0;
        Routes.remove(0);
        ok = ok && Routes.all().size() == 1 && Routes.all()[0][0] == 0 && Routes.all()[0][1] == 8;
        Routes.save(before);
        return ok;
    }

    (:test)
    function nearestStation(logger as Test.Logger) as Boolean {
        return Stations.nearest(null) == Stations.LINKOU
            && Stations.nearest([25.0478d, 121.5170d] as Array<Double>) == Stations.TAIPEI
            && Stations.nearest([25.0130d, 121.2150d] as Array<Double>) == Stations.HSR
            && Stations.nearest([180.0d, 180.0d] as Array<Double>) == Stations.LINKOU;
    }
}
