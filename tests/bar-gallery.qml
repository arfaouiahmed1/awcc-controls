import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.DCommon.Common as DC
import "./Dell" as Dell
import "./Dell/runtime" as Runtime

// README gallery: the mode chip and both fan pills in several bar looks, each saved as bar-<name>.png.
// Real widgets and runtime against the inert fake backend; the fixture only writes the fake's state files.
ShellRoot {
    id: root
    readonly property var base: ({barDisplay: "icon_and_text", barModeExtra: "none", fanPillShowUsage: false, fanPillTrend: false,
        fanPillIcons: false, fanPillSeparator: "dot", fanPillShowLabel: true, fanPillShowRpm: true, fanPillTemperature: true,
        fanPillMirrorGpu: true, fanPillMirrorStyle: "full", fanPillAccent: "primary"})
    readonly property var looks: [
        {name: "default", mode: "Balanced", turbo: "efficient", sensors: [{cpu_rpm: 2400, cpu_temp: 62, gpu_rpm: 1900, gpu_temp: 55}]},
        {name: "gaming", mode: "G-Mode", turbo: "full", settings: {barModeExtra: "both", fanPillShowUsage: true, fanPillTrend: true},
            sensors: [{cpu_rpm: 4200, cpu_temp: 78, gpu_rpm: 4000, gpu_temp: 70, cpu_utilization_pct: 64, gpu_utilization_pct: 88},
                      {cpu_rpm: 4600, cpu_temp: 84, gpu_rpm: 4300, gpu_temp: 74, cpu_utilization_pct: 81, gpu_utilization_pct: 96},
                      {cpu_rpm: 4400, cpu_temp: 81, gpu_rpm: 4500, gpu_temp: 77, cpu_utilization_pct: 72, gpu_utilization_pct: 94},
                      {cpu_rpm: 4800, cpu_temp: 88, gpu_rpm: 4600, gpu_temp: 79, cpu_utilization_pct: 90, gpu_utilization_pct: 98}]},
        {name: "boxes", mode: "Performance", turbo: "full", settings: {fanPillSeparator: "boxes", barModeExtra: "watts"},
            sensors: [{cpu_rpm: 3600, cpu_temp: 74, gpu_rpm: 3100, gpu_temp: 66}]},
        {name: "icons", mode: "Quiet", turbo: "efficient", settings: {fanPillIcons: true, fanPillAccent: "secondary"},
            sensors: [{cpu_rpm: 1500, cpu_temp: 51, gpu_rpm: 0, gpu_temp: 44}]},
        {name: "minimal", mode: "Battery Saver", turbo: "off", settings: {barDisplay: "icon_only", fanPillShowLabel: false, fanPillShowRpm: false},
            sensors: [{cpu_rpm: 0, cpu_temp: 46, gpu_rpm: 0, gpu_temp: 41}]},
        {name: "light", mode: "Balanced", turbo: "efficient", light: true, sensors: [{cpu_rpm: 2400, cpu_temp: 62, gpu_rpm: 1900, gpu_temp: 55}]},
        {name: "asleep", mode: "Quiet", turbo: "efficient", asleep: true, sensors: [{cpu_rpm: 1800, cpu_temp: 56, gpu_rpm: 0, gpu_temp: 42}]}
    ]
    property var runtime: null
    property int look: 0
    property int sample: 0
    property double waitUntil: 0
    readonly property string dir: Quickshell.env("DELL_TEST_DIR")

    FileView { id: fixtureFile; path: root.dir + "/fixture.json" }
    FileView { id: sensorFile; path: root.dir + "/sensors.json" }
    FileView { id: asleepFile; path: root.dir + "/gpu_asleep" }

    FloatingWindow {
        visible: true; implicitWidth: 1100; implicitHeight: 80; color: Theme.surface
        Rectangle {
            id: strip
            x: 10; y: 10
            // One width for every look, so the README table shows them all at the same scale.
            width: Math.max(pills.width + 32, 800); height: 44
            radius: 14
            color: Theme.surface   // the bar itself; widgets and "boxes" draw their own fill on it
            Row {
                id: pills
                x: 16; anchors.verticalCenter: parent.verticalCenter
                spacing: 22
                Item { id: modeSlot; width: childrenRect.width; height: 30 }
                Item { id: cpuSlot; width: childrenRect.width; height: 30 }
                Item { id: gpuSlot; width: childrenRect.width; height: 30 }
            }
        }
    }
    // The mode chip reads its settings through the plugin service.
    QtObject {
        id: service
        property var pluginDaemonInstances: ({})
        property var availablePlugins: ({awccControls: {permissions: ["settings_read", "settings_write"]}})
        signal pluginDataChanged(string pluginId)
        function getPluginVariants(id) { return []; }
        function loadPluginData(id, key, fallback) { return SettingsData.getPluginSetting(id, key, fallback); }
        function savePluginData(id, key, value) { SettingsData.setPluginSetting(id, key, value); pluginDataChanged(id); return true; }
    }
    Component { id: runtimeComponent; Runtime.AwccRuntime {} }
    Component { id: widgetComponent; Dell.AwccControls {} }

    function apply(entry) {
        var settings = Object.assign({}, base, entry.settings || {});
        for (var key in settings) SettingsData.setPluginSetting("awccControls", key, settings[key]);
        service.pluginDataChanged("awccControls");
        Theme.isLightMode = entry.light === true;
        strip.color = Theme.surface;
        fixtureFile.setText(JSON.stringify({mode: entry.mode, turbo_mode: entry.turbo}));
        if (entry.asleep) asleepFile.setText("1");
        sensorFile.setText(JSON.stringify(entry.sensors[0]));
    }
    function shows(entry, values) {
        return runtime.displayIdentity?.mode === entry.mode && runtime.sensorNumber("cpu_rpm") === values.cpu_rpm
            && runtime.sensorNumber("gpu_temp") === values.gpu_temp && (!entry.asleep || runtime.gpuAsleep);
    }
    Component.onCompleted: {
        DC.Style.theme = Theme; DC.Style.settings = SettingsData;
        runtime = runtimeComponent.createObject(root, {executable: Quickshell.env("DELL_TEST_BACKEND")});
        var parts = [[modeSlot, ""], [cpuSlot, "cpu"], [gpuSlot, "gpu"]];
        for (var part of parts) {
            var widget = widgetComponent.createObject(part[0], {pluginId: "awccControls", pluginService: service, controller: runtime, opacity: 0, width: 0, height: 0});
            if (part[1]) widget.variantId = part[1];
            widget.horizontalBarPill.createObject(part[0]);
        }
        apply(looks[0]);
    }
    Timer {
        interval: 200; repeat: true; running: true
        onTriggered: {
            var entry = root.looks[root.look];
            if (!entry) { console.info("DELL_SMOKE_PASS: bar gallery saved"); Qt.quit(); return; }
            if (Date.now() < root.waitUntil) return;
            if (!root.shows(entry, entry.sensors[root.sample])) return;
            if (root.sample + 1 < entry.sensors.length) {
                // Let the trend line collect a few different readings.
                root.sample++;
                sensorFile.setText(JSON.stringify(entry.sensors[root.sample]));
                return;
            }
            if (root.waitUntil === 0) { root.waitUntil = Date.now() + 900; return; }
            // The grab is asynchronous: move on only once this look is saved.
            root.waitUntil = Number.MAX_VALUE;
            strip.grabToImage(r => {
                r.saveToFile(Quickshell.env("DELL_SHOT_DIR") + "/bar-" + entry.name + ".png");
                root.look++; root.sample = 0; root.waitUntil = 0;
                if (root.looks[root.look]) root.apply(root.looks[root.look]);
            });
        }
    }
    Timer { interval: 90000; running: true; onTriggered: { console.error("DELL_SMOKE_FAIL: bar gallery timeout at look " + root.look); Qt.quit(); } }
}
