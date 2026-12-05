import QtQuick
import Quickshell
import qs.Common
import qs.DCommon.Common as DC
import "./Dell" as Dell
import "./Dell/ui" as UI

// Screenshots of every settings page with fixture readings. No hardware, no settings writes.
ShellRoot {
    id: root
    readonly property var pages: ["panel", "bar", "fan", "desktop"]
    property int index: 0
    QtObject {
        id: fake
        property bool healthy: true
        property bool canAct: true
        property bool pending: false
        property bool stale: false
        property var displayIdentity: ({mode: "Balanced", turbo: "efficient"})
        property var identity: displayIdentity
        property var snapshot: ({device_model: "Dell G15 5520"})
        property bool gpuAsleep: false
        readonly property var defaults: ({"Battery Saver": {pl1: 20, pl2: 25, tcc: 80, turbo: "off", epp: "power"},
            "Quiet": {pl1: 30, pl2: 35, tcc: 85, turbo: "efficient", epp: "balance_power"},
            "Balanced": {pl1: 45, pl2: 65, tcc: 90, turbo: "efficient", epp: "balance_performance"},
            "Performance": {pl1: 55, pl2: 80, tcc: 92, turbo: "full", epp: "balance_performance"},
            "G-Mode": {pl1: 65, pl2: 95, tcc: 92, turbo: "full", epp: "performance"}})
        property var tuning: ({enabled: true, modes: defaults, defaults: defaults, customised: [],
            limits: {power_min_w: 5, power_max_w: 115, tcc_min_c: 65, tcc_max_c: 95}, stock: {saved: true, clean: true}})
        function sensorNumber(key) { return ({cpu_temp: 61, gpu_temp: 52, cpu_rpm: 2100, gpu_rpm: 2400})[key] ?? null; }
        function metricNumber(key) { return ({tcc_target_c: 90, power_limit_w: 45, cpu_utilization_pct: 18, gpu_utilization_pct: 37, cpu_power_w: 12.4, gpu_power_w: 18})[key] ?? null; }
        function act() { return true; }
    }
    FloatingWindow {
        visible: true; implicitWidth: 980; implicitHeight: 1100; color: Theme.surface
        Rectangle {
            id: canvas; width: 960; height: view.implicitHeight + 40; color: Theme.surface
            UI.AwccSettingsView { id: view; x: 20; y: 20; width: 920; service: fake; settings: ({}); keybindProvider: "hyprland" }
        }
    }
    Component.onCompleted: { DC.Style.theme = Theme; DC.Style.settings = SettingsData; view.category = pages[0]; shot.start(); }
    Timer {
        id: shot; interval: 700
        // Lay columns out before grabbing: a scratchpad window may not have run a layout pass yet.
        function settle(item) { for (var c of item?.children ?? []) settle(c); if (typeof item?.forceLayout === "function") item.forceLayout(); }
        onTriggered: { settle(view); settle(view); canvas.grabToImage(r => {
            r.saveToFile(Quickshell.env("DELL_SHOT_DIR") + "/settings-" + root.pages[root.index] + ".png");
            if (++root.index >= root.pages.length) { console.info("DELL_SMOKE_PASS: settings screenshots"); Qt.quit(); return; }
            view.category = root.pages[root.index]; shot.start();
        }) }
    }
    Timer { interval: 20000; running: true; onTriggered: { console.error("DELL_SMOKE_FAIL: settings shots timeout"); Qt.quit(); } }
}
