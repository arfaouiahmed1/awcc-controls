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
        property var availablePlugins: ({dellCpuFan: {componentPaths: {widget: "./DellCpuFan.qml"}}, dellGpuFan: {componentPaths: {widget: "./DellGpuFan.qml"}}})
        signal pluginDataChanged(string pluginId)
        function getPluginVariants(id) { return [] }
        function forceRescanPlugin(id) { console.info("DELL_UNEXPECTED_RESCAN"); }
    }
    Component.onCompleted: {
        DC.Style.theme = Theme;
        runtime = runtimeComponent.createObject(root, {executable: Quickshell.env("DELL_TEST_BACKEND")});
        cpu = cpuComponent.createObject(content, {pluginService: stub, pluginId: "dellCpuFan",controller:runtime});
        gpu = gpuComponent.createObject(content, {pluginService: stub, pluginId: "dellGpuFan",controller:runtime});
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
                    if (cpu.rpm < 0) return;
                    check(cpu.rpm === 0, "CPU fan fixture reports zero RPM");
                    check(gpu.rpm === 1200, "GPU fan fixture reports 1200 RPM");
                    check(cpu.temperature === 60 && gpu.temperature === 50, "fixture temperatures are read");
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
                    check(named(gpuPill, "tempValue").text === gpu.temperature + "°C", "GPU temperature reads naturally");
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
                    if (cpu.rpm !== -1 || gpu.rpm !== -1) return;
                    check(named(cpuPill, "rpmValue").text === "–" && named(gpuPill, "rpmValue").text === "–", "failed read renders an honest dash");
                    console.info("DELL_FANCHIPS_PASS: failed read shows –");
                    Quickshell.execDetached(["rm", "-f", Quickshell.env("DELL_TEST_DIR") + "/fail_reads"]);
                    step = 4;
                } else if (step === 4) {
                    if (cpu.rpm !== 0 || gpu.rpm !== 1200) return;
                    console.info("DELL_SMOKE_PASS: fan chips read, fail honestly and recover");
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
