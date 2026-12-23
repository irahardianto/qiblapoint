import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

//! Main entry point for QiblaPoint.
//! Annotated methods keep Glance memory ultra-light while main-app views
//! load only when the user opens the full compass app.
class QiblaPointApp extends Application.AppBase {

    private var _state as QiblaState? = null;

    public function initialize() {
        AppBase.initialize();
    }

    public function onStart(state as Dictionary?) as Void {
        // Intentionally empty: GPS and compass start only in getInitialView()
        // so Glance carousel previews use zero GPS or sensor power.
    }

    (:typecheck(disableGlanceCheck))
    public function onStop(state as Dictionary?) as Void {
        if (_state != null) {
            (_state as QiblaState).stop();
            _state = null;
        }
    }

    (:typecheck(disableGlanceCheck))
    public function getInitialView() as [Views] or [Views, InputDelegates] {
        var qiblaState = new QiblaState();
        _state = qiblaState;
        return [
            new QiblaCompassView(qiblaState),
            new QiblaDelegate(qiblaState, QiblaPages.COMPASS)
        ];
    }

    (:glance)
    public function getGlanceView() as [WatchUi.GlanceView] or [WatchUi.GlanceView, WatchUi.GlanceViewDelegate] or Null {
        return [ new QiblaGlanceView() ];
    }
}
