import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

// Saved [from, to] station pairs, one page each. Kept until deleted.
module Routes {
    const MAX = 8;

    function all() as Array<Array<Number>> {
        var v = Application.Storage.getValue("routes");
        return v instanceof Array ? v as Array<Array<Number>> : [] as Array<Array<Number>>;
    }

    // Returns the position of the route; an existing one is not added twice.
    function add(from as Number, to as Number) as Number {
        var routes = all();
        for (var i = 0; i < routes.size(); i++) {
            if (routes[i][0] == from && routes[i][1] == to) {
                return i;
            }
        }
        routes.add([from, to] as Array<Number>);
        save(routes);
        return routes.size() - 1;
    }

    function remove(i as Number) as Void {
        var routes = all();
        routes.remove(routes[i]);
        save(routes);
    }

    function save(routes as Array<Array<Number>>) as Void {
        Application.Storage.setValue("routes", routes as Array<Application.PropertyValueType>);
    }

    // Station list, highlighting `focus` and leaving out `except`.
    function menu(title as ResourceId, focus as Number, except as Number?) as WatchUi.Menu2 {
        var menu = new WatchUi.Menu2({:title => title});
        for (var n = 0; n < Store.STATION_COUNT; n++) {
            if (n != except) {
                menu.addItem(new WatchUi.MenuItem(Stations.CODES[n] + " " + Stations.name(n), null, n, null));
            }
        }
        menu.setFocus(except != null && focus > except ? focus - 1 : focus);
        return menu;
    }
}

class OriginDelegate extends WatchUi.Menu2InputDelegate {
    private var _view as MrtView;

    function initialize(view as MrtView) {
        Menu2InputDelegate.initialize();
        _view = view;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var from = item.getId() as Number;
        var focus = from == Stations.TAIPEI ? Stations.TAIPEI + 1 : Stations.TAIPEI;
        WatchUi.pushView(Routes.menu(Rez.Strings.PickTo, focus, from),
            new DestinationDelegate(_view, from), WatchUi.SLIDE_LEFT);
    }
}

class DestinationDelegate extends WatchUi.Menu2InputDelegate {
    private var _view as MrtView;
    private var _from as Number;

    function initialize(view as MrtView, from as Number) {
        Menu2InputDelegate.initialize();
        _view = view;
        _from = from;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        _view.showRoute(Routes.add(_from, item.getId() as Number));
        WatchUi.popView(WatchUi.SLIDE_IMMEDIATE); // destination list
        WatchUi.popView(WatchUi.SLIDE_RIGHT);     // origin list
    }
}

class DeleteDelegate extends WatchUi.Menu2InputDelegate {
    private var _view as MrtView;

    function initialize(view as MrtView) {
        Menu2InputDelegate.initialize();
        _view = view;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        if (item.getId() == :delete) {
            _view.deleteRoute();
        }
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}
