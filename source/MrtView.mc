import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.Position;
import Toybox.System;
import Toybox.Time;
import Toybox.Timer;
import Toybox.WatchUi;

class MrtView extends WatchUi.View {
    // Pages: nearest station to each of these, the saved routes, then "add route".
    private const DESTINATIONS = [Stations.TAIPEI, Stations.HSR] as Array<Number>;
    private const PURPLE = 0xB070E0;
    private const BLUE = 0x3FA0FF;
    private const GPS_TIMEOUT_MS = 60000; // indoors or underground a fix may never come

    private var _page as Number = 0;
    private var _routes as Array<Array<Number>> = Routes.all();
    private var _station as Number = Stations.LINKOU;
    private var _locating as Boolean = false;
    private var _giveUpAt as Number = 0;
    private var _source as ResourceId = Rez.Strings.GpsNone;
    private var _sync as Sync?;
    private var _syncFailed as Boolean = false;
    private var _updated as Boolean = false;
    private var _timetable as Timetable = new Timetable();
    private var _timer as Timer.Timer = new Timer.Timer();

    function initialize() {
        View.initialize();
    }

    function onShow() as Void {
        _timer.start(method(:onTick), 5000, true);
        locate();
        if (Sync.isDue(12)) {
            sync();
        }
    }

    function onHide() as Void {
        _timer.stop();
        stopLocating();
    }

    function onTick() as Void {
        if (_locating && System.getTimer() - _giveUpAt >= 0) {
            stopLocating();
        }
        WatchUi.requestUpdate();
    }

    function turnPage(step as Number) as Void {
        _page = (_page + step + pageCount()) % pageCount();
        WatchUi.requestUpdate();
    }

    private function pageCount() as Number {
        return DESTINATIONS.size() + _routes.size() + 1;
    }

    private function onAddPage() as Boolean {
        return _page == pageCount() - 1;
    }

    private function onRoutePage() as Boolean {
        return _page >= DESTINATIONS.size() && !onAddPage();
    }

    // START button or tap.
    function select() as Void {
        if (!onAddPage()) {
            refresh();
        } else if (_routes.size() < Routes.MAX) {
            WatchUi.pushView(Routes.menu(Rez.Strings.PickFrom, _station, null),
                new OriginDelegate(self), WatchUi.SLIDE_LEFT);
        }
    }

    // Hold UP: only saved routes have a menu.
    function openMenu() as Boolean {
        if (!onRoutePage()) {
            return false;
        }
        var route = _routes[_page - DESTINATIONS.size()];
        var menu = new WatchUi.Menu2({:title => Stations.CODES[route[0]] + " - " + Stations.CODES[route[1]]});
        menu.addItem(new WatchUi.MenuItem(Rez.Strings.DeletePage, null, :delete, null));
        menu.addItem(new WatchUi.MenuItem(Rez.Strings.Cancel, null, :cancel, null));
        WatchUi.pushView(menu, new DeleteDelegate(self), WatchUi.SLIDE_LEFT);
        return true;
    }

    function showRoute(i as Number) as Void {
        _routes = Routes.all();
        _page = DESTINATIONS.size() + i;
    }

    function deleteRoute() as Void {
        Routes.remove(_page - DESTINATIONS.size());
        _routes = Routes.all();
        _page = 0;
    }

    function refresh() as Void {
        locate();
        sync();
        WatchUi.requestUpdate();
    }

    function reload() as Void {
        _timetable.reload();
        WatchUi.requestUpdate();
    }

    // --- location: last known position at once, then one fresh GPS fix ---

    private function locate() as Void {
        fallBack(Position.getInfo());
        _locating = true;
        _giveUpAt = System.getTimer() + GPS_TIMEOUT_MS;
        Position.enableLocationEvents(Position.LOCATION_ONE_SHOT, method(:onPosition));
    }

    private function stopLocating() as Void {
        _locating = false;
        Position.enableLocationEvents(Position.LOCATION_DISABLE, method(:onPosition));
    }

    function onPosition(info as Position.Info) as Void {
        _locating = false;
        fallBack(info);
        if (Stations.hasPosition(info) && info.accuracy != Position.QUALITY_LAST_KNOWN) {
            _source = Rez.Strings.GpsOk;
        }
        WatchUi.requestUpdate();
    }

