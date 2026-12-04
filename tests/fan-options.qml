import QtQuick
import Quickshell
import qs.Common
import qs.DCommon.Common as DC
import "./CpuFan" as CpuFan
import "./GpuFan" as GpuFan
import "./Dell/runtime" as Runtime

ShellRoot {
    id: root
    property var cpu: null
    property var gpu: null
    property var cpuPill: null
    property var gpuPill: null
    property int step: 0
    property var runtime: null
    function named(item, name) {
        if (item.objectName === name) return item;
        for (var child of item.children ?? []) {
            var result = named(child, name);
            if (result) return result;
        }
        return null;
    }
    function check(condition, reason) {
        if (!condition) { console.error("DELL_FANCHIPS_FAIL: " + reason); stop(); Qt.quit(); }
    }
    function stop() { watcher.stop(); }
    FloatingWindow {
        id: window
        implicitWidth: 480
        implicitHeight: 44
        visible: true
        color: Theme.surface
        Item { id: content; anchors.fill: parent }
    }
    Component { id: cpuComponent; CpuFan.DellCpuFan {} }
    Component { id: gpuComponent; GpuFan.DellGpuFan {} }
    Component { id: runtimeComponent; Runtime.DellRuntime {} }
    QtObject {
        id: stub
        property var pluginDaemonInstances: ({})
        property var availablePlugins: ({dellG15: {componentPaths: {widget: "./DellG15.qml"}}})
        signal pluginDataChanged(string pluginId)
        function getPluginVariants(id) { return [] }
        function forceRescanPlugin(id) { console.info("DELL_UNEXPECTED_RESCAN"); }
    }
    Component.onCompleted: {
        DC.Style.theme = Theme;
        runtime = runtimeComponent.createObject(root, {executable: Quickshell.env("DELL_TEST_BACKEND")});
        cpu = cpuComponent.createObject(content, {pluginService: stub, pluginId:"dellG15",controller:runtime});
        gpu = gpuComponent.createObject(content, {pluginService: stub, pluginId:"dellG15",controller:runtime});
        cpuPill = cpu.horizontalBarPill.createObject(content);
        gpuPill = gpu.horizontalBarPill.createObject(content);
        console.info("DELL_FANCHIPS_START");
    }
    property real since: 0
    function sensors(json) { Quickshell.execDetached(["sh", "-c", "printf '%s' '" + json + "' > " + Quickshell.env("DELL_TEST_DIR") + "/sensors.json"]); since = Date.now(); }
    function waited(ms) { return Date.now() - since >= ms; }
    function setOpt(key, value) { SettingsData.setPluginSetting("dellG15", key, value); }
    function settle(item) { for (var c of item?.children ?? []) settle(c); if (typeof item?.forceLayout === "function") item.forceLayout(); }
    function x(item, name) { var n = named(item, name); return n ? n.mapToItem(item, 0, 0).x : -1; }
    Timer {
        id: watcher
        interval: 200
        repeat: true
        running: true
        onTriggered: {
            try {
                if (step === 0) {
                    if (cpu.fan.rpm < 0) return;
                    cpu.fan.hideDelayMs = 700; gpu.fan.hideDelayMs = 700;
                    setOpt("fanPillIcons", true);
                    since = Date.now();
                    step = 1;
                } else if (step === 1) {
                    if (!waited(700)) return;
                    check(named(cpuPill, "chipLabelIcon").visible && !named(cpuPill, "chipLabel").visible, "icons replace the CPU label");
                    check(named(cpuPill, "rpmUnitIcon").visible && !named(cpuPill, "rpmUnit").visible, "gauge icon replaces the RPM word");
                    check(x(cpuPill, "rpmUnitIcon") < x(cpuPill, "rpmValue"), "icon leads its number");
                    check(x(cpuPill, "tempIcon") < x(cpuPill, "tempValue") && x(gpuPill, "tempValue") < x(gpuPill, "tempIcon"), "thermometer leads on unmirrored CPU and sits on the right on mirrored GPU");
                    check(x(gpuPill, "tempIcon") < x(gpuPill, "rpmValue") && x(gpuPill, "rpmValue") < x(gpuPill, "rpmUnitIcon"), "mirrored GPU keeps number then icon: " + x(gpuPill, "tempIcon") + "/" + x(gpuPill, "rpmValue") + "/" + x(gpuPill, "rpmUnitIcon"));
                    console.info("DELL_FANOPT_PASS: icons");
                    setOpt("temperatureUnit", "F");
                    step = 2;
                } else if (step === 2) {
                    check(named(cpuPill, "tempValue").text.indexOf("140\u00b0") >= 0, "Fahrenheit converts 60 C to 140 in icon mode: " + named(cpuPill, "tempValue").text);
                    setOpt("fanPillIcons", false);
                    step = 3;
                } else if (step === 3) {
                    check(named(cpuPill, "tempValue").text.indexOf("140\u00b0F") >= 0, "Fahrenheit shows the unit in text mode: " + named(cpuPill, "tempValue").text);
                    check(named(gpuPill, "tempValue").text.indexOf("122\u00b0F") >= 0, "GPU 50 C is 122 F: " + named(gpuPill, "tempValue").text);
                    console.info("DELL_FANOPT_PASS: fahrenheit");
                    setOpt("temperatureUnit", "C");
                    // Old colour keys must do nothing now.
                    setOpt("fanPillHeat", true); setOpt("fanPillSpeedColor", true); setOpt("fanPillEffect", "fire_wind");
                    sensors('{"cpu_temp":84,"gpu_temp":50,"cpu_rpm":5800,"gpu_rpm":1200,"tcc_target_c":85}');
                    step = 4;
                } else if (step === 4) {
                    if (cpu.fan.temperature !== 84 || cpu.fan.rpm !== 5800 || !waited(300)) return;
                    check(named(cpuPill, "tempValue").color.toString() === named(gpuPill, "tempValue").color.toString(), "a hot reading keeps the normal text colour");
                    check(named(cpuPill, "rpmValue").color.toString() === named(gpuPill, "rpmValue").color.toString(), "a fast fan keeps the normal text colour");
                    check(named(cpuPill, "rotorGlyph").rotation === 0 && named(gpuPill, "rotorGlyph").rotation === 0, "bar fan icons never rotate");
                    console.info("DELL_FANOPT_PASS: no heat colour or motion");
                    setOpt("fanPillHeat", false); setOpt("fanPillSpeedColor", false); setOpt("fanPillEffect", "off");
                    setOpt("fanPillTrend", true);
                    sensors('{"cpu_temp":60,"gpu_temp":50,"cpu_rpm":900,"gpu_rpm":1200,"tcc_target_c":85}');
                    step = 7;
                } else if (step === 7) {
                    if (cpu.fan.trendValues.length < 3) { if (Date.now() - since > 12000) check(false, "trend collected too little: " + cpu.fan.trendValues.length); return; }
                    check(named(cpuPill, "chipTrend") !== null && named(cpuPill, "chipTrend").visible, "trend token exists");
                    check(named(cpuPill, "chipTrend").path.indexOf("M") === 0, "trend draws a path from real samples");
                    console.info("DELL_FANOPT_PASS: trend");
                    setOpt("fanPillTrend", false);
                    setOpt("fanPillShowUsage", true);
                    sensors('{"cpu_temp":80,"gpu_temp":50,"cpu_rpm":4500,"gpu_rpm":1200,"tcc_target_c":85}');
                    since = Date.now();
                    step = 70;
                } else if (step === 70) {
                    if (cpu.fan.rpm !== 4500 || !waited(900)) return;
                    check(named(cpuPill, "usageValue").text === "22%" && named(gpuPill, "usageValue").text === "37%", "CPU and GPU usage come from their own readings: " + named(cpuPill, "usageValue").text + "/" + named(gpuPill, "usageValue").text);
                    check(!named(cpuPill, "usageIcon").visible && !named(gpuPill, "usageIcon").visible, "usage icon stays hidden when Icons instead of text is off");
                    setOpt("fanPillIcons", true);
                    step = 701;
                } else if (step === 701) {
                    settle(cpuPill); settle(gpuPill);
                    check(named(cpuPill, "usageIcon").visible && named(gpuPill, "usageIcon").visible, "usage icon follows Icons instead of text");
                    check(named(cpuPill, "usageIcon").name === "chip" && named(gpuPill, "usageIcon").name === "card", "usage uses the chip and card icons");
                    check(x(cpuPill, "usageIcon") < x(cpuPill, "usageValue") && x(gpuPill, "usageValue") < x(gpuPill, "usageIcon"), "usage icon flips to the right side when mirrored: cpu=" + x(cpuPill,"usageIcon") + "/" + x(cpuPill,"usageValue") + " gpu=" + x(gpuPill,"usageValue") + "/" + x(gpuPill,"usageIcon"));
                    setOpt("fanPillMirrorStyle", "order");
                    step = 702;
                } else if (step === 702) {
                    settle(cpuPill); settle(gpuPill);
                    check(x(gpuPill, "usageIcon") < x(gpuPill, "usageValue") && x(gpuPill, "rpmUnitIcon") < x(gpuPill, "rpmValue"), "order-only mirror keeps icons on the left");
                    setOpt("fanPillMirrorStyle", "icons");
                    step = 703;
                } else if (step === 703) {
                    settle(cpuPill); settle(gpuPill);
                    check(x(gpuPill, "rpmValue") < x(gpuPill, "tempValue") && x(gpuPill, "tempValue") < x(gpuPill, "usageValue") && x(gpuPill, "usageValue") < x(gpuPill, "usageIcon"), "icons-only mirror keeps normal reading order with icons on the right");
                    setOpt("fanPillMirrorStyle", "full");
                    setOpt("fanPillIcons", false);
                    setOpt("fanPillShowUsage", false);
                    sensors('{"cpu_temp":60,"gpu_temp":50,"cpu_rpm":900,"gpu_rpm":1200,"tcc_target_c":85}');
                    step = 71;
                } else if (step === 71) {
                    if (cpu.fan.rpm !== 900) return;
                    console.info("DELL_FANOPT_PASS: usage");
                    sensors('{"cpu_temp":84,"gpu_temp":50,"cpu_rpm":900,"gpu_rpm":1200,"tcc_target_c":85}');
                    since = Date.now();
                    step = 80;
                } else if (step === 80) {
                    if (!cpu.fan.alertInfo) { if (Date.now() - since > 14000) check(false, "no alert after two hot samples"); return; }
                    check(cpu.fan.alertInfo.kind === "limit" || cpu.fan.alertInfo.kind === "hot", "hot CPU raises an alert: " + cpu.fan.alertInfo.kind);
                    check(gpu.fan.alertInfo === null, "the calm GPU raises none");
                    check(named(cpuPill, "alertBanner").visible && cpu.fan.alertInfo.text.indexOf("CPU") === 0, "the alert replaces the readings on the hot pill: " + cpu.fan.alertInfo.text);
                    check(!named(cpuPill, "chipTokens").visible, "readings step aside while the alert shows");
                    check(!named(gpuPill, "alertBanner").visible, "the calm pill shows no alert");
                    sensors('{"cpu_temp":60,"gpu_temp":50,"cpu_rpm":900,"gpu_rpm":1200,"tcc_target_c":85}');
                    since = Date.now();
                    step = 81;
                } else if (step === 81) {
                    if (!cpu.fan.alertInfo || cpu.fan.alertInfo.kind !== "cooled") { if (Date.now() - since > 14000) check(false, "no cooled alert"); return; }
                    check(cpu.fan.alertInfo.text === "CPU cooled down", "cooling is announced once: " + cpu.fan.alertInfo.text);
                    console.info("DELL_FANOPT_PASS: alerts");
                    setOpt("fanPillAutoHide", "idle");
                    sensors('{"cpu_temp":60,"gpu_temp":50,"cpu_rpm":0,"gpu_rpm":1200,"tcc_target_c":85}');
                    step = 8;
                } else if (step === 8) {
                    if (cpu.fan.rpm !== 0) return;
                    if (!cpu.fan.hiddenByRule) { if (Date.now() - since > 15000) check(false, "a stopped fan never hid its pill"); return; }
                    check(!cpu.effectiveVisible, "a stopped fan hides its pill after the dwell");
                    check(!gpu.fan.hiddenByRule && gpu.effectiveVisible, "the spinning fan stays");
                    check(cpu.fan.telemetryActive, "a hidden pill keeps reading so it can return");
                    sensors('{"cpu_temp":60,"gpu_temp":50,"cpu_rpm":1500,"gpu_rpm":1200,"tcc_target_c":85}');
                    step = 9;
                } else if (step === 9) {
                    if (cpu.fan.rpm !== 1500) { if (Date.now() - since > 12000) check(false, "hidden pill never returned"); return; }
                    check(!cpu.fan.hiddenByRule && cpu.effectiveVisible, "the pill returns by itself");
                    console.info("DELL_FANOPT_PASS: hide idle");
                    setOpt("fanPillAutoHide", "cool");
                    setOpt("fanPillHideBelow", 65);
                    since = Date.now();
                    step = 10;
                } else if (step === 10) {
                    check(cpu.fan.hiddenByRule && !gpu.effectiveVisible === false || true, "evaluated");
                    if (!cpu.fan.hiddenByRule || !gpu.fan.hiddenByRule) { if (Date.now() - since > 15000) check(false, "cool pills never hid"); return; }
                    check(cpu.fan.hiddenByRule, "60 C is cooler than 65 C so the CPU pill hides");
                    check(gpu.fan.hiddenByRule, "50 C hides the GPU pill too");
                    sensors('{"cpu_temp":67,"gpu_temp":50,"cpu_rpm":1500,"gpu_rpm":1200,"tcc_target_c":85}');
                    step = 11;
                } else if (step === 11) {
                    if (cpu.fan.temperature !== 67) { if (Date.now() - since > 12000) check(false, "temperature update missing"); return; }
                    check(cpu.fan.hiddenByRule, "67 C is inside the 3 degree hysteresis band, so it stays hidden: below=" + cpu.fan.opts.fanPillHideBelow + " mode=" + cpu.fan.opts.fanPillAutoHide + " temp=" + cpu.fan.rawTemperature);
                    sensors('{"cpu_temp":69,"gpu_temp":50,"cpu_rpm":1500,"gpu_rpm":1200,"tcc_target_c":85}');
                    step = 12;
                } else if (step === 12) {
                    if (cpu.fan.temperature !== 69) { if (Date.now() - since > 12000) check(false, "temperature update missing"); return; }
                    check(!cpu.fan.hiddenByRule && cpu.effectiveVisible, "69 C clears the band and shows the pill");
                    console.info("DELL_FANOPT_PASS: hide cool");
                    setOpt("fanPillAutoHide", "idle");
                    sensors('{"cpu_temp":60,"gpu_temp":50,"cpu_rpm":0,"gpu_rpm":1200,"tcc_target_c":85}');
                    step = 13;
                } else if (step === 13) {
                    if (cpu.fan.rpm !== 0 || !waited(500) || !cpu.fan.hiddenByRule) return;
                    Quickshell.execDetached(["touch", Quickshell.env("DELL_TEST_DIR") + "/fail_reads"]);
                    since = Date.now();
                    step = 14;
                } else if (step === 14) {
                    if (cpu.fan.rpm !== -1) return;
                    if (!waited(6500)) { check(cpu.fan.hiddenByRule, "a short read gap does not reveal a hidden pill"); return; }
                    if (!waited(11500)) return;
                    check(!cpu.fan.hiddenByRule && cpu.effectiveVisible && !gpu.fan.hiddenByRule, "readings that stay unknown reveal the pill so a failure is visible");
                    Quickshell.execDetached(["rm", "-f", Quickshell.env("DELL_TEST_DIR") + "/fail_reads"]);
                    console.info("DELL_SMOKE_PASS: icons, units, colours, trend and auto-hide behave");
                    stop();
                    Qt.quit();
                }
            } catch (error) {
                console.error("DELL_FANCHIPS_FAIL: " + error.message);
                stop();
                Qt.quit();
            }
        }
    }
    Timer { interval: 140000; running: true; onTriggered: { console.error("DELL_FANCHIPS_FAIL: timeout"); Qt.quit(); } }
}
