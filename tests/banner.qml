import QtQuick
import Quickshell
import qs.Common
import qs.DCommon.Common as DC
import qs.DCommon.Widgets
import "./Dell/ui" as UI

// README banner layers (1280x640) and logo (512x512): the five modes on their own M3 shapes, growing with heat.
// Rendered from the plugin's real ShapeIcon so it matches the product. Screenshot only; no hardware.
ShellRoot {
    id: root
    // Fixed colours (dark M3 surface plus the mode colours of a typical theme), so the image is reproducible.
    readonly property color surface: "#141218"
    readonly property color text: "#e6e0e9"
    readonly property color muted: "#cac4d0"
    readonly property var modes: [
        {name: "Battery Saver", color: "#7ccf8a", size: 76, font: w300.name},
        {name: "Quiet", color: "#f9afe6", size: 96, font: w450.name},
        {name: "Balanced", color: "#97cbff", size: 120, font: w600.name},
        {name: "Performance", color: "#ffb259", size: 152, font: w800.name},
        {name: "G-Mode", color: "#fa746f", size: 204, font: w1000.name}
    ]
    // Rounded (ROND 100) cuts of Google Sans Flex made by tests/banner.sh; Qt here ignores variable axes.
    // Labels get heavier as the modes get hotter.
    readonly property string fonts: "file://" + Quickshell.env("DELL_SHOT_DIR") + "/flex-"
    FontLoader { id: heavy; source: root.fonts + "heavy.ttf" }
    FontLoader { id: light; source: root.fonts + "light.ttf" }
    FontLoader { id: w300; source: root.fonts + "300.ttf" }
    FontLoader { id: w450; source: root.fonts + "450.ttf" }
    FontLoader { id: w600; source: root.fonts + "600.ttf" }
    FontLoader { id: w800; source: root.fonts + "800.ttf" }
    FontLoader { id: w1000; source: root.fonts + "1000.ttf" }
    // Transparent layers; tests/banner.sh adds the glows and screenshots and writes the final images.
    component Title: Column {
        property real titleSize: 96
        spacing: 10
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: titleSize * 0.22
            UI.AlienwareLogo { size: titleSize * 0.78; color: root.text; anchors.verticalCenter: parent.verticalCenter }
            Row {
                spacing: titleSize * 0.2
                Text {
                    text: "AWCC"
                    font.family: heavy.name; font.pixelSize: titleSize
                    font.letterSpacing: -titleSize * 0.02
                    color: root.text
                }
                Text {
                    text: "Controls"
                    font.family: light.name; font.pixelSize: titleSize
                    font.letterSpacing: -titleSize * 0.02
                    color: root.text
                }
            }
        }
        Text {
            width: parent.width; horizontalAlignment: Text.AlignHCenter
            text: "Thermal modes and fan readings for Dell G-series and Alienware laptops"
            font.family: w300.name; font.pixelSize: 26
            color: root.muted
        }
    }
    // One window; each layer is grabbed on its own (grabToImage renders just that item).
    FloatingWindow {
        visible: true; implicitWidth: 1280; implicitHeight: 640; color: "transparent"
        // Background: the mode shapes again, huge, faint and cropped by the edges, cool on the left and hot on the right.
        Rectangle {
            id: backdrop
            width: 1280; height: 640; color: "#0e0c12"
            component Ghost: DMaterialShape { required property color tint; color: Qt.alpha(tint, 0.07) }
            Ghost { shape: "clover4"; tint: "#7ccf8a"; width: 460; height: 460; x: -170; y: 300; rotation: 18 }
            Ghost { shape: "puffy"; tint: "#f9afe6"; width: 340; height: 340; x: -90; y: -150; rotation: -10 }
            Ghost { shape: "cookie6"; tint: "#97cbff"; width: 300; height: 300; x: 470; y: -190; rotation: 8 }
            Ghost { shape: "softBurst"; tint: "#ffb259"; width: 420; height: 420; x: 1010; y: -170; rotation: 14 }
            Ghost { shape: "burst"; tint: "#fa746f"; width: 820; height: 820; x: 690; y: 120; rotation: 9 }
        }
        Item {
            id: centred
            width: 1280; height: 640
            Title { x: 0; y: 52; width: 1280 }
        }
        Item {
            id: icons
            width: 1280; height: 640
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 600 - height
                spacing: 56
                Repeater {
                    model: root.modes
                    Column {
                        required property var modelData
                        anchors.bottom: parent.bottom
                        spacing: 14
                        UI.ShapeIcon {
                            anchors.horizontalCenter: parent.horizontalCenter
                            mode: modelData.name; size: modelData.size; glyphScale: 0.5
                            color: root.surface; container: modelData.color
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: modelData.name
                            font.family: modelData.font; font.pixelSize: 21
                            color: root.text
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
        readonly property var layers: [[centred, "layer-title-centre"], [icons, "layer-icons"], [logo, "logo"], [backdrop, "layer-bg"]]
        property int next: 0
        onTriggered: grab()
        function grab() {
            if (next === layers.length) { console.info("DELL_SMOKE_PASS: banner layers and logo"); Qt.quit(); return; }
            var layer = layers[next++];
            layer[0].grabToImage(r => { r.saveToFile(Quickshell.env("DELL_SHOT_DIR") + "/" + layer[1] + ".png"); grab(); });
        }
    }
    Timer { interval: 15000; running: true; onTriggered: { console.error("DELL_SMOKE_FAIL: banner timeout"); Qt.quit(); } }
}