    // Without a fresh fix, say which station we are assuming and why.
    private function fallBack(info as Position.Info) as Void {
        if (Stations.hasPosition(info)) {
            _station = Stations.fromInfo(info);
            _source = Rez.Strings.GpsLast;
        }
    }

    // --- timetable download ---

    function sync() as Void {
        if (_sync != null || Sync.baseUrl().length() == 0) {
            return;
        }
        var s = new Sync(method(:onSynced));
        _sync = s;
        s.start();
    }

    function onSynced(ok as Boolean) as Void {
        _sync = null;
        _syncFailed = !ok;
        _updated = ok;
        reload();
    }

    // --- drawing ---

    function onUpdate(dc as Dc) as Void {
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();
        var w = dc.getWidth();
        var h = dc.getHeight();
        drawPageDots(dc);
        if (onAddPage()) {
            drawAddPage(dc);
            return;
        }
        var saved = onRoutePage();
        var from = saved ? _routes[_page - DESTINATIONS.size()][0] : _station;
        var to = saved ? _routes[_page - DESTINATIONS.size()][1] : DESTINATIONS[_page];

        var clock = System.getClockTime();
        text(dc, w / 2, h * 8 / 100, Graphics.FONT_XTINY, Graphics.COLOR_LT_GRAY,
            clock.hour.format("%02d") + ":" + clock.min.format("%02d")
            + (saved ? "" : "  " + load(_locating ? Rez.Strings.Locating : _source)), w * 52 / 100);
        text(dc, w / 2, h * 17 / 100, Graphics.FONT_SMALL, Graphics.COLOR_WHITE,
            Stations.CODES[from] + " " + Stations.name(from), w * 66 / 100);
        drawDestination(dc, w / 2, h * 27 / 100, Stations.name(to), w * 74 / 100);

        if (from == to) {
            text(dc, w / 2, h / 2, Graphics.FONT_MEDIUM, Graphics.COLOR_LT_GRAY, load(Rez.Strings.Here), w * 80 / 100);
        } else {
            var trains = _timetable.next(from, to, Time.now().value(), 3, saved);
            for (var i = 0; i < trains.size(); i++) {
                drawTrain(dc, trains[i], h * (41 + 15 * i) / 100, i == 0);
            }
            if (trains.size() == 0) {
                text(dc, w / 2, h / 2, Graphics.FONT_MEDIUM, Graphics.COLOR_LT_GRAY, load(Rez.Strings.NoTrains), w * 80 / 100);
            }
        }
        drawFooter(dc, w / 2, h * 85 / 100, w * 56 / 100);
    }

