import QtQuick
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
    Canvas {
        id: plot
        objectName: "historyPlot"
        x: root.pad; y: legend.y + legend.height + Theme.spacingM
        width: root.width - root.pad * 2
        height: Math.max(0, caption.y - y - Theme.spacingS)
        property var data: [root.cpu, root.gpu, root.both]
        onDataChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            var ctx = getContext("2d");
            ctx.reset();
            var range = root.both;
            if (!range) return;
            var span = Math.max(range.max - range.min, root.metric === "rpm" ? 400 : 6);
            var lo = range.min - span * 0.1, hi = range.min + span * 1.1;
            var t0 = range.times[0], t1 = Math.max(t0 + 1, range.times[range.times.length - 1]);
            function line(series, alpha) {
                if (!series) return;
                ctx.beginPath();
                var open = false;
                for (var i = 0; i < series.values.length; i++) {
                    var v = series.values[i];
                    if (v === null) { open = false; continue; }
                    var x = (series.times[i] - t0) / (t1 - t0) * width, y = height - (v - lo) / (hi - lo) * height;
                    if (open) ctx.lineTo(x, y); else { ctx.moveTo(x, y); open = true; }
                }
                ctx.strokeStyle = Theme.withAlpha(root.contentColor, alpha);
                ctx.lineWidth = 2.5;
                ctx.lineJoin = "round"; ctx.lineCap = "round";
                ctx.stroke();
            }
            line(root.gpu, 0.5);
            line(root.cpu, 1);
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
