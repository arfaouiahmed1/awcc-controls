import QtQuick
import qs.Common
import qs.DCommon.Common as DC
import qs.DCommon.Widgets
import "../Presentation.js" as Presentation
import "." as Local

// An icon on its own M3 Expressive shape. Set `mode` for a thermal-mode glyph, `glyph` for a device
// glyph (fan, chip, card…), or `icon` for a Material Symbol. The shape can spin (fans) and pops once
// when the icon changes.
Item {
    id: root
    property string mode: ""
    property string glyph: ""
    property string icon: ""
    property string shape: Presentation.shapeFor(mode || glyph || (icon === "bedtime" ? "asleep" : icon))
    property color color: Theme.primary
    property color container: Theme.withAlpha(color, Theme.isLightMode ? 0.16 : 0.24)
    property real size: 28
    property real glyphScale: 0.58
    // Material names used across the plugin mapped to our own drawn glyphs (BarGlyph); anything not listed falls back to the font.
    readonly property var own: ({thermostat: "thermo", bolt: "bolt", mode_fan: "fan", memory: "chip", chip: "chip", developer_board: "chip", gpu: "card", speed: "gauge",
        monitoring: "pulse", battery_full: "battery", memory_alt: "vram", tune: "sliders", extension: "puzzle", error: "alert", autorenew: "swap", air: "sun",
        verified: "check", terminal: "terminal", storage: "disk", shield: "shield", schedule: "clock", power_off: "plug", power: "plug", info: "info",
        health_and_safety: "shieldplus", favorite: "heart", edit: "pencil", deployed_code: "cube", dashboard: "dashboard", bedtime: "moon"})
    readonly property string ownName: own[icon] ?? ""
    property bool filled: true
    // Spin the shape (and a fan glyph) while true; `period` is one turn in ms.
    property bool spinning: false
    property real period: 3000
    readonly property bool animated: visible && !DC.Style.reduceMotion && DC.Style.currentAnimationSpeed !== DC.Style.AnimationSpeed.None
    width: size
    height: size
    implicitWidth: size
    implicitHeight: size

    // Only a change after creation pops; a freshly created icon starts at rest.
    property bool ready: false
    Component.onCompleted: ready = true
    function pop() { if (ready && animated) popAnim.restart(); }
    onModeChanged: pop()
    onGlyphChanged: pop()
    onIconChanged: pop()

    DMaterialShape {
        id: backing
        objectName: "iconShape"
        anchors.fill: parent
        shape: root.shape
        color: root.container
        Behavior on color { enabled: root.animated; DC.DColorAnim {} }
    }
    Item {
        id: face
        anchors.fill: parent
        Local.ModeGlyph {
            visible: root.mode !== ""
            anchors.centerIn: parent
            mode: root.mode
            filled: root.filled
            size: root.size * root.glyphScale
            color: root.color
        }
        Local.BarGlyph {
            visible: root.mode === "" && (root.glyph !== "" || root.ownName !== "")
            anchors.centerIn: parent
            name: root.glyph || root.ownName
            size: root.size * root.glyphScale
            color: root.color
        }
        DIcon {
            visible: root.mode === "" && root.glyph === "" && root.ownName === "" && root.icon !== ""
            anchors.centerIn: parent
            name: root.icon
            size: root.size * root.glyphScale
            color: root.color
            filled: true
        }
    }
    // Fans: the shape and the rotor turn together; other icons only turn their shape.
    RotationAnimator {
        target: backing; from: 0; to: 360; duration: root.period * 1.6
        loops: Animation.Infinite; running: root.spinning && root.animated
    }
    RotationAnimator {
        target: face; from: 0; to: 360; duration: root.period
        loops: Animation.Infinite; running: root.spinning && root.animated && root.glyph === "fan"
    }
    SequentialAnimation {
        id: popAnim
        ParallelAnimation {
            NumberAnimation { target: root; property: "scale"; to: 1.16; duration: 130; easing.type: Easing.OutQuad }
            RotationAnimation { target: backing; to: backing.rotation + 30; duration: 380; easing.type: Easing.OutBack; easing.overshoot: 1.6 }
        }
        NumberAnimation { target: root; property: "scale"; to: 1; duration: 300; easing.type: Easing.OutBack; easing.overshoot: 2 }
    }
}