    // Along the left bezel, so any number of pages clears the train rows.
    private function drawPageDots(dc as Dc) as Void {
        var r = dc.getWidth() / 2;
        var n = pageCount();
        for (var i = 0; i < n; i++) {
            var angle = Math.toRadians((i - (n - 1) / 2.0) * 4);
            dc.setColor(i == _page ? Graphics.COLOR_WHITE : Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(r - (r - 13) * Math.cos(angle), r + (r - 13) * Math.sin(angle), 5);
        }
    }

    private function drawAddPage(dc as Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var full = _routes.size() >= Routes.MAX;
        dc.setColor(full ? Graphics.COLOR_DK_GRAY : Graphics.COLOR_GREEN, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(w / 2 - 40, h * 36 / 100 - 5, 80, 10);
        dc.fillRectangle(w / 2 - 5, h * 36 / 100 - 40, 10, 80);
        text(dc, w / 2, h * 56 / 100, Graphics.FONT_MEDIUM, Graphics.COLOR_WHITE,
            load(Rez.Strings.AddRoute), w * 80 / 100);
        text(dc, w / 2, h * 68 / 100, Graphics.FONT_XTINY, Graphics.COLOR_LT_GRAY,
            load(full ? Rez.Strings.RoutesFull : Rez.Strings.PressStart), w * 80 / 100);
    }

    // Arrow is drawn, not typed: not every system font has the glyph.
    private function drawDestination(dc as Dc, x as Number, y as Number, name as String, maxWidth as Number) as Void {
        var font = fit(dc, name, Graphics.FONT_TINY, maxWidth - 34);
        var left = x - (dc.getTextWidthInPixels(name, font) + 34) / 2;
        dc.setColor(Graphics.COLOR_YELLOW, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(3);
        dc.drawLine(left, y, left + 20, y);
        dc.fillPolygon([[left + 14, y - 8], [left + 25, y], [left + 14, y + 8]]);
        dc.drawText(left + 34, y, font, name, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    private function drawTrain(dc as Dc, train as Train, y as Number, first as Boolean) as Void {
        var w = dc.getWidth();
        var express = train.type == '1' || train.type == '2';
        var color = express ? PURPLE : BLUE;
        var label = express ? Rez.Strings.Express
            : (train.type == '5' ? Rez.Strings.SkipStop : Rez.Strings.Commuter);

        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(w * 9 / 100, y - 22, 7, 44, 3);
        var vcenter = Graphics.TEXT_JUSTIFY_VCENTER;
        var labelText = load(train.airportOnly ? Rez.Strings.AirportOnly : label);
        dc.setColor(train.airportOnly ? Graphics.COLOR_ORANGE : color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w * 13 / 100, y, Graphics.FONT_XTINY,
            labelText, Graphics.TEXT_JUSTIFY_LEFT | vcenter);

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w * 53 / 100, y, Graphics.FONT_MEDIUM, train.clock, Graphics.TEXT_JUSTIFY_CENTER | vcenter);

        var wait = train.wait == 0 ? load(Rez.Strings.Now)
            : (train.wait < 60 ? train.wait + " " + load(Rez.Strings.Min)
            : (train.wait / 60) + "h" + (train.wait % 60).format("%02d"));
        dc.setColor(first ? Graphics.COLOR_GREEN : Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w * 91 / 100, y, Graphics.FONT_XTINY,
            wait, Graphics.TEXT_JUSTIFY_RIGHT | vcenter);
    }

    private function drawFooter(dc as Dc, x as Number, y as Number, maxWidth as Number) as Void {
        var color = Graphics.COLOR_LT_GRAY;
        var message = "";
        if (_sync != null) {
            message = load(Rez.Strings.Syncing);
        } else if (_timetable.estimated) {
            color = Graphics.COLOR_ORANGE;
            message = load(Rez.Strings.Estimated);
        } else if (_syncFailed) {
            color = Graphics.COLOR_ORANGE;
            message = load(Rez.Strings.SyncFailed);
        } else if (_timetable.validTo().length() > 0) {
            message = load(_updated ? Rez.Strings.Updated : Rez.Strings.ValidTo) + " " + _timetable.validTo();
        }
        text(dc, x, y, Graphics.FONT_XTINY, color, message, maxWidth);
    }

    private function text(dc as Dc, x as Number, y as Number, font as FontDefinition, color as ColorType,
            s as String, maxWidth as Number) as Void {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, fit(dc, s, font, maxWidth), s, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // Largest font, starting at `font`, in which `s` fits.
    private function fit(dc as Dc, s as String, font as FontDefinition, maxWidth as Number) as FontDefinition {
        var fonts = [Graphics.FONT_MEDIUM, Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY] as Array<FontDefinition>;
        var i = fonts.indexOf(font);
        while (i < fonts.size() - 1 && dc.getTextWidthInPixels(s, fonts[i]) > maxWidth) {
            i++;
        }
        return fonts[i];
    }

    private function load(id as ResourceId) as String {
        return WatchUi.loadResource(id) as String;
    }
}

class MrtDelegate extends WatchUi.BehaviorDelegate {
    private var _view as MrtView;

    function initialize(view as MrtView) {
        BehaviorDelegate.initialize();
        _view = view;
    }

    function onNextPage() as Boolean {
        _view.turnPage(1);
        return true;
    }

    function onPreviousPage() as Boolean {
        _view.turnPage(-1);
        return true;
    }

    function onSelect() as Boolean {
        _view.select();
        return true;
    }

    function onMenu() as Boolean {
        return _view.openMenu();
    }
}
