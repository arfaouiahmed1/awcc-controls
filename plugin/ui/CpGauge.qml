import QtQuick
import QtQuick.Shapes
import qs.Common
import qs.DCommon.Widgets
import qs.DCommon.Common as DC

// A 270° arc gauge with the number in its middle. Unknown values leave the arc empty and show a dash.
Item {
    id: root
    property var value: null
    property real minimum: 0
    property real maximum: 100
    readonly property bool known: value !== null && value !== undefined && !isNaN(value)
    property string text: !known ? "–" : String(Math.round(value))
    property string unit: ""
    property string label: ""
    property color color: Theme.primary
    property color textColor: Theme.surfaceText
    property color labelColor: Theme.surfaceVariantText
    property color track: Theme.withAlpha(color, 0.16)
    property bool motionEnabled: true
    readonly property real fraction: !known ? 0 : Math.max(0, Math.min(1, (value - minimum) / Math.max(1e-6, maximum - minimum)))
    property real shown: fraction
    Behavior on shown { enabled: root.motionEnabled && !DC.Style.reduceMotion && DC.Style.currentAnimationSpeed !== DC.Style.AnimationSpeed.None; NumberAnimation { duration: 600; easing.type: Easing.OutCubic } }
    implicitWidth: 120
    implicitHeight: 120
    readonly property real thickness: Math.max(8, width * 0.09)

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: "transparent"
            strokeColor: root.track
            strokeWidth: root.thickness
            capStyle: ShapePath.RoundCap
            PathAngleArc { centerX: root.width / 2; centerY: root.height / 2; radiusX: root.width / 2 - root.thickness; radiusY: radiusX; startAngle: 135; sweepAngle: 270 }
        }
        ShapePath {
            fillColor: "transparent"
            strokeColor: root.color
            strokeWidth: root.thickness
            capStyle: ShapePath.RoundCap
            PathAngleArc { centerX: root.width / 2; centerY: root.height / 2; radiusX: root.width / 2 - root.thickness; radiusY: radiusX; startAngle: 135; sweepAngle: Math.max(0.01, 270 * root.shown) }
        }
    }
    Column {
        anchors.centerIn: parent
        anchors.verticalCenterOffset: root.height * 0.04
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            StyledText {
                objectName: "gaugeValue"
                text: root.text
                color: root.textColor
                font.pixelSize: root.width * 0.27
                font.weight: Font.Black
                font.variableAxes: ({wght: 800, wdth: 85})
                font.features: ({tnum: 1})
            }
            StyledText {
                text: !root.known ? "" : root.unit
                font.pixelSize: root.width * 0.12
                font.weight: Font.Bold
                color: root.labelColor
                anchors.baseline: parent.children[0].baseline
            }
        }
        StyledText {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.label
            font.pixelSize: Math.max(Theme.fontSizeXSmall, root.width * 0.1)
            font.weight: Font.Medium
            color: root.labelColor
        }
    }
}
