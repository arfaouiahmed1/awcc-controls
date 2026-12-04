import QtQuick
import QtQuick.Shapes
import qs.Common
import qs.DCommon.Widgets
import "../Model.js" as Model
import "../Presentation.js" as Presentation

// Desktop card: CPU and GPU over the runtime's last 30 minutes, temperature or fan speed.
Item {
    id: root
    property var history: []
    property string metric: "temperature"   // temperature | rpm
    property var settings: ({})
    property color contentColor: Theme.surfaceText
    property double now: Date.now()
    readonly property string suffix: metric === "rpm" ? "_rpm" : "_temp"
    readonly property var cpu: Model.series(history, "cpu" + suffix)
    readonly property var gpu: Model.series(history, "gpu" + suffix)
    readonly property var both: cpu && gpu ? {times: cpu.times, min: Math.min(cpu.min, gpu.min), max: Math.max(cpu.max, gpu.max)} : (cpu || gpu)
    function valueText(series) {
        if (!series) return "–";
        var real = series.values.filter(v => v !== null);
        var last = real[real.length - 1];
        return metric === "rpm" ? Math.round(last) + " rpm" : Presentation.tempText(last, settings, false);
    }
    readonly property real pad: Theme.spacingL

    Row {
        id: legend
        x: root.pad; y: root.pad
        spacing: Theme.spacingL
        Repeater {
            model: [{name: "CPU", series: root.cpu, alpha: 1}, {name: "GPU", series: root.gpu, alpha: 0.5}]
            Row {
                required property var modelData
                spacing: Theme.spacingXS
                Rectangle { width: 10; height: 4; radius: 2; color: Theme.withAlpha(root.contentColor, parent.modelData.alpha); anchors.verticalCenter: parent.verticalCenter }
                StyledText { text: parent.modelData.name; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.Bold; color: root.contentColor }
                StyledText { text: root.valueText(parent.modelData.series); font.pixelSize: Theme.fontSizeSmall; font.features: ({tnum: 1}); color: Theme.withAlpha(root.contentColor, 0.78) }
            }
        }
    }
    Item {
        id: plot
        objectName: "historyPlot"
        x: root.pad; y: legend.y + legend.height + Theme.spacingM
        width: root.width - root.pad * 2
        height: Math.max(0, caption.y - y - Theme.spacingS)
        // Shared scale with a little headroom, so both lines sit inside the card and a flat stretch isn't magnified.
        readonly property var range: root.both
        readonly property real span: range ? Math.max(range.max - range.min, root.metric === "rpm" ? 600 : 10) : 1
        readonly property real lo: range ? (range.max + range.min) / 2 - span * 0.6 : 0
        readonly property real hi: range ? (range.max + range.min) / 2 + span * 0.6 : 1
        readonly property real t0: range ? range.times[0] : 0
        readonly property real t1: range ? range.times[range.times.length - 1] : 1
        readonly property string cpuPath: Presentation.sparkPath(Presentation.historyPoints(root.cpu, width, height, lo, hi, t0, t1))
        readonly property string gpuPath: Presentation.sparkPath(Presentation.historyPoints(root.gpu, width, height, lo, hi, t0, t1))
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: "transparent"
                fillGradient: LinearGradient {
                    x1: 0; y1: 0; x2: 0; y2: plot.height
                    GradientStop { position: 0; color: Theme.withAlpha(root.contentColor, 0.26) }
                    GradientStop { position: 1; color: Theme.withAlpha(root.contentColor, 0.0) }
                }
                PathSvg { path: plot.cpuPath === "" ? "" : plot.cpuPath + " L" + plot.width.toFixed(1) + " " + plot.height.toFixed(1) + " L0 " + plot.height.toFixed(1) + " Z" }
            }
            ShapePath {
                fillColor: "transparent"
                strokeColor: Theme.withAlpha(root.contentColor, 0.5)
                strokeWidth: 2
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                PathSvg { path: plot.gpuPath }
            }
            ShapePath {
                fillColor: "transparent"
                strokeColor: root.contentColor
                strokeWidth: 3
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                PathSvg { path: plot.cpuPath }
            }
        }
    }
    StyledText {
        objectName: "historyEmpty"
        visible: !root.both
        anchors.centerIn: plot
        text: "Collecting readings"
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.withAlpha(root.contentColor, 0.7)
    }
    StyledText {
        id: caption
        objectName: "historyCaption"
        anchors.right: parent.right; anchors.rightMargin: root.pad
        y: root.height - root.pad - height
        text: Presentation.historyCaption(root.both, root.metric, root.now, root.settings)
        font.pixelSize: Theme.fontSizeXSmall
        font.features: ({tnum: 1})
        color: Theme.withAlpha(root.contentColor, 0.72)
    }
}
