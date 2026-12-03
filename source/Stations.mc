import Toybox.Lang;
import Toybox.Position;
import Toybox.WatchUi;

(:glance)
module Stations {
    // Indexes into the A1..A22 order used everywhere (A14a sits after A13).
    const TAIPEI = 0;
    const LINKOU = 8;
    const HSR = 17;

    const CODES = ["A1", "A2", "A3", "A4", "A5", "A6", "A7", "A8", "A9", "A10", "A11", "A12", "A13", "A14a", "A15", "A16", "A17", "A18", "A19", "A20", "A21", "A22"] as Array<String>;

    // Latitude, longitude. Source: OpenStreetMap contributors (ODbL).
    const COORDS = [
        [25.04870, 121.51434], // A1
        [25.05466, 121.48281], // A2
        [25.06171, 121.45894], // A3
        [25.05921, 121.44579], // A4
        [25.05326, 121.43955], // A5
        [25.03335, 121.42296], // A6
        [25.04133, 121.38541], // A7
        [25.06047, 121.37080], // A8
        [25.06578, 121.36144], // A9
        [25.08081, 121.28478], // A10
        [25.08649, 121.26636], // A11
        [25.08050, 121.23840], // A12
        [25.07723, 121.23226], // A13
        [25.06918, 121.22063], // A14a
        [25.05581, 121.21065], // A15
        [25.03649, 121.21580], // A16
        [25.02410, 121.22109], // A17
        [25.01372, 121.21414], // A18
        [25.00174, 121.20327], // A19
        [24.98003, 121.21644], // A20
        [24.96717, 121.22080], // A21
        [24.95858, 121.21937] // A22
    ] as Array<Array<Float>>;

    function name(n as Number) as String {
        var ids = [
            Rez.Strings.S_A1, Rez.Strings.S_A2, Rez.Strings.S_A3, Rez.Strings.S_A4,
            Rez.Strings.S_A5, Rez.Strings.S_A6, Rez.Strings.S_A7, Rez.Strings.S_A8,
            Rez.Strings.S_A9, Rez.Strings.S_A10, Rez.Strings.S_A11, Rez.Strings.S_A12,
            Rez.Strings.S_A13, Rez.Strings.S_A14a, Rez.Strings.S_A15, Rez.Strings.S_A16,
            Rez.Strings.S_A17, Rez.Strings.S_A18, Rez.Strings.S_A19, Rez.Strings.S_A20,
            Rez.Strings.S_A21, Rez.Strings.S_A22
        ];
        return WatchUi.loadResource(ids[n]) as String;
    }

    function hasPosition(info as Position.Info) as Boolean {
        return info.position != null && info.accuracy != Position.QUALITY_NOT_AVAILABLE;
    }

    function fromInfo(info as Position.Info) as Number {
        var position = info.position;
        return position != null && hasPosition(info) ? nearest(position.toDegrees()) : LINKOU;
    }

    // Closest station, or Linkou when the position is unknown or > ~100 km away.
    function nearest(degrees as Array<Double>?) as Number {
        if (degrees == null) {
            return LINKOU;
        }
        var best = LINKOU;
        var bestDist = 0.81; // (0.9 degrees of latitude) squared
        for (var i = 0; i < COORDS.size(); i++) {
            var dy = degrees[0] - COORDS[i][0];
            var dx = (degrees[1] - COORDS[i][1]) * 0.906; // cos(25 deg)
            var dist = dx * dx + dy * dy;
            if (dist < bestDist) {
                best = i;
                bestDist = dist;
            }
        }
        return best;
    }
}
