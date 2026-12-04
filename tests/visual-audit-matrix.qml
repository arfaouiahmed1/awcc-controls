import QtQuick
import Quickshell
import qs.Common
import qs.DCommon.Common as DC
import qs.DCommon.Widgets
import "./Dell" as Dell
import "./Dell/ui" as UI
import "./CpuFan" as CpuFan
import "./GpuFan" as GpuFan

// Comprehensive GPU visual audit matrix across every surface and option permutation (inert fixture data only).
ShellRoot {
    id: root
    property int sheet: 0
    function check(ok, msg) { if (!ok) throw new Error(msg); }

    QtObject {
        id: svc
        property int telemetrySubscribers: 0
        property int expandedPanels: 0
        property bool healthy: true
        property bool telemetryStale: false
        property bool stale: false
        property bool busy: false
        property bool pending: false
        property bool canAct: true
        property string error: ""
        property string modeName: "Balanced"
        property string turboName: "efficient"
        property var identity: ({mode: modeName, turbo: turboName})
        property var displayIdentity: ({mode: modeName, turbo: turboName})
        property var customPolicy: ({
            available: true, managed: true, stale: false,
            saved: {power_w: 55, target_c: 88},
            active: {power_w: 55, target_c: 88},
            limits: {power_min_w: 15, power_max_w: 115, target_min_c: 65, target_max_c: 95}
        })
        property var startupPolicy: ({state: "verified"})
        property var snapshot: ({
            mode: modeName, turbo_mode: turboName, gpu_pstate: "P0", gpu_suspended: false,
            sampled_at_ms: Date.now(), mode_sampled_at_ms: Date.now(), tcc_target_c: 85,
            cpu_power_w: 42.5, power_limit_w: 65, gpu_power_w: 68.0,
            gpu_vram_used_mb: 2840, gpu_vram_total_mb: 6144,
            cpu_utilization_pct: 58, gpu_utilization_pct: 84
        })
        property var sensorMap: ({cpu_rpm: 1312, cpu_temp: 56, gpu_rpm: 1384, gpu_temp: 56})
        function sensorNumber(key) { return key in sensorMap ? sensorMap[key] : null; }
        function sensorValue(key, unit) { var v = sensorNumber(key); return v === null ? "Unavailable" : v + unit; }
        function metricNumber(key) { return key in snapshot ? snapshot[key] : null; }
        function metricValue(key, unit) { var v = metricNumber(key); return v === null ? "Unavailable" : v + unit; }
        function act(k, v) {}
        function refresh() {}
    }

    QtObject {
        id: hotSvc
        property int telemetrySubscribers: 0
        property bool healthy: true
        property bool telemetryStale: false
        property var displayIdentity: ({mode: "Performance", turbo: "full"})
        property var snapshot: ({
            mode: "Performance", turbo_mode: "full", gpu_pstate: "P0", gpu_suspended: false,
            sampled_at_ms: Date.now(), mode_sampled_at_ms: Date.now(), tcc_target_c: 85,
            cpu_power_w: 62, power_limit_w: 65, gpu_power_w: 95,
            gpu_vram_used_mb: 4200, gpu_vram_total_mb: 6144,
            cpu_utilization_pct: 88, gpu_utilization_pct: 96
        })
        function sensorNumber(key) {
            var m = {cpu_rpm: 5100, cpu_temp: 83, gpu_rpm: 4700, gpu_temp: 79};
            return key in m ? m[key] : null;
        }
        function metricNumber(key) { return key in snapshot ? snapshot[key] : null; }
    }

    FloatingWindow {
        id: win
        visible: true
        implicitWidth: 1120
        implicitHeight: 920
        color: Theme.surface

        // ---- SHEET 0: Desktop widgets across opacities (0%, 40%, 80%, 100%) over a bright+dark sky/grass gradient wallpaper ----
        Item {
            id: sheetDesktop
            visible: root.sheet === 0
            width: 1100; height: 880
            // Simulated bright clouds + dark grass wallpaper to stress-test contrast & transparency!
            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#7db2e8" }
                    GradientStop { position: 0.35; color: "#f6d7b0" }
                    GradientStop { position: 0.65; color: "#4e6d50" }
                    GradientStop { position: 1.0; color: "#1c2620" }
                }
            }
            Column {
                anchors.fill: parent; anchors.margins: 16; spacing: 14
                Repeater {
                    model: [0, 40, 80, 100]
                    Row {
                        required property int modelData
                        width: parent.width; spacing: 14
                        StyledText {
                            width: 48; text: modelData + "%"; font.weight: Font.Black; font.pixelSize: Theme.fontSizeMedium; color: "#ffffff"
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Dell.DesktopFan {
                            width: 240; height: 136; widgetWidth: width; widgetHeight: height
                            controller: svc; instanceId: "d-cpu-" + modelData
                            instanceData: ({config: {sensor: "cpu", desktopBackgroundOpacity: modelData}})
                        }
                        Dell.DesktopFan {
                            width: 240; height: 136; widgetWidth: width; widgetHeight: height
                            controller: svc; instanceId: "d-gpu-" + modelData
                            instanceData: ({config: {sensor: "gpu", desktopBackgroundOpacity: modelData, desktopMainReading: "temperature"}})
                        }
                        Dell.DesktopFan {
                            width: 500; height: 136; widgetWidth: width; widgetHeight: height
                            controller: svc; instanceId: "d-both-" + modelData
                            instanceData: ({config: {sensor: "both", desktopBackgroundOpacity: modelData}})
                        }
                    }
                }
                // Bottom row: hot Fire+Air & Lava+Air at 0% and 85%, plus narrow stacked combined card
                Row {
                    width: parent.width; spacing: 14
                    StyledText { width: 48; text: "HOT"; font.weight: Font.Black; font.pixelSize: Theme.fontSizeMedium; color: "#ffffff"; anchors.verticalCenter: parent.verticalCenter }
                    Dell.DesktopFan {
                        id: hotCpu0
                        width: 240; height: 140; widgetWidth: width; widgetHeight: height
                        controller: hotSvc; instanceId: "d-hot-0"
                        instanceData: ({config: {sensor: "cpu", desktopBackgroundOpacity: 0, desktopAmbient: "fire_wind"}})
                    }
                    Dell.DesktopFan {
                        id: hotGpu85
                        width: 240; height: 140; widgetWidth: width; widgetHeight: height
                        controller: hotSvc; instanceId: "d-hot-85"
                        instanceData: ({config: {sensor: "gpu", desktopBackgroundOpacity: 85, desktopAmbient: "both"}})
                    }
                    Dell.DesktopFan {
                        id: hotBoth85
                        width: 500; height: 140; widgetWidth: width; widgetHeight: height
                        controller: hotSvc; instanceId: "d-hot-both"
                        instanceData: ({config: {sensor: "both", desktopBackgroundOpacity: 85, desktopAmbient: "fire_wind"}})
                    }
                }
            }
        }

        // ---- SHEET 1: Bar pills, all icons, all separators, subtle vs load ambient, all 6 modes ----
        Rectangle {
            id: sheetBar
            visible: root.sheet === 1
            width: 1080; height: 760
            color: "#111418"
            Column {
                anchors.fill: parent; anchors.margins: 20; spacing: 18

                StyledText { text: "ALL 6 MODE GLYPHS + BAR GLYPHS (16px & 24px)"; color: "#9aa4b2"; font.pixelSize: 12; font.weight: Font.Bold }
                Row {
                    spacing: 16
                    Repeater {
                        model: ["Battery Saver", "Quiet", "Balanced", "Performance", "Custom", "G-Mode"]
                        Rectangle {
                            required property string modelData
                            height: 36; width: r1.implicitWidth + 24; radius: 18; color: Theme.surfaceContainerHigh
                            Row { id: r1; anchors.centerIn: parent; spacing: 8
                                UI.ModeGlyph { mode: modelData; filled: true; size: 18; color: modelData === "G-Mode" ? Theme.error : Theme.primary; anchors.verticalCenter: parent.verticalCenter }
                                StyledText { text: modelData; color: Theme.surfaceText; font.pixelSize: 13; font.weight: Font.DemiBold; anchors.verticalCenter: parent.verticalCenter }
                            }
                        }
                    }
                }
                Row {
                    spacing: 14
                    Repeater {
                        model: ["fan", "chip", "card", "vram", "bolt", "thermo", "gauge", "flame", "check", "hourglass"]
                        Rectangle {
                            required property string modelData
                            height: 36; width: r2.implicitWidth + 20; radius: 18; color: Theme.surfaceContainerHigh
                            Row { id: r2; anchors.centerIn: parent; spacing: 6
                                UI.BarGlyph { name: modelData; size: 16; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter }
                                UI.BarGlyph { name: modelData; size: 22; color: Theme.secondary; anchors.verticalCenter: parent.verticalCenter }
                                StyledText { text: modelData; color: Theme.surfaceText; font.pixelSize: 12; anchors.verticalCenter: parent.verticalCenter }
                            }
                        }
                    }
                }

                StyledText { text: "BAR FAN PILL VARIANTS (DEFAULT / NO-LABEL / ICONS / BOXES / USAGE+TREND / SUBTLE AMBIENT)"; color: "#9aa4b2"; font.pixelSize: 12; font.weight: Font.Bold }
                // Host real FanPill instances via a container column populated in Component.onCompleted
                Column { id: barVariants; width: parent.width; spacing: 12 }
            }
        }

        // ---- SHEET 2: Panel Custom Mode (with preset chips), G-Mode, Stale/Error ----
        Rectangle {
            id: sheetPanel
            visible: root.sheet === 2
            width: 1120; height: 840
            color: Theme.surface
            Row {
                anchors.fill: parent; anchors.margins: 16; spacing: 16
                UI.DellPanel { id: panelCustom; width: 540; service: svc; settings: ({}) }
                Column {
                    width: 532; spacing: 16
                    // Settings live previews (Bar + Fan + Desktop)
                    UI.DellSettingsView { id: settingsFan; width: parent.width; category: "fan"; fixedCategory: true; heading: "Bar fans."; service: hotSvc; settings: ({fanPillEffect: "fire_wind", fanPillIcons: true, fanPillTrend: true, fanPillShowUsage: true}) }
                }
            }
        }

        // ---- SHEET 3: Light Mode Desktop + Alert Banners + Desktop/Bar Settings Previews ----
        Item {
            id: sheetLight
            visible: root.sheet === 3
            width: 1120; height: 820
            Rectangle {
                anchors.fill: parent
                color: Theme.surface
            }
            Column {
                anchors.fill: parent; anchors.margins: 16; spacing: 16
                StyledText { text: "LIGHT MODE DESKTOP WIDGETS (0% / 40% / 80% / HOT FIRE+AIR)"; color: Theme.surfaceVariantText; font.pixelSize: 12; font.weight: Font.Bold }
                Rectangle {
                    width: parent.width; height: 164; radius: 16
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "#7db2e8" }
                        GradientStop { position: 0.5; color: "#f6d7b0" }
                        GradientStop { position: 1.0; color: "#3b563d" }
                    }
                    Row {
                        anchors.centerIn: parent; spacing: 14
                        Dell.DesktopFan { width: 240; height: 136; widgetWidth: width; widgetHeight: height; controller: svc; instanceId: "l-0"; instanceData: ({config: {sensor: "cpu", desktopBackgroundOpacity: 0}}) }
                        Dell.DesktopFan { width: 240; height: 136; widgetWidth: width; widgetHeight: height; controller: svc; instanceId: "l-40"; instanceData: ({config: {sensor: "gpu", desktopBackgroundOpacity: 40}}) }
                        Dell.DesktopFan { width: 520; height: 136; widgetWidth: width; widgetHeight: height; controller: hotSvc; instanceId: "l-both"; instanceData: ({config: {sensor: "both", desktopBackgroundOpacity: 85, desktopAmbient: "fire_wind"}}) }
                    }
                }
                StyledText { text: "LIGHT MODE BAR PILLS + ALERT BANNER"; color: Theme.surfaceVariantText; font.pixelSize: 12; font.weight: Font.Bold }
                Column { id: lightBarVariants; width: parent.width; spacing: 10 }
                StyledText { text: "DESKTOP SETTINGS LIVE PREVIEW (LIGHT MODE)"; color: Theme.surfaceVariantText; font.pixelSize: 12; font.weight: Font.Bold }
                UI.DellSettingsView { width: parent.width; category: "desktop"; fixedCategory: true; heading: "Desktop fans."; service: hotSvc; settings: ({desktopAmbient: "both", desktopBackgroundOpacity: 80}) }
            }
        }
    }

    // Helper for bar pill variant rows
    Component {
        id: barPillSampleComp
        Rectangle {
            property var cfg: ({})
            property string title: ""
            property var ctrl: svc
            property var alertMsg: null
            width: 1020; height: 42; radius: 10; color: Theme.surfaceContainerLow
            Row {
                anchors.verticalCenter: parent.verticalCenter; x: 12; spacing: 16
                StyledText { width: 195; text: title; color: Theme.surfaceVariantText; font.pixelSize: 12; anchors.verticalCenter: parent.verticalCenter }
                Rectangle {
                    id: cpuCapsule
                    height: 30; width: cpuHolder.implicitWidth + 20; radius: 15
                    color: cfg.fanPillSeparator === "boxes" ? "transparent" : Theme.surfaceContainerHigh
                    anchors.verticalCenter: parent.verticalCenter
                    Item { id: cpuHolder; anchors.centerIn: parent; implicitWidth: childrenRect.width; implicitHeight: childrenRect.height }
                }
                Rectangle {
                    id: gpuCapsule
                    height: 30; width: gpuHolder.implicitWidth + 20; radius: 15
                    color: cfg.fanPillSeparator === "boxes" ? "transparent" : Theme.surfaceContainerHigh
                    anchors.verticalCenter: parent.verticalCenter
                    Item { id: gpuHolder; anchors.centerIn: parent; implicitWidth: childrenRect.width; implicitHeight: childrenRect.height }
                }
            }
            CpuFan.DellCpuFan { id: cObj; opacity: 0; controller: ctrl; widgetThickness: 30; barSpacing: 6; settingsOverride: cfg }
            GpuFan.DellGpuFan { id: gObj; opacity: 0; controller: ctrl; widgetThickness: 30; barSpacing: 6; settingsOverride: cfg }
            Component.onCompleted: {
                if (cfg.fanPillTrend) {
                    cObj.trendValues = [68, 71, 74, 73, 77, 80, 82, 83];
                    gObj.trendValues = [64, 66, 69, 71, 74, 76, 78, 79];
                }
                if (alertMsg) {
                    cObj.alertInfo = alertMsg.cpu;
                    gObj.alertInfo = alertMsg.gpu;
                }
                cObj.horizontalBarPill.createObject(cpuHolder);
                gObj.horizontalBarPill.createObject(gpuHolder);
            }
        }
    }

    Component.onCompleted: {
        DC.Style.theme = Theme;
        DC.Style.settings = SettingsData;
        SettingsData.interfaceStyle = "expressive";
        Theme.isLightMode = false;
        hotCpu0.histories = {cpu: [2600, 3200, 3800, 4400, 4900, 5100], gpu: []};
        hotGpu85.histories = {cpu: [], gpu: [2200, 2900, 3500, 4100, 4500, 4700]};
        hotBoth85.histories = {cpu: [2600, 3200, 3800, 4400, 4900, 5100], gpu: [2200, 2900, 3500, 4100, 4500, 4700]};
        var variants = [
            {title: "Default (dot)", cfg: {}, ctrl: svc},
            {title: "No label, no dot (your bar)", cfg: {fanPillShowLabel: false, fanPillSeparator: "none", fanPillMirrorGpu: false}, ctrl: svc},
            {title: "Icons mode (dot)", cfg: {fanPillIcons: true}, ctrl: svc},
            {title: "Separate boxes + Fire+Air", cfg: {fanPillSeparator: "boxes", fanPillEffect: "fire_wind"}, ctrl: hotSvc},
            {title: "Icons + Usage + Trend", cfg: {fanPillIcons: true, fanPillShowUsage: true, fanPillTrend: true, fanPillHeat: true}, ctrl: hotSvc},
            {title: "Subtle mode (1312 RPM / 56°C)", cfg: {ambientMode: "subtle", fanPillEffect: "fire_wind"}, ctrl: svc},
            {title: "High load Lava+Air", cfg: {fanPillEffect: "both", fanPillHeat: true}, ctrl: hotSvc},
            {title: "High load Fire+Air", cfg: {fanPillEffect: "fire_wind", fanPillHeat: true}, ctrl: hotSvc},
            {title: "Alert banners (hot / cooled)", cfg: {}, ctrl: hotSvc, alertMsg: {cpu: {kind: "hot", device: "cpu", text: "CPU hot · 84°C"}, gpu: {kind: "cooled", device: "gpu", text: "GPU cooled down"}}},
            {title: "Alert banners (limit / fan maxed)", cfg: {}, ctrl: hotSvc, alertMsg: {cpu: {kind: "limit", device: "cpu", text: "CPU at its limit"}, gpu: {kind: "fan", device: "gpu", text: "GPU fan maxed"}}}
        ];
        for (var v of variants) barPillSampleComp.createObject(barVariants, v);
        var lightVars = [
            {title: "Light: No label, no dot", cfg: {fanPillShowLabel: false, fanPillSeparator: "none", fanPillMirrorGpu: false}, ctrl: svc},
            {title: "Light: High load Fire+Air", cfg: {fanPillEffect: "fire_wind", fanPillHeat: true}, ctrl: hotSvc},
            {title: "Light: Separate boxes + Lava", cfg: {fanPillSeparator: "boxes", fanPillEffect: "both"}, ctrl: hotSvc},
            {title: "Light: Alerts (hot / cooled)", cfg: {}, ctrl: hotSvc, alertMsg: {cpu: {kind: "hot", device: "cpu", text: "CPU hot · 84°C"}, gpu: {kind: "cooled", device: "gpu", text: "GPU cooled down"}}}
        ];
        for (var lv of lightVars) barPillSampleComp.createObject(lightBarVariants, lv);
    }

    Timer {
        interval: 800; repeat: true; running: true
        onTriggered: {
            try {
                if (sheet === 0) {
                    check(sheetDesktop.grabToImage(r => {
                        check(r.saveToFile(Quickshell.env("DELL_SHOT_DIR")+"/audit-desktop-widgets.png"), "save sheet 0");
                        console.info("AUDIT_CAPTURED: desktop");
                        root.sheet = 1;
                    }), "grab sheet 0");
                } else if (sheet === 1) {
                    check(sheetBar.grabToImage(r => {
                        check(r.saveToFile(Quickshell.env("DELL_SHOT_DIR")+"/audit-bar-pills.png"), "save sheet 1");
                        console.info("AUDIT_CAPTURED: bar");
                        svc.modeName = "Custom";
                        root.sheet = 2;
                    }), "grab sheet 1");
                } else if (sheet === 2) {
                    check(sheetPanel.grabToImage(r => {
                        check(r.saveToFile(Quickshell.env("DELL_SHOT_DIR")+"/audit-panel-custom.png"), "save sheet 2");
                        console.info("AUDIT_CAPTURED: panel");
                        Theme.isLightMode = true;
                        root.sheet = 3;
                    }), "grab sheet 2");
                } else if (sheet === 3) {
                    check(sheetLight.grabToImage(r => {
                        check(r.saveToFile(Quickshell.env("DELL_SHOT_DIR")+"/audit-light-and-alerts.png"), "save sheet 3");
                        console.info("AUDIT_CAPTURED: light");
                        Theme.isLightMode = false;
                        console.info("DELL_SMOKE_PASS: visual audit matrix captured");
                        Qt.quit();
                    }), "grab sheet 3");
                    stop();
                }
            } catch (e) { console.error("DELL_SMOKE_FAIL: " + e.message); stop(); Qt.quit(); }
        }
    }
    Timer { interval: 18000; running: true; onTriggered: { console.error("DELL_SMOKE_FAIL: audit timeout"); Qt.quit(); } }
}
