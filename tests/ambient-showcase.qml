import QtQuick
import Quickshell
import qs.Common
import qs.DCommon.Common as DC
import qs.DCommon.Widgets
import "./Dell" as Dell
import "./Dell/ui" as UI

// Inert visual showcase of the upgraded lava/wind shader, desktop widgets and expressive deck.
ShellRoot {
    id: root
    property int step: 0
    function check(ok, message) { if (!ok) throw new Error(message); }

    QtObject {
        id: liveFixture
        property int telemetrySubscribers: 0
        property bool healthy: true
        property bool telemetryStale: false
        property bool stale: false
        property bool busy: false
        property bool pending: false
        property bool canAct: true
        property string error: ""
        property var identity: ({mode: "Performance", turbo: "efficient"})
        property var displayIdentity: ({mode: "Performance", turbo: "efficient"})
        property var snapshot: ({mode: "Performance", turbo_mode: "efficient", gpu_pstate: "P0", gpu_suspended: false,
            sampled_at_ms: Date.now(), mode_sampled_at_ms: Date.now(), tcc_target_c: 85,
            cpu_power_w: 58.4, power_limit_w: 65, gpu_power_w: 84.2, gpu_vram_used_mb: 3420, gpu_vram_total_mb: 6144,
            cpu_utilization_pct: 74, gpu_utilization_pct: 91})
        function sensorNumber(key) {
            var map = {cpu_rpm: 5200, cpu_temp: 83, gpu_rpm: 4600, gpu_temp: 77};
            return key in map ? map[key] : null;
        }
        function sensorValue(key, unit) { var v = sensorNumber(key); return v === null ? "Unavailable" : v + unit; }
        function metricNumber(key) { return key in snapshot ? snapshot[key] : null; }
        function metricValue(key, unit) { var v = metricNumber(key); return v === null ? "Unavailable" : v + unit; }
        function act(k, v) {}
        function refresh() {}
    }

    FloatingWindow {
        id: window
        visible: true
        implicitWidth: 780
        implicitHeight: 740
        color: Theme.surface

        Rectangle {
            id: canvas
            width: 760
            height: body.implicitHeight + 32
            color: Theme.surface

            Column {
                id: body
                x: 16; y: 16
                width: parent.width - 32
                spacing: 16

                // Row 1: Bar pills with rounded SDF ambient shader (Air, Lava + Air, Fire, Fire + Air)
                Row {
                    width: parent.width
                    spacing: 10
                    Repeater {
                        model: [
                            {wind: true, lava: false, fire: false, speed: 0.85, heat: 0, dir: 1, text: "AIR · 5200 RPM"},
                            {wind: true, lava: true, fire: false, speed: 0.85, heat: 0.90, dir: 1, text: "LAVA+AIR · 83°C"},
                            {wind: false, lava: false, fire: true, speed: 0, heat: 0.90, dir: 1, text: "FIRE · 83°C"},
                            {wind: true, lava: false, fire: true, speed: 0.92, heat: 0.90, dir: -1, text: "82°C · FIRE+AIR"}
                        ]
                        Rectangle {
                            required property var modelData
                            width: (body.width - 30) / 4
                            height: 36
                            radius: height / 2
                            color: Theme.surfaceContainerHigh
                            UI.PillAmbient {
                                anchors.fill: parent
                                radius: parent.radius
                                wind: modelData.wind
                                lava: modelData.lava
                                fire: modelData.fire
                                speed: modelData.speed
                                heat: modelData.heat
                                direction: modelData.dir
                                intensity: 1.0
                                running: true
                            }
                            StyledText {
                                anchors.centerIn: parent
                                text: modelData.text
                                font.pixelSize: Theme.fontSizeSmall
                                font.weight: Font.DemiBold
                                font.features: ({tnum: 1})
                                color: Theme.surfaceText
                            }
                        }
                    }
                }

                // Row 2: Single CPU (Fire + Air) & GPU (Lava + Air) desktop cards
                Row {
                    width: parent.width
                    spacing: 16
                    Dell.DesktopFan {
                        id: singleCpu
                        width: (body.width - 16) / 2
                        height: 148
                        widgetWidth: width
                        widgetHeight: height
                        controller: liveFixture
                        instanceId: "showcase-cpu"
                        instanceData: ({config: {sensor: "cpu", desktopAmbient: "fire_wind", desktopBackgroundOpacity: 85}})
                    }
                    Dell.DesktopFan {
                        id: singleGpu
                        width: (body.width - 16) / 2
                        height: 148
                        widgetWidth: width
                        widgetHeight: height
                        controller: liveFixture
                        instanceId: "showcase-gpu"
                        instanceData: ({config: {sensor: "gpu", desktopAmbient: "both", desktopBackgroundOpacity: 85}})
                    }
                }

                // Row 3: Combined CPU + GPU dual desktop card (Fire + Air)
                Dell.DesktopFan {
                    id: combinedCard
                    width: body.width
                    height: 156
                    widgetWidth: width
                    widgetHeight: height
                    controller: liveFixture
                    instanceId: "showcase-both"
                    instanceData: ({config: {sensor: "both", desktopAmbient: "fire_wind", desktopBackgroundOpacity: 88}})
                }

                // Row 4: Expressive Thermal Deck with subtle ambient + sparkline + semantic stat cards
                UI.DellThermalDeck {
                    id: showcaseDeck
                    width: body.width
                    service: liveFixture
                    settings: ({fanPillEffect: "both", panelAmbient: true})
                }
            }
        }
    }

    Component.onCompleted: {
        DC.Style.theme = Theme;
        DC.Style.settings = SettingsData;
        SettingsData.interfaceStyle = "expressive";
        Theme.isLightMode = false;
        // Seed realistic trend samples on the fixture widgets (explicit showcase fixture data).
        singleCpu.histories = {cpu: [2600, 3100, 3600, 4100, 4600, 4900, 5100, 5200], gpu: []};
        singleGpu.histories = {cpu: [], gpu: [2200, 2600, 3100, 3500, 3900, 4200, 4500, 4600]};
        combinedCard.histories = {cpu: [2600, 3100, 3600, 4100, 4600, 4900, 5100, 5200], gpu: [2200, 2600, 3100, 3500, 3900, 4200, 4500, 4600]};
        showcaseDeck.histories = {cpu: [64, 68, 72, 76, 79, 81, 82, 83], gpu: [56, 60, 65, 69, 73, 75, 76, 77]};
    }

    Timer {
        interval: 900
        repeat: true
        running: true
        onTriggered: {
            try {
                if (step === 0) {
                    check(canvas.grabToImage(result => {
                        check(result.saveToFile(Quickshell.env("DELL_SHOT_DIR")+"/dell-ambient-showcase-dark.png"), "dark showcase save");
                        console.info("DELL_SHOWCASE_CAPTURE: dark");
                        Theme.isLightMode = true;
                        showcaseDeck.selectedSensor = "gpu";
                    }), "dark showcase request");
                } else if (step === 1) {
                    check(canvas.grabToImage(result => {
                        check(result.saveToFile(Quickshell.env("DELL_SHOT_DIR")+"/dell-ambient-showcase-light.png"), "light showcase save");
                        console.info("DELL_SHOWCASE_CAPTURE: light");
                        console.info("DELL_SMOKE_PASS: ambient shader, desktop widgets and deck showcase captured");
                        Qt.quit();
                    }), "light showcase request");
                    stop();
                }
                step++;
            } catch (error) {
                console.error("DELL_SMOKE_FAIL: " + error.message);
                stop();
                Qt.quit();
            }
        }
    }
    Timer { interval: 15000; running: true; onTriggered: { console.error("DELL_SMOKE_FAIL: showcase timeout"); Qt.quit(); } }
}
