import QtQuick
import Quickshell
import qs.Common
import qs.DCommon.Common as DC
import "./Dell" as Dell

// The four desktop widget kinds (fan, history, modes, power) against a fake controller; screenshots with --visual.
ShellRoot {
    id: root
    property var actions: []
    readonly property bool visual: Quickshell.env("DELL_TEST_VISUAL") === "1"
    function check(ok, message) { if (!ok) throw new Error(message); }
    function named(item, name) {
        if (item?.objectName === name) return item;
        for (var child of item?.children ?? []) { var found = named(child, name); if (found) return found; }
        return null;
    }
    QtObject {
        id: readings
        property int telemetrySubscribers: 0
        property double now: 1800000
        property bool gpuAsleep: false
        property bool canAct: true
        property var displayIdentity: ({mode: "Balanced", turbo: "efficient"})
        // 30 minutes of a CPU warming up under load and cooling back down, GPU steady.
        property var history: {
            var out = [];
            for (var i = 0; i <= 180; i++) {
                var t = i * 10000, load = Math.sin(i / 180 * Math.PI);
                out.push({t: t, cpu_temp: Math.round(48 + 26 * load), gpu_temp: 44 + (i % 7 === 0 ? 1 : 0),
                          cpu_rpm: Math.round(1200 + 2600 * load), gpu_rpm: 0});
            }
            return out;
        }
        function sensorNumber(key) { return key.indexOf("rpm") >= 0 ? 2400 : 61; }
        function metricNumber(key) {
            return ({cpu_power_w: 12.4, gpu_power_w: 8.5, power_limit_w: 45, cpu_utilization_pct: 22, gpu_utilization_pct: 37, tcc_target_c: 90})[key] ?? null;
        }
        function act(kind, value) { root.actions = root.actions.concat([{kind: kind, value: value}]); return true; }
    }
    FloatingWindow {
        visible: root.visual
        implicitWidth: 820; implicitHeight: 420
        color: Theme.surface
        Grid {
            id: shots
            x: 16; y: 16
            columns: 2
            spacing: 16
            Dell.DesktopFan { id: fan; widgetWidth: 380; widgetHeight: 144; controller: readings; instanceId: "fan"; instanceData: ({config: {sensor: "cpu"}}) }
            Dell.DesktopFan { id: history; widgetWidth: 380; widgetHeight: 190; controller: readings; instanceId: "history"; instanceData: ({config: {kind: "history", desktopMainReading: "temperature"}}) }
            Dell.DesktopFan { id: modes; widgetWidth: 300; widgetHeight: 150; controller: readings; instanceId: "modes"; instanceData: ({config: {kind: "modes"}}) }
            Dell.DesktopFan { id: power; widgetWidth: 320; widgetHeight: 140; controller: readings; instanceId: "power"; instanceData: ({config: {kind: "power"}}) }
        }
    }
    Dell.AwccControls { id: tile; pluginId: "awccControls"; controller: readings; opacity: 0; width: 0; height: 0 }
    Component.onCompleted: { DC.Style.theme = Theme; DC.Style.settings = SettingsData; }
    Timer {
        interval: 400; running: true
        onTriggered: {
            try {
                root.check(fan.kind === "fan" && root.named(fan, "desktopInstrument").visible, "a widget with no kind is the fan card");
                root.check(!root.named(fan, "desktopCardBackground").visible, "the fan card keeps its own background");
                root.check(history.kind === "history" && !root.named(history, "desktopInstrument").visible, "the history card hides the fan");
                root.check(root.named(history, "historyPlot").visible && !root.named(history, "historyEmpty").visible, "the history card draws the runtime's history");
                root.check(root.named(history, "historyCaption").text === "30 min · 44°–74°", "history caption: " + root.named(history, "historyCaption").text);
                root.check(root.named(modes, "desktopModeName").text === "Balanced", "the mode card names the confirmed mode");
                var quiet = root.named(modes, "desktopMode-quiet");
                quiet.children[1].clicked(null);
                root.check(root.actions.length === 1 && root.actions[0].kind === "mode" && root.actions[0].value === "quiet", "one tap switches mode");
                root.check(!root.named(modes, "desktopMode-balanced").children[1].enabled, "the current mode can't be tapped again");
                var cpu = root.named(power, "desktopPower-CPU");
                root.check(root.named(cpu, "watts").text === "12", "CPU watts: " + root.named(cpu, "watts").text);
                readings.gpuAsleep = true;
                root.check(root.named(root.named(power, "desktopPower-GPU"), "watts").text === "Asleep", "an asleep GPU says so");
                readings.gpuAsleep = false;
                root.check(tile.ccWidgetIcon === "balance" && tile.ccWidgetSecondaryText === "Balanced", "the Control Center tile shows the mode");
                root.actions = [];
                tile.ccWidgetToggled();
                root.check(root.actions.length === 1 && root.actions[0].kind === "cycle" && root.actions[0].value === 1, "tapping the tile steps to the next mode");
                if (root.visual) {
                    shots.grabToImage(r => { r.saveToFile(Quickshell.env("DELL_SHOT_DIR") + "/desktop-widgets.png"); console.info("DELL_SMOKE_PASS: four desktop widget kinds"); Qt.quit(); });
                    return;
                }
                console.info("DELL_SMOKE_PASS: four desktop widget kinds");
            } catch (error) { console.error("DELL_SMOKE_FAIL: " + error.message); }
            Qt.quit();
        }
    }
}
