import QtQuick
import QtQuick.Shapes
import QtQuick.Window
import qs.Common
import qs.DCommon.Common as DC
import qs.DCommon.Widgets
import "." as Local

Item {
    id: root
    property var rpm: null
    property bool reverse: false
    property bool motionEnabled: true
    property color accent: Theme.primary
    property color arcColor: accent
    property color trackColor: Theme.withAlpha(accent, 0.16)
    property color backingColor: "transparent"
    property real backingOpacity: 0
    property bool showArc: false
    property real progress: 0
    property real phase: 0
    property real shapeAngle: 0
    property real shownProgress: Math.max(0, Math.min(1, progress))
    Behavior on shownProgress {
        enabled: root.motionEnabled && root.onScreen && !DC.Style.reduceMotion && DC.Style.currentAnimationSpeed !== DC.Style.AnimationSpeed.None
        NumberAnimation { duration: 550; easing.type: Easing.OutCubic }
    }
    readonly property bool valid: typeof rpm === "number" && isFinite(rpm) && rpm >= 0
    // Smoothly damped rotor RPM gives realistic physical inertia when fan speed steps up or down.
    property real shownRpm: valid ? rpm : 0
    Behavior on shownRpm {
        enabled: root.animating
        NumberAnimation { duration: 650; easing.type: Easing.OutCubic }
    }
    // A popout keeps its content alive after closing, so the rotor stops with the window.
    readonly property bool onScreen: root.Window.window?.visible ?? true
    readonly property bool colorAnimOk: visible && onScreen && motionEnabled && !DC.Style.reduceMotion
        && DC.Style.currentAnimationSpeed !== DC.Style.AnimationSpeed.None
    readonly property bool animating: colorAnimOk && valid && rpm > 0
    readonly property real innerSide: root.showArc ? Math.max(0, Math.min(width, height) * 0.70) : Math.min(width, height)
    readonly property real arcStroke: Math.max(2.5, Math.min(4.5, Math.min(width, height) * 0.062))
    Accessible.ignored: true

    // Vsync-locked 60+ FPS rotor & counter-drifting shape integration; both wrap cleanly at 360°.
    Timer {
        id: dialTimer
        property double lastTickMs: 0
        interval: 50
        repeat: true
        running: root.animating && !Theme.wallpaperTransitionActive
        onRunningChanged: lastTickMs = Date.now()
        onTriggered: {
            var now = Date.now();
            var dt = Math.min(0.1, Math.max(0.008, (now - lastTickMs) / 1000));
            lastTickMs = now;
            var effRpm = root.shownRpm > 0 ? root.shownRpm : root.rpm;
            var dir = root.reverse ? -1 : 1;
            root.phase = ((root.phase + dir * effRpm * 3 / 250 * dt) % 36 + 36) % 36;
            if (root.showArc)
                root.shapeAngle = ((root.shapeAngle - dir * effRpm * 0.015 * dt) % 360 + 360) % 360;
        }
    }

    // Circular medallion backing at low card opacity so dial + tachometer stay readable over bright wallpapers.
    Rectangle {
        objectName: "dialBacking"
        anchors.centerIn: parent
        width: Math.min(root.width, root.height) + 4
        height: width
        radius: width / 2
        color: root.backingColor
        Behavior on color { enabled: root.colorAnimOk; DC.DColorAnim {} }
        opacity: root.backingOpacity
        visible: root.backingOpacity > 0.001 && width > 12
    }

    // 270-degree open-bottom tachometer arc framing the spinning rotor on desktop widgets.
    Shape {
        id: tachometer
        objectName: "dialTachometer"
        anchors.fill: parent
        visible: root.showArc && width > 12 && height > 12
        preferredRendererType: Shape.CurveRenderer
        readonly property real radius: Math.max(1, (Math.min(width, height) - root.arcStroke) / 2)
        ShapePath {
            fillColor: "transparent"
            strokeColor: root.trackColor
            Behavior on strokeColor { enabled: root.colorAnimOk; DC.DColorAnim {} }
            strokeWidth: root.arcStroke
            capStyle: ShapePath.RoundCap
            PathAngleArc {
                centerX: tachometer.width / 2
                centerY: tachometer.height / 2
                radiusX: tachometer.radius
                radiusY: tachometer.radius
                startAngle: 135
                sweepAngle: 270
            }
        }
        ShapePath {
            fillColor: "transparent"
            strokeColor: root.shownProgress > 0.005 ? root.arcColor : "transparent"
            Behavior on strokeColor { enabled: root.colorAnimOk; DC.DColorAnim {} }
            strokeWidth: root.arcStroke
            capStyle: ShapePath.RoundCap
            PathAngleArc {
                centerX: tachometer.width / 2
                centerY: tachometer.height / 2
                radiusX: tachometer.radius
                radiusY: tachometer.radius
                startAngle: 135
                sweepAngle: 270 * root.shownProgress
            }
        }
    }

    DMaterialShape {
        anchors.centerIn: parent
        width: root.innerSide
        height: root.innerSide
        shape: "cookie4"
        color: Theme.withAlpha(root.accent, 0.12)
        Behavior on color { enabled: root.colorAnimOk; DC.DColorAnim {} }
        rotation: root.showArc ? root.shapeAngle : 0
    }
    Local.BarGlyph {
        objectName: "rotorValue"
        anchors.centerIn: parent
        name: "fan"
        size: root.innerSide * 0.78
        rotation: root.phase * 10
        color: root.accent
        Behavior on color { enabled: root.colorAnimOk; DC.DColorAnim {} }
    }
}
