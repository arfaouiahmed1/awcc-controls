import QtQuick
import Quickshell
import qs.Common
import qs.DCommon.Common as DC
import "./Dell/ui" as UI

// README banner (1280x640) and logo (512x512): the five modes on their own M3 shapes, growing with heat.
// Rendered from the plugin's real ShapeIcon so it matches the product. Screenshot only; no hardware.
ShellRoot {
    id: root
    // Fixed colours (dark M3 surface plus the mode colours of a typical theme), so the image is reproducible.
    readonly property color surface: "#141218"
    readonly property color text: "#e6e0e9"
    readonly property color muted: "#cac4d0"
    readonly property var modes: [
        {name: "Battery Saver", color: "#7ccf8a", size: 84},
        {name: "Quiet", color: "#f9afe6", size: 108},
        {name: "Balanced", color: "#97cbff", size: 138},
        {name: "Performance", color: "#ffb259", size: 180},
        {name: "G-Mode", color: "#fa746f", size: 268}
    ]
    FloatingWindow {
        visible: true; implicitWidth: 1280; implicitHeight: 640; color: root.surface
        Rectangle {
            id: canvas
            width: 1280; height: 640; color: root.surface
            Text {
                id: title
                x: 80; y: 64
                text: "AWCC Controls"
                font.family: "Google Sans Flex"; font.pixelSize: 108; font.weight: Font.Black
                font.letterSpacing: -3
                color: root.text
            }
            Text {
                x: 84; y: title.y + title.height + 4; width: 820
                text: "Thermal modes and fan readings for Dell G-series and Alienware laptops, in your DankMaterialShell bar."
                wrapMode: Text.WordWrap; lineHeight: 1.15
                font.family: "Google Sans Flex"; font.pixelSize: 28; font.weight: Font.Normal
                color: root.muted
            }
            Row {
                x: 80; y: 600 - height
                spacing: 44
                Repeater {
                    model: root.modes
                    Column {
                        required property var modelData
                        anchors.bottom: parent.bottom
                        spacing: 14
                        UI.ShapeIcon {
                            mode: modelData.name; size: modelData.size; glyphScale: 0.5
                            color: root.surface; container: modelData.color
                        }
                        Text {
                            text: modelData.name
                            font.family: "Google Sans Flex"; font.pixelSize: 20; font.weight: Font.Medium
                            color: root.muted
                        }
                    }
                }
            }
        }
    }
    // The logo: the plugin's fan on its own cookie shape, on a transparent background.
    FloatingWindow {
        visible: true; implicitWidth: 512; implicitHeight: 512; color: "transparent"
        Item {
            id: logo
            width: 512; height: 512
            UI.ShapeIcon { anchors.centerIn: parent; glyph: "fan"; size: 496; glyphScale: 0.56; color: root.surface; container: "#97cbff" }
        }
    }
    Component.onCompleted: { DC.Style.theme = Theme; DC.Style.settings = SettingsData; shot.start(); }
    Timer {
        id: shot; interval: 1200
        onTriggered: canvas.grabToImage(r => {
            r.saveToFile(Quickshell.env("DELL_SHOT_DIR") + "/banner.png");
            logo.grabToImage(l => {
                l.saveToFile(Quickshell.env("DELL_SHOT_DIR") + "/logo.png");
                console.info("DELL_SMOKE_PASS: banner and logo");
                Qt.quit();
            });
        })
    }
    Timer { interval: 10000; running: true; onTriggered: { console.error("DELL_SMOKE_FAIL: banner timeout"); Qt.quit(); } }
}
