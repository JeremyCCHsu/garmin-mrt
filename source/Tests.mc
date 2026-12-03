import Toybox.Lang;
import Toybox.Test;

// Checked against the official website's pages for the bundled dates.
(:test)
module Tests {
    // Epoch seconds for a Taipei time in December 2026.
    function at(day as Number, hour as Number, minute as Number) as Number {
        return 1796054400 + (day - 1) * 86400 + hour * 3600 + minute * 60;
    }

    function clocks(from as Number, to as Number, now as Number) as String {
        var trains = new Timetable().next(from, to, now, 3);
        var s = "";
        for (var i = 0; i < trains.size(); i++) {
            s += trains[i].clock + "/" + trains[i].type + (trains[i].airportOnly ? "! " : " ");
        }
        return s;
    }

    (:test)
    function weekdayMorning(logger as Test.Logger) as Boolean {
        Seed.install();
        var s = clocks(Stations.LINKOU, Stations.TAIPEI, at(4, 7, 31));
        logger.debug(s);
        return s.equals("07:36/3 07:40/5 07:45/3 ");
    }

    (:test)
    function afterMidnightThenTomorrow(logger as Test.Logger) as Boolean {
        Seed.install();
        // 00:05 on Sat still belongs to Friday's service; then Saturday's first trains.
        var s = clocks(Stations.LINKOU, Stations.HSR, at(5, 0, 5));
        logger.debug(s);
        return s.equals("00:09/4! 06:11/3 06:26/3 ");
    }

    (:test)
    function uncoveredDateIsEstimated(logger as Test.Logger) as Boolean {
        Seed.install();
        var t = new Timetable();
        return t.next(Stations.LINKOU, Stations.TAIPEI, at(4 + 140, 7, 31), 3).size() == 3 && t.estimated;
    }

    (:test)
    function nearestStation(logger as Test.Logger) as Boolean {
        return Stations.nearest(null) == Stations.LINKOU
            && Stations.nearest([25.0478d, 121.5170d] as Array<Double>) == Stations.TAIPEI
            && Stations.nearest([25.0130d, 121.2150d] as Array<Double>) == Stations.HSR
            && Stations.nearest([180.0d, 180.0d] as Array<Double>) == Stations.LINKOU;
    }
}
