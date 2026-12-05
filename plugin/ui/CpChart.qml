import QtQuick
import qs.Common
import qs.DCommon.Widgets
import qs.DCommon.Common as DC
import "." as Local

// One card with a multi-line graph over the last few minutes: title, live values as a legend, scale on the left.
Rectangle {
    id: root
    property string title: ""
    property string icon: ""
    property string shape: "cookie6"
    // [{name, color, values: [number|null], unit}] with times[] shared by every series.
    property var series: []
    property var times: []
    property real rangeMs: 5 * 60 * 1000
    property real now: Date.now()
    // lo and hi are hard limits (a percentage never leaves 0–100). With autoScale the graph fits both axes to what it holds:
    // it starts at the first reading and ends at the last, and the vertical range hugs the visible values.
    property real lo: 0
    property real hi: 100
    property bool autoScale: true
    property real minSpan: 10
    property string loLabel: ""
    property string hiLabel: ""
    readonly property string unit: series.length ? (series[0].unit ?? "") : ""
    readonly property var view: {
        var first = Infinity, end = -Infinity, mn = Infinity, mx = -Infinity, floorT = now - rangeMs;
        for (var si = 0; si < series.length; si++) {
            var vals = series[si].values;
            for (var i = 0; i < vals.length; i++) {
                var v = vals[i], t = times[i];
                if (v === null || v === undefined || t < floorT) continue;
                first = Math.min(first, t); end = Math.max(end, t); mn = Math.min(mn, v); mx = Math.max(mx, v);
            }
        }
        if (!isFinite(end)) return {start: now - rangeMs, end: now, lo: lo, hi: hi};
        var start = Math.max(first, end - rangeMs);
        if (end - start < 30000) start = end - 30000;
        if (!autoScale) return {start: now - rangeMs, end: now, lo: lo, hi: hi};
        var span = Math.max(minSpan, mx - mn), pad = span * 0.15;
        var step = span <= 20 ? 5 : span <= 60 ? 10 : 20;
        var vlo = Math.max(lo, Math.floor((mn - pad) / step) * step), vhi = Math.min(hi, Math.ceil((mx + pad) / step) * step);
        if (vhi - vlo < minSpan) { vhi = Math.min(hi, vlo + minSpan); vlo = Math.max(lo, vhi - minSpan); }
        return {start: start, end: end, lo: vlo, hi: vhi};
    }
    function fmt(v) { return (Math.abs(v) >= 100 || v % 1 === 0 ? Math.round(v) : v.toFixed(1)) + unit; }
    property bool motionEnabled: true
    readonly property bool hasData: series.some(s => s.values.filter((v, i) => v !== null && root.now - root.times[i] <= root.rangeMs).length >= 2)

    radius: 28
    color: Theme.surfaceContainerHigh
    implicitHeight: 220

    Row {
        id: head
        x: 18; y: 16
        width: parent.width - 36
        spacing: Theme.spacingS
        Local.ShapeIcon { anchors.verticalCenter: parent.verticalCenter; icon: root.icon; shape: root.shape; size: 28; color: Theme.primary }
        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            text: root.title
            font.pixelSize: Theme.fontSizeMedium
            font.weight: Font.Bold
        }
    }
    Flow {
        id: legend
        anchors.right: parent.right; anchors.rightMargin: 18
        y: 18
        // Beside the title; a fixed width so the entries sit in a row and only wrap when they run out of room.
        width: parent.width - 36 - head.implicitWidth - Theme.spacingL
        spacing: Theme.spacingM
        layoutDirection: Qt.RightToLeft
        Repeater {
            // Reversed, because the row fills from the right: it still reads CPU, GPU, iGPU.
            // A count, not the series array: the array is new every poll and would rebuild the legend each time.
            model: root.series.length
            Row {
                required property int index
                readonly property var modelData: root.series[root.series.length - 1 - index] ?? ({name: "", color: "transparent", values: []})
                spacing: Theme.spacingXS
                Rectangle { width: 10; height: 10; radius: 5; color: modelData.color; anchors.verticalCenter: parent.verticalCenter }
                StyledText {
                    readonly property var last: [...modelData.values].reverse().find(v => v !== null)
                    text: modelData.name + " " + (last === undefined ? "–" : Math.round(last) + (modelData.unit ?? ""))
                    font.pixelSize: Theme.fontSizeSmall
                    font.features: ({tnum: 1})
                    color: Theme.surfaceVariantText
                }
            }
        }
    }
    Item {
        id: plot
        x: 18; y: Math.max(head.y + head.height, legend.y + legend.height) + Theme.spacingM
        width: parent.width - 36
        height: parent.height - y - 18
        StyledText { objectName: "chartHi"; text: root.hiLabel && !root.autoScale ? root.hiLabel : root.fmt(root.view.hi); font.pixelSize: Theme.fontSizeXSmall; color: Theme.surfaceVariantText; y: -height / 2 }
        StyledText { objectName: "chartLo"; text: root.loLabel && !root.autoScale ? root.loLabel : root.fmt(root.view.lo); font.pixelSize: Theme.fontSizeXSmall; color: Theme.surfaceVariantText; y: plot.height - 18 - height / 2 }
        Canvas {
            id: canvas
            x: 40; width: parent.width - 40; height: parent.height - 18
            property var data: [root.series, root.times, root.view]
            onDataChanged: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onPaint: {
                var ctx = getContext("2d"), w = width, h = height;
                ctx.reset();
                ctx.strokeStyle = Theme.withAlpha(Theme.outline, 0.25);
                ctx.lineWidth = 1;
                for (var g = 0; g <= 2; g++) { var gy = Math.round(g * (h - 1) / 2) + 0.5; ctx.beginPath(); ctx.moveTo(0, gy); ctx.lineTo(w, gy); ctx.stroke(); }
                var view = root.view, lo = view.lo, hi = view.hi, domain = Math.max(1, view.end - view.start);
                var span = Math.max(1e-6, hi - lo), start = view.start;
                root.series.forEach(function(s, index) {
                    var pts = [];
                    for (var i = 0; i < s.values.length; i++) {
                        var v = s.values[i], t = root.times[i];
                        if (v === null || v === undefined || isNaN(v) || t < start) { if (pts.length) pts.push(null); continue; }
                        pts.push([Math.min(w, (t - start) / domain * w), h - Math.max(0, Math.min(1, (v - lo) / span)) * h]);
                    }
                    var runs = [], run = [];
                    pts.forEach(function(p) { if (p) run.push(p); else if (run.length) { runs.push(run); run = []; } });
                    if (run.length) runs.push(run);
                    runs.forEach(function(r) {
                        if (r.length < 2) return;
                        ctx.beginPath();
                        ctx.moveTo(r[0][0], r[0][1]);
                        for (var k = 1; k < r.length; k++) {
                            var mx = (r[k - 1][0] + r[k][0]) / 2;
                            ctx.bezierCurveTo(mx, r[k - 1][1], mx, r[k][1], r[k][0], r[k][1]);
                        }
                        ctx.strokeStyle = s.color; ctx.lineWidth = index === 0 ? 3 : 2.2; ctx.lineCap = "round"; ctx.lineJoin = "round";
                        ctx.stroke();
                        if (index === 0) {
                            ctx.lineTo(r[r.length - 1][0], h); ctx.lineTo(r[0][0], h); ctx.closePath();
                            var grad = ctx.createLinearGradient(0, 0, 0, h);
                            grad.addColorStop(0, Theme.withAlpha(s.color, 0.28)); grad.addColorStop(1, Theme.withAlpha(s.color, 0));
                            ctx.fillStyle = grad; ctx.fill();
                        }
                        var end = r[r.length - 1];
                        ctx.beginPath(); ctx.arc(end[0], end[1], index === 0 ? 5 : 4, 0, Math.PI * 2); ctx.fillStyle = s.color; ctx.fill();
                    });
                });
            }
        }
        // The horizontal scale, in words: how far back the first point is.
        StyledText {
            anchors.centerIn: canvas
            visible: !root.hasData
            text: "Collecting readings…"
            color: Theme.surfaceVariantText
            font.pixelSize: Theme.fontSizeSmall
        }
    }
}
