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
    property var late: null
    property var latePill: null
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
    Component { id: runtimeComponent; Runtime.AwccRuntime {} }
    QtObject {
        id: stub
        property var pluginDaemonInstances: ({})
        property var availablePlugins: ({awccControls: {componentPaths: {widget: "./AwccControls.qml"}}})
        signal pluginDataChanged(string pluginId)
        function getPluginVariants(id) { return [] }
        function forceRescanPlugin(id) { console.info("DELL_UNEXPECTED_RESCAN"); }
    }
    Component.onCompleted: {
        DC.Style.theme = Theme;
        runtime = runtimeComponent.createObject(root, {executable: Quickshell.env("DELL_TEST_BACKEND")});
        cpu = cpuComponent.createObject(content, {pluginService: stub, pluginId:"awccControls",controller:runtime});
        gpu = gpuComponent.createObject(content, {pluginService: stub, pluginId:"awccControls",controller:runtime});
        cpuPill = cpu.horizontalBarPill.createObject(content);
        gpuPill = gpu.horizontalBarPill.createObject(content);
        console.info("DELL_FANCHIPS_START");
    }
    Timer {
        id: watcher
        interval: 150
        repeat: true
        running: true
        onTriggered: {
            try {
                if (step === 0) {
                    if (cpu.fan.rpm < 0) return;
                    check(cpu.fan.rpm === 0, "CPU fan fixture reports zero RPM");
                    check(gpu.fan.rpm === 1200, "GPU fan fixture reports 1200 RPM");
                    check(cpu.fan.temperature === 60 && gpu.fan.temperature === 50, "fixture temperatures are read");
                    console.info("DELL_FANCHIPS_PASS: rpm, temperatures and zero reading");
                    step = 1;
                } else if (step === 1) {
                    check(named(cpuPill, "chipLabel") !== null && named(cpuPill, "rpmValue") !== null, "CPU chip renders label and value");
                    check(named(gpuPill, "chipLabel") !== null && named(gpuPill, "rpmValue") !== null, "GPU chip renders label and value");
                    check(named(cpuPill, "rotorGlyph") !== null && named(gpuPill, "rotorGlyph") !== null, "both rotors render");
                    check(named(cpuPill, "rotorGlyph").mapToItem(cpuPill, 0, 0).x < named(cpuPill, "chipLabel").mapToItem(cpuPill, 0, 0).x, "CPU chip keeps the rotor first");
                    check(named(gpuPill, "tempValue").mapToItem(gpuPill, 0, 0).x < named(gpuPill, "rpmValue").mapToItem(gpuPill, 0, 0).x, "GPU chip reverses the whole token order");
                    check(named(gpuPill, "chipLabel").mapToItem(gpuPill, 0, 0).x < named(gpuPill, "rotorGlyph").mapToItem(gpuPill, 0, 0).x, "GPU chip ends with the rotor");
                    check(named(gpuPill, "chipTokens").layoutDirection === Qt.LeftToRight, "GPU chip keeps a left-to-right reading direction");
                    check(named(gpuPill, "tempValue").text === gpu.fan.temperature + "°C", "GPU temperature reads naturally");
                    var gDot = named(gpuPill, "chipDot"), cDot = named(cpuPill, "chipDot");
                    check(gDot !== null && cDot !== null, "each pill separates speed and temperature with one dot");
                    check(named(gpuPill, "tempValue").mapToItem(gpuPill, 0, 0).x < gDot.mapToItem(gpuPill, 0, 0).x && gDot.mapToItem(gpuPill, 0, 0).x < named(gpuPill, "rpmValue").mapToItem(gpuPill, 0, 0).x, "GPU dot sits between temperature and speed");
                    check(named(cpuPill, "rpmUnit").mapToItem(cpuPill, 0, 0).x < cDot.mapToItem(cpuPill, 0, 0).x && cDot.mapToItem(cpuPill, 0, 0).x < named(cpuPill, "tempValue").mapToItem(cpuPill, 0, 0).x, "CPU dot sits between speed and temperature");
                    check(named(gpuPill, "tempValue").horizontalAlignment === Text.AlignRight, "GPU temperature token keeps its separator on the RPM side");
                    step = 2;
                } else if (step === 2) {
                    Quickshell.execDetached(["touch", Quickshell.env("DELL_TEST_DIR") + "/fail_reads"]);
                    console.info("DELL_FANCHIPS_PASS: injected read failure");
                    step = 3;
                } else if (step === 3) {
                    if (cpu.fan.rpm !== -1 || gpu.fan.rpm !== -1) return;
                    check(named(cpuPill, "rpmValue").text === "–" && named(gpuPill, "rpmValue").text === "–", "failed read renders an honest dash");
                    console.info("DELL_FANCHIPS_PASS: failed read shows –");
                    Quickshell.execDetached(["rm", "-f", Quickshell.env("DELL_TEST_DIR") + "/fail_reads"]);
                    step = 4;
                } else if (step === 4) {
                    if (cpu.fan.rpm !== 0 || gpu.fan.rpm !== 1200) return;
                    // DMS assigns variantId after creating the widget; a bare entry starts as the mode chip.
                    late = Qt.createComponent("./Dell/AwccControls.qml").createObject(content, {pluginService: stub, pluginId: "awccControls", controller: runtime});
                    latePill = late.horizontalBarPill.createObject(content);
                    check(late.device === "mode" && named(latePill, "modeLabel") !== null && named(latePill, "rpmValue") === null, "a widget without a variant is the mode chip");
                    check(!late.fan.active && late.fan.leasedController === null, "the mode chip holds no fan telemetry lease");
                    late.variantId = "gpu";
                    step = 5;
                } else if (step === 5) {
                    check(late.device === "gpu" && named(latePill, "rpmValue") !== null && named(latePill, "modeLabel") === null, "a variant set after creation turns the same widget into the GPU fan");
                    check(late.fan.active && late.fan.leasedController === runtime, "the GPU variant takes its telemetry lease");
                    late.variantId = "bogus";
                    step = 6;
                } else if (step === 6) {
                    check(late.device === "mode" && !late.fan.active && late.fan.leasedController === null, "an unknown variant falls back to the mode chip and releases the lease");
                    Quickshell.execDetached(["touch", Quickshell.env("DELL_TEST_DIR") + "/gpu_asleep"]);
                    step = 7;
                } else if (step === 7) {
                    if (!runtime.gpuAsleep) return;
                    check(gpu.fan.asleep && !cpu.fan.asleep, "only the GPU pill goes to sleep");
                    check(named(gpuPill, "asleepLabel").visible && !named(gpuPill, "chipTokens").visible, "the GPU pill shows Asleep instead of readings");
                    check(!named(cpuPill, "asleepLabel").visible && named(cpuPill, "chipTokens").visible, "the CPU pill keeps its readings");
                    check(gpu.fan.usagePercent === null, "no utilization while asleep, never 0%");
                    check(gpu.fan.tooltip.indexOf("asleep") >= 0 && gpu.fan.tooltip.indexOf("Board sensor") >= 0, "the tooltip explains the remaining readings: " + gpu.fan.tooltip);
                    Quickshell.execDetached(["rm", "-f", Quickshell.env("DELL_TEST_DIR") + "/gpu_asleep"]);
                    step = 8;
                } else if (step === 8) {
                    if (runtime.gpuAsleep) return;
                    check(!named(gpuPill, "asleepLabel").visible && named(gpuPill, "chipTokens").visible, "waking the GPU brings the readings back");
                    Quickshell.execDetached(["touch", Quickshell.env("DELL_TEST_DIR") + "/gpu_asleep"]);
                    runtime.healthy = false;
                    check(!runtime.gpuAsleep && !gpu.fan.asleep, "an unhealthy runtime never claims the GPU is asleep");
                    Quickshell.execDetached(["rm", "-f", Quickshell.env("DELL_TEST_DIR") + "/gpu_asleep"]);
                    console.info("DELL_SMOKE_PASS: fan chips read, fail honestly and recover; variants switch after creation; GPU sleep is shown honestly");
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
    Timer { interval: 20000; running: true; onTriggered: { console.error("DELL_FANCHIPS_FAIL: timeout"); Qt.quit(); } }
}
