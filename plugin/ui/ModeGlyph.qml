import QtQuick
import QtQuick.Shapes
import QtQuick.Window
import qs.Common
import qs.DCommon.Common as DC
import qs.DCommon.Widgets

// Custom filled glyphs for the thermal modes, drawn on a 24-unit grid so they stay crisp at any size.
Item {
    id: root
    property string mode: ""
    property color color: Theme.primary
    property real size: Theme.iconSize
    property bool filled: false
    property string fallback: "mode_fan"
    // Unconfirmed modes are drawn quieter rather than presented as current.
    opacity: filled ? 1 : 0.6
    readonly property var paths: ({
        // Bold vertical battery silhouette with crisp top terminal and centered '+' saver cutout (OddEvenFill).
        "Battery Saver": [
            "M9.4 2.4H14.6A0.9 0.9 0 0 1 15.5 3.3V4.6H16.6A2.2 2.2 0 0 1 18.8 6.8V19.6A2.2 2.2 0 0 1 16.6 21.8H7.4A2.2 2.2 0 0 1 5.2 19.6V6.8A2.2 2.2 0 0 1 7.4 4.6H8.5V3.3A0.9 0.9 0 0 1 9.4 2.4Z",
            "M10.9 9.8H13.1V12.1H15.4V14.3H13.1V16.6H10.9V14.3H8.6V12.1H10.9Z"
        ],
        "Quiet": ["M20.4 14.6A8.8 8.8 0 0 1 9.4 3.6a8.8 8.8 0 1 0 11 11z"],
        "Balanced": ["M12 2.5a9.5 9.5 0 1 0 0 19 9.5 9.5 0 0 0 0-19zm0 2a7.5 7.5 0 1 1 0 15 7.5 7.5 0 0 1 0-15z", "M12 7.2a4.8 4.8 0 0 1 0 9.6z"],
        "Performance": ["M13.4 2.4 5.2 13.3h5.4l-1.1 8.3 9.3-12h-5.6z"],
        // A rotary tuning knob: solid dial, tilted pointer notch, arc of tick marks. Subpaths never overlap.
        "Custom": ["M6.2 12.6a5.8 5.8 0 1 0 11.6 0a5.8 5.8 0 1 0 -11.6 0Z M11.54 11.04L13.92 8.21A1.35 1.35 0 0 1 15.99 9.94L13.61 12.78A1.35 1.35 0 0 1 11.54 11.04Z", "M2.55 17.25a1.4 1.4 0 1 0 2.8 0a1.4 1.4 0 1 0 -2.8 0Z M1.69 10.99a1.15 1.15 0 1 0 2.3 0a1.15 1.15 0 1 0 -2.3 0Z M4.87 5.48a1.15 1.15 0 1 0 2.3 0a1.15 1.15 0 1 0 -2.3 0Z M10.85 3.3a1.15 1.15 0 1 0 2.3 0a1.15 1.15 0 1 0 -2.3 0Z M16.83 5.48a1.15 1.15 0 1 0 2.3 0a1.15 1.15 0 1 0 -2.3 0Z M20.01 10.99a1.15 1.15 0 1 0 2.3 0a1.15 1.15 0 1 0 -2.3 0Z M18.65 17.25a1.4 1.4 0 1 0 2.8 0a1.4 1.4 0 1 0 -2.8 0Z"],
        "G-Mode": ["M12 2c3.6 2.3 5.6 6.1 5.6 10.1 0 1.3-.2 2.4-.6 3.4l2.1 2.2v2.6l-3.2-1.3c-.8.4-1.8.6-2.7.6h-2.4c-.9 0-1.9-.2-2.7-.6L4.9 20.3v-2.6L7 15.5c-.4-1-.6-2.1-.6-3.4C6.4 8.1 8.4 4.3 12 2zm0 5.4a2.1 2.1 0 1 0 0 4.2 2.1 2.1 0 0 0 0-4.2z"]
    })
    // The drawn glyph trails `mode`: the old one tips away and shrinks, the new one springs in.
    property string shown: mode
    readonly property bool onScreen: root.Window?.window?.visible !== false
    readonly property bool animated: onScreen && !DC.Style.reduceMotion && DC.Style.currentAnimationSpeed !== DC.Style.AnimationSpeed.None
    readonly property var current: paths[shown] ?? null
    onModeChanged: {
        if (mode === shown) return;
        if (!animated || !visible) { shown = mode; return; }
        swap.restart();
    }
    SequentialAnimation {
        id: swap
        ParallelAnimation {
            NumberAnimation { target: glyph; property: "scale"; to: 0.15; duration: 110; easing.type: Easing.InCubic }
            NumberAnimation { target: glyph; property: "turn"; to: -70; duration: 110; easing.type: Easing.InCubic }
        }
        ScriptAction { script: { root.shown = root.mode; glyph.turn = 70; } }
        ParallelAnimation {
            NumberAnimation { target: glyph; property: "scale"; to: 1; duration: 360; easing.type: Easing.OutBack; easing.overshoot: 2.0 }
            NumberAnimation { target: glyph; property: "turn"; to: 0; duration: 360; easing.type: Easing.OutBack; easing.overshoot: 1.5 }
        }
    }
    implicitWidth: size
    implicitHeight: size
    width: size
    height: size
    Item {
        id: glyph
        property real turn: 0
        anchors.fill: parent
        transformOrigin: Item.Center
        rotation: glyph.turn || 0
        scale: 1
        Shape {
            visible: root.current !== null
            width: 24; height: 24
            transform: Scale { xScale: root.size / 24; yScale: root.size / 24 }
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: root.color
                Behavior on fillColor { enabled: root.animated; DC.DColorAnim {} }
                // A same-colour rounded outline softens every corner and thickens thin parts (M3 Expressive).
                strokeColor: root.color
                strokeWidth: 1.2
                joinStyle: ShapePath.RoundJoin
                capStyle: ShapePath.RoundCap
                fillRule: ShapePath.OddEvenFill
                PathSvg { path: (root.current ?? []).join(" ") }
            }
        }
    }
    DIcon {
        visible: root.current === null
        anchors.centerIn: parent
        name: root.fallback
        size: root.size
        color: root.color
        Behavior on color { enabled: root.animated; DC.DColorAnim {} }
    }
}
