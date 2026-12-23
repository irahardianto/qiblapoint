import Toybox.Lang;
import Toybox.WatchUi;

//! Handles actions from the native Menu2 settings drawer.
class QiblaMenuDelegate extends WatchUi.Menu2InputDelegate {

    private var _state as QiblaState;
    private var _currentPage as Number;

    public function initialize(state as QiblaState, currentPage as Number) {
        Menu2InputDelegate.initialize();
        _state = state;
        _currentPage = currentPage;
    }

    public function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();

        if (id == :refresh_gps) {
            _state.requestGpsRefresh();
            WatchUi.popView(WatchUi.SLIDE_DOWN);
        } else if (id == :toggle_haptic) {
            if (item instanceof WatchUi.ToggleMenuItem) {
                var toggle = item as WatchUi.ToggleMenuItem;
                _state.setHapticEnabled(toggle.isEnabled());
            }
        } else if (id == :select_asr_method) {
            pushAsrPicker(item);
        } else if (id == :select_prayer_method) {
            pushMethodPicker(item);
        } else if (id == :open_details) {
            openSecondaryPage(QiblaPages.DETAILS);
        } else if (id == :open_prayers) {
            openSecondaryPage(QiblaPages.PRAYERS);
        }
    }

    public function onBack() as Void {
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }

    private function openSecondaryPage(targetPage as Number) as Void {
        WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
        if (_currentPage == targetPage) {
            return;
        }
        var targetView = (targetPage == QiblaPages.PRAYERS)
            ? new QiblaPrayerTimesView(_state)
            : new QiblaDetailsView(_state);
        var targetDelegate = new QiblaDelegate(_state, targetPage);

        if (_currentPage == QiblaPages.COMPASS) {
            WatchUi.pushView(targetView, targetDelegate, WatchUi.SLIDE_UP);
        } else {
            WatchUi.switchToView(targetView, targetDelegate, WatchUi.SLIDE_UP);
        }
    }

    private function pushMethodPicker(parentItem as WatchUi.MenuItem) as Void {
        var methodMenu = new WatchUi.Menu2({
            :title => WatchUi.loadResource(Rez.Strings.MethodMenuTitle) as String
        });

        methodMenu.addItem(new WatchUi.MenuItem(
            WatchUi.loadResource(Rez.Strings.MethodMwl) as String,
            WatchUi.loadResource(Rez.Strings.MethodMwlSub) as String,
            :method_mwl,
            null
        ));
        methodMenu.addItem(new WatchUi.MenuItem(
            WatchUi.loadResource(Rez.Strings.MethodIsna) as String,
            WatchUi.loadResource(Rez.Strings.MethodIsnaSub) as String,
            :method_isna,
            null
        ));
        methodMenu.addItem(new WatchUi.MenuItem(
            WatchUi.loadResource(Rez.Strings.MethodEgypt) as String,
            WatchUi.loadResource(Rez.Strings.MethodEgyptSub) as String,
            :method_egypt,
            null
        ));
        methodMenu.addItem(new WatchUi.MenuItem(
            WatchUi.loadResource(Rez.Strings.MethodMakkah) as String,
            WatchUi.loadResource(Rez.Strings.MethodMakkahSub) as String,
            :method_makkah,
            null
        ));
        methodMenu.addItem(new WatchUi.MenuItem(
            WatchUi.loadResource(Rez.Strings.MethodKarachi) as String,
            WatchUi.loadResource(Rez.Strings.MethodKarachiSub) as String,
            :method_karachi,
            null
        ));
        methodMenu.addItem(new WatchUi.MenuItem(
            WatchUi.loadResource(Rez.Strings.MethodKemenag) as String,
            WatchUi.loadResource(Rez.Strings.MethodKemenagSub) as String,
            :method_kemenag,
            null
        ));

        methodMenu.setFocus(_state.prayerMethod);

        WatchUi.pushView(
            methodMenu,
            new QiblaMethodMenuDelegate(_state, parentItem),
            WatchUi.SLIDE_LEFT
        );
    }

    private function pushAsrPicker(parentItem as WatchUi.MenuItem) as Void {
        var asrMenu = new WatchUi.Menu2({
            :title => WatchUi.loadResource(Rez.Strings.AsrMenuTitle) as String
        });

        asrMenu.addItem(new WatchUi.MenuItem(
            WatchUi.loadResource(Rez.Strings.MenuAsrStandard) as String,
            WatchUi.loadResource(Rez.Strings.MenuAsrStandardSub) as String,
            :asr_standard,
            null
        ));
        asrMenu.addItem(new WatchUi.MenuItem(
            WatchUi.loadResource(Rez.Strings.MenuAsrHanafi) as String,
            WatchUi.loadResource(Rez.Strings.MenuAsrHanafiSub) as String,
            :asr_hanafi,
            null
        ));

        asrMenu.setFocus((_state.asrMethod == PrayerMath.ASR_HANAFI) ? 1 : 0);

        WatchUi.pushView(
            asrMenu,
            new QiblaAsrMenuDelegate(_state, parentItem),
            WatchUi.SLIDE_LEFT
        );
    }
}

//! Handles selection inside the Prayer Method submenu.
class QiblaMethodMenuDelegate extends WatchUi.Menu2InputDelegate {

    private var _state as QiblaState;
    private var _parentItem as WatchUi.MenuItem;

    public function initialize(state as QiblaState, parentItem as WatchUi.MenuItem) {
        Menu2InputDelegate.initialize();
        _state = state;
        _parentItem = parentItem;
    }

    public static function resolveMethodId(id as Object?) as Number {
        if (id == :method_isna) {
            return PrayerMath.METHOD_ISNA;
        } else if (id == :method_egypt) {
            return PrayerMath.METHOD_EGYPT;
        } else if (id == :method_makkah) {
            return PrayerMath.METHOD_MAKKAH;
        } else if (id == :method_karachi) {
            return PrayerMath.METHOD_KARACHI;
        } else if (id == :method_kemenag) {
            return PrayerMath.METHOD_KEMENAG;
        }
        return PrayerMath.METHOD_MWL;
    }

    public function onSelect(item as WatchUi.MenuItem) as Void {
        var methodId = resolveMethodId(item.getId());
        _state.setPrayerMethod(methodId);
        _parentItem.setSubLabel(PrayerMath.getMethodShortName(methodId));
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }

    public function onBack() as Void {
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}

//! Handles selection inside the Asr School (Standard vs Hanafi) submenu.
class QiblaAsrMenuDelegate extends WatchUi.Menu2InputDelegate {

    private var _state as QiblaState;
    private var _parentItem as WatchUi.MenuItem;

    public function initialize(state as QiblaState, parentItem as WatchUi.MenuItem) {
        Menu2InputDelegate.initialize();
        _state = state;
        _parentItem = parentItem;
    }

    public static function resolveAsrMethod(id as Object?) as Number {
        return (id == :asr_hanafi) ? PrayerMath.ASR_HANAFI : PrayerMath.ASR_STANDARD;
    }

    public function onSelect(item as WatchUi.MenuItem) as Void {
        var asr = resolveAsrMethod(item.getId());
        _state.setAsrMethod(asr);
        _parentItem.setSubLabel(PrayerMath.getAsrShortName(asr));
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }

    public function onBack() as Void {
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}
