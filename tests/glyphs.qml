import QtQuick
import Quickshell
import qs.Common
import qs.DCommon.Common as DC
import "./Dell/ui" as UI

// Review sheet: every icon on its M3 shape, in dark and light. Screenshot only; no hardware.
ShellRoot {
    id: root
    readonly property var modes: ["Battery Saver", "Quiet", "Balanced", "Performance", "Custom", "G-Mode"]
    readonly property var glyphs: ["fan", "chip", "card", "thermo", "bolt", "vram", "gauge"]
    property int pass: 0
    FloatingWindow {
        id: window
        visible: true; implicitWidth: 760; implicitHeight: 300; color: Theme.surface
        Rectangle {
            id: canvas
            width: 760; height: 300; color: Theme.surface
        Column {
            id: sheet
            x: 20; y: 20; spacing: 22
            Row { spacing: 26; Repeater { model: root.modes; UI.ShapeIcon { required property string modelData; mode: modelData; size: 64; color: Theme.primary } } }
            Row { spacing: 26; Repeater { model: root.glyphs; UI.ShapeIcon { required property string modelData; glyph: modelData; size: 64; color: Theme.primary } }
                  UI.ShapeIcon { icon: "bedtime"; size: 64; color: Theme.primary } }
            Row { spacing: 30; Repeater { model: root.modes; UI.ModeGlyph { required property string modelData; mode: modelData; filled: true; size: 40; color: Theme.surfaceText } }
                  Repeater { model: root.glyphs; UI.BarGlyph { required property string modelData; name: modelData; size: 40; color: Theme.surfaceText } } }
        }
        }
    }
    Component.onCompleted: { DC.Style.theme = Theme; DC.Style.settings = SettingsData; shot.start(); }
    Timer {
        id: shot; interval: 900
        onTriggered: canvas.grabToImage(r => {
            r.saveToFile(Quickshell.env("DELL_SHOT_DIR") + "/glyphs-" + (root.pass === 0 ? "dark" : "light") + ".png");
            if (root.pass++ === 0) { Theme.isLightMode = true; canvas.color = Theme.surface; shot.start(); }
            else { console.info("DELL_SMOKE_PASS: glyph sheet"); Qt.quit(); }
        })
    }
    Timer { interval: 10000; running: true; onTriggered: { console.error("DELL_SMOKE_FAIL: glyph sheet timeout"); Qt.quit(); } }
}
