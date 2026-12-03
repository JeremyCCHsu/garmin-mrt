import Toybox.Application;
import Toybox.Background;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.WatchUi;

(:background, :glance)
class MrtApp extends Application.AppBase {
    private var _view as MrtView?;

    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() as [Views] or [Views, InputDelegates] {
        Seed.install();
        scheduleBackgroundSync();
        var view = new MrtView();
        _view = view;
        return [view, new MrtDelegate(view)];
    }

    function getGlanceView() as [WatchUi.GlanceView] or [WatchUi.GlanceView, WatchUi.GlanceViewDelegate] or Null {
        return [new MrtGlance()];
    }

    function getServiceDelegate() as [System.ServiceDelegate] {
        return [new SyncService()];
    }

    // The background process wrote new data to Storage while we were open.
    function onBackgroundData(data as Application.PersistableType) as Void {
        if (_view != null) {
            (_view as MrtView).reload();
        }
    }

    function onSettingsChanged() as Void {
        scheduleBackgroundSync();
        if (_view != null) {
            (_view as MrtView).sync();
        }
    }

    // Wake every 6 h; SyncService skips the download if one succeeded recently.
    // Several chances a day cover the times the phone is out of range.
    private function scheduleBackgroundSync() as Void {
        if (Sync.baseUrl().length() == 0) {
            Background.deleteTemporalEvent();
        } else if (Background.getTemporalEventRegisteredTime() == null) {
            Background.registerForTemporalEvent(new Time.Duration(6 * 3600));
        }
    }
}
