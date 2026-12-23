import Toybox.Lang;
import Toybox.WatchUi;

//! Shared page identifiers for the 3-screen foreground carousel.
module QiblaPages {
    const COMPASS as Number = 0;
    const DETAILS as Number = 1;
    const PRAYERS as Number = 2;
    const COUNT as Number = 3;

    public function nextPage(current as Number) as Number {
        return (current + 1) % COUNT;
    }

    public function prevPage(current as Number) as Number {
        return (current + COUNT - 1) % COUNT;
    }
}

//! Unified input delegate supporting both 5-button watches (Forerunner 965, fenix)
//! and 2-button touchscreen watches (Venu 3/4, vivoactive 5/6) across the 3-page loop:
//!   Page 0 (Primary): Qibla Compass
//!   Page 1:           Details & Calibration (with Next Prayer summary)
//!   Page 2:           Prayer Times (today's 5 daily times)
class QiblaDelegate extends WatchUi.BehaviorDelegate {

    private var _state as QiblaState;
    private var _currentPage as Number;

    public function initialize(state as QiblaState, currentPage as Number) {
        BehaviorDelegate.initialize();
        _state = state;
        _currentPage = currentPage;
    }

    //! SELECT button or screen tap:
    //! - On Prayer Times page: open Prayer Schedule settings (Method & Asr School) directly.
    //! - On Compass / Info pages: immediately refresh GPS fix.
    public function onSelect() as Boolean {
        if (_currentPage == QiblaPages.PRAYERS) {
            openPrayerScheduleMenu();
            return true;
        }
        _state.requestGpsRefresh();
        return true;
    }

    //! Dedicated quick-access Prayer Schedule menu (1-press from Prayer Times screen).
    private function openPrayerScheduleMenu() as Void {
        var menu = new WatchUi.Menu2({
            :title => WatchUi.loadResource(Rez.Strings.MenuPrayerScheduleTitle) as String
        });

        menu.addItem(new WatchUi.MenuItem(
            WatchUi.loadResource(Rez.Strings.MenuPrayerMethod) as String,
            PrayerMath.getMethodShortName(_state.prayerMethod),
            :select_prayer_method,
            null
        ));

        menu.addItem(new WatchUi.MenuItem(
            WatchUi.loadResource(Rez.Strings.MenuAsrMethod) as String,
            PrayerMath.getAsrShortName(_state.asrMethod),
            :select_asr_method,
            null
        ));

        menu.addItem(new WatchUi.MenuItem(
            WatchUi.loadResource(Rez.Strings.MenuRefreshGps) as String,
            WatchUi.loadResource(Rez.Strings.MenuRefreshGpsSub) as String,
            :refresh_gps,
            null
        ));

        WatchUi.pushView(
            menu,
            new QiblaMenuDelegate(_state, _currentPage),
            WatchUi.SLIDE_UP
        );
    }

    //! MENU button (long-press UP or touch menu): open clean native Menu2.
    public function onMenu() as Boolean {
        var menu = new WatchUi.Menu2({
            :title => WatchUi.loadResource(Rez.Strings.MenuTitle) as String
        });

        menu.addItem(new WatchUi.MenuItem(
            WatchUi.loadResource(Rez.Strings.MenuRefreshGps) as String,
            WatchUi.loadResource(Rez.Strings.MenuRefreshGpsSub) as String,
            :refresh_gps,
            null
        ));

        menu.addItem(new WatchUi.MenuItem(
            WatchUi.loadResource(Rez.Strings.MenuPrayerMethod) as String,
            PrayerMath.getMethodShortName(_state.prayerMethod),
            :select_prayer_method,
            null
        ));

        menu.addItem(new WatchUi.MenuItem(
            WatchUi.loadResource(Rez.Strings.MenuAsrMethod) as String,
            PrayerMath.getAsrShortName(_state.asrMethod),
            :select_asr_method,
            null
        ));

        menu.addItem(new WatchUi.ToggleMenuItem(
            WatchUi.loadResource(Rez.Strings.MenuHaptic) as String,
            {
                :enabled => WatchUi.loadResource(Rez.Strings.MenuHapticOn) as String,
                :disabled => WatchUi.loadResource(Rez.Strings.MenuHapticOff) as String
            },
            :toggle_haptic,
            _state.hapticEnabled,
            null
        ));

        if (_currentPage != QiblaPages.PRAYERS) {
            menu.addItem(new WatchUi.MenuItem(
                WatchUi.loadResource(Rez.Strings.MenuPrayerTimes) as String,
                WatchUi.loadResource(Rez.Strings.MenuPrayerTimesSub) as String,
                :open_prayers,
                null
            ));
        }

        if (_currentPage != QiblaPages.DETAILS) {
            menu.addItem(new WatchUi.MenuItem(
                WatchUi.loadResource(Rez.Strings.MenuDetails) as String,
                WatchUi.loadResource(Rez.Strings.MenuDetailsSub) as String,
                :open_details,
                null
            ));
        }

        WatchUi.pushView(
            menu,
            new QiblaMenuDelegate(_state, _currentPage),
            WatchUi.SLIDE_UP
        );
        return true;
    }

    //! DOWN button or swipe up: advance through Compass -> Details -> Prayer Times -> Compass.
    public function onNextPage() as Boolean {
        navigateToPage(QiblaPages.nextPage(_currentPage), WatchUi.SLIDE_UP);
        return true;
    }

    //! UP button or swipe down: reverse through Compass -> Prayer Times -> Details -> Compass.
    public function onPreviousPage() as Boolean {
        navigateToPage(QiblaPages.prevPage(_currentPage), WatchUi.SLIDE_DOWN);
        return true;
    }

    //! BACK button: return to primary Compass from secondary pages, or cleanly exit from Compass.
    public function onBack() as Boolean {
        if (_currentPage != QiblaPages.COMPASS) {
            WatchUi.popView(WatchUi.SLIDE_DOWN);
            return true;
        }
        return false;
    }

    private function navigateToPage(targetPage as Number, transition as WatchUi.SlideType) as Void {
        if (targetPage == _currentPage) {
            return;
        }
        if (targetPage == QiblaPages.COMPASS) {
            WatchUi.popView(transition);
            return;
        }

        var nextView = (targetPage == QiblaPages.PRAYERS)
            ? new QiblaPrayerTimesView(_state)
            : new QiblaDetailsView(_state);
        var nextDelegate = new QiblaDelegate(_state, targetPage);

        if (_currentPage == QiblaPages.COMPASS) {
            WatchUi.pushView(nextView, nextDelegate, transition);
        } else {
            WatchUi.switchToView(nextView, nextDelegate, transition);
        }
    }
}
