import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Position;
import Toybox.Time;
import Toybox.WatchUi;

// Card in the watch's glance list. Shows clock times, not countdowns, so it
// stays correct however rarely the system redraws it.
(:glance)
class MrtGlance extends WatchUi.GlanceView {
    private var _timetable as Timetable = new Timetable();

    function initialize() {
        GlanceView.initialize();
    }

    function onUpdate(dc as Dc) as Void {
        var station = Stations.fromInfo(Position.getInfo());
        var line = dc.getFontHeight(Graphics.FONT_XTINY);
        var y = dc.getHeight() / 2;
        dc.setColor(Graphics.COLOR_YELLOW, Graphics.COLOR_TRANSPARENT);
        draw(dc, y - line, Stations.CODES[station] + " " + Stations.name(station));
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        draw(dc, y, row(station, Stations.TAIPEI, Rez.Strings.ShortTaipei));
        draw(dc, y + line, row(station, Stations.HSR, Rez.Strings.ShortHsr));
    }

    private function draw(dc as Dc, y as Number, s as String) as Void {
        dc.drawText(0, y, Graphics.FONT_XTINY, s, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // Next two trains that really reach `to`. There is no room for the
    // "ends at the airport" label here, so those trains are skipped.
    private function row(from as Number, to as Number, label as ResourceId) as String {
        var s = WatchUi.loadResource(label) as String;
        var shown = 0;
        if (from != to) {
            var trains = _timetable.next(from, to, Time.now().value(), 10);
            for (var i = 0; i < trains.size() && shown < 2; i++) {
                if (!trains[i].airportOnly) {
                    s += "  " + trains[i].clock;
                    shown++;
                }
            }
        }
        return shown == 0 ? s + "  --" : s;
    }
}
