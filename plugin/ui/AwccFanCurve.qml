import QtQuick
import qs.Common
import qs.DCommon.Common as DC
import qs.DCommon.Widgets
import "../FanCurve.js" as Curve

// Custom mode's fans: per fan, Auto (Dell's curve), a fixed Offset, or a Curve you drag. Every change saves
// on its own (on release for drags); boost always adds to Dell's own curve.
Column {
    id: root
    required property var service
    // The panel lowers this (down to 90) when the screen is short, so Custom fits without scrolling.
    property real graphHeight: 130
    property var fanCurve: null
    property string fan: "cpu"
    // The CPU's temperature wall: the CPU never gets hotter, so curve points past it never apply.
    property var wall: null
    readonly property var shownWall: fan === "cpu" && typeof wall === "number" && wall > 30 && wall < 100 ? wall : null
    readonly property var saved: fanCurve?.curve ?? null
    // The settings being changed, kept until the saved ones catch up so nothing jumps back while saving.
    property var draft: null
    readonly property var shown: draft ?? saved
    readonly property var points: shown?.[fan] ?? []
    readonly property string fanMode: shown?.modes?.[fan] ?? "auto"
    readonly property int offset: shown?.offsets?.[fan] ?? 0
    readonly property bool pending: service?.pending ?? false
    readonly property var temp: fanCurve?.running ? (fanCurve?.temps?.[fan] ?? null) : null
    readonly property var boost: fanCurve?.running ? (fanCurve?.boost?.[fan] ?? null) : null
    readonly property color ink: Theme.onSecondaryContainer
    readonly property string fanName: fan === "cpu" ? "CPU" : "GPU"
    spacing: Theme.spacingS

    function commit() {
        if (!draft || !saved) return;
        if (Curve.same(draft, saved) || service.act("fanCurve", draft) === false) draft = null;
    }
    function move(index, t, b) { draft = Curve.change(shown, fan, "points", Curve.clampDrag(points, index, t, b)); }
    function setMode(mode) { draft = Curve.change(shown, fan, "modes", mode); commit(); }
    function setPoints(points) { draft = Curve.change(shown, fan, "points", points); commit(); }
    function setOffset(value) { draft = Curve.change(shown, fan, "offsets", Math.round(value)); commit(); }
    onSavedChanged: if (draft && Curve.same(saved, draft)) draft = null
    onPendingChanged: if (!pending) draft = null
    onFanChanged: draft = null

    Item {
        width: parent.width
        height: Math.max(header.implicitHeight, tabs.height)
        Column {
            id: header
            anchors.left: parent.left
            anchors.right: tabs.left
            anchors.rightMargin: Theme.spacingS
            StyledText { text: "Fans"; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.DemiBold; color: root.ink }
            StyledText {
                objectName: "fanCurveStatus"
                width: parent.width
                text: !root.fanCurve?.running ? "Not running: the fans follow Dell's curve"
                    : root.temp === null ? root.fanName + " asleep · no extra boost"
                    : root.fanName + " " + root.temp + " °C · boost " + (root.boost ?? 0) + " %"
                font.pixelSize: Theme.fontSizeXSmall
                font.features: ({tnum: 1})
                color: Theme.withAlpha(root.ink, 0.78)
                elide: Text.ElideRight
            }
        }
        Row {
            id: tabs
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.spacingXS
            Repeater {
                model: ["cpu", "gpu"]
                Rectangle {
                    required property string modelData
                    readonly property bool selected: root.fan === modelData
                    objectName: "fanCurveTab-" + modelData
                    height: 28
                    width: tabLabel.implicitWidth + Theme.spacingM
                    radius: height / 2
                    color: Theme.withAlpha(root.ink, selected ? 0.22 : 0.09)
                    StyledText {
                        id: tabLabel
                        anchors.centerIn: parent
                        text: parent.modelData.toUpperCase()
                        font.pixelSize: Theme.fontSizeXSmall
                        font.weight: parent.selected ? Font.Bold : Font.Medium
                        color: root.ink
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.fan = parent.modelData }
                    Accessible.role: Accessible.PageTab
                    Accessible.name: modelData.toUpperCase() + " fan"
                }
            }
            DButton {
                objectName: "resetFanCurve"
                text: "Reset"
                variant: "text"
                textColor: root.ink
                buttonHeight: 28
                enabled: !root.pending && !!root.saved && !Curve.same(root.saved, root.fanCurve?.defaults)
                onClicked: root.service.act("fanCurveReset", true)
            }
        }
    }

    // M3 Expressive connected buttons, like the turbo selector: the chosen one turns round.
    Row {
        id: modes
        objectName: "fanModeGroup"
        width: parent.width
        spacing: Theme.spacingXS
        Repeater {
            model: [{text: "Auto", value: "auto"}, {text: "Offset", value: "offset"}, {text: "Curve", value: "curve"}]
            DButton {
                required property var modelData
                objectName: "fanMode-" + modelData.value
                width: (modes.width - modes.spacing * 2) / 3
                maximumWidth: width
                buttonHeight: Math.max(40, Theme.fontSizeMedium * 2.1)
                text: modelData.text
                shape: checked ? "round" : "square"
                variant: "tonal"
                backgroundColor: checked ? Theme.primary : Theme.withAlpha(root.ink, 0.09)
                textColor: checked ? Theme.primaryText : root.ink
                checkable: true
                checked: root.fanMode === modelData.value
                enabled: !root.pending && !!root.saved
                onClicked: if (!checked || root.fanMode !== modelData.value) root.setMode(modelData.value)
            }
        }
    }
    StyledText {
        objectName: "fanAutoText"
        visible: root.fanMode === "auto"
        width: parent.width
        text: "The " + root.fanName + " fan follows Dell's own curve for this mode."
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.withAlpha(root.ink, 0.78)
        wrapMode: Text.WordWrap
    }
    Column {
        visible: root.fanMode === "offset"
        width: parent.width
        // Room above the slider for its value bubble.
        spacing: Theme.spacingL
        Item {
            width: parent.width; height: offsetReadout.implicitHeight
            StyledText { anchors.left: parent.left; anchors.baseline: offsetReadout.baseline; text: "On top of Dell's curve"; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.DemiBold; color: root.ink }
            StyledText { id: offsetReadout; objectName: "fanOffsetReadout"; anchors.right: parent.right; text: "+" + root.offset + " %"; font.pixelSize: Theme.fontSizeLarge; font.weight: Font.Bold; font.features: ({tnum: 1}); color: root.ink }
        }
        DSlider {
            objectName: "fanOffsetSlider"
            width: parent.width; size: "s"; height: 34
            minimum: 0; maximum: 100; step: 5
            value: root.offset; unit: " %"; wheelEnabled: false
            trackColor: Theme.withAlpha(root.ink, 0.22)
            enabled: !root.pending && !!root.saved
            Accessible.name: root.fanName + " fan offset, percent"
            onSliderDragFinished: value => root.setOffset(value)
        }
    }

    Row {
        id: curvePresets
        objectName: "fanCurvePresets"
        visible: root.fanMode === "curve"
        spacing: Theme.spacingS
        Repeater {
            model: Curve.presets(root.fan)
            Rectangle {
                id: presetChip
                required property var modelData
                readonly property bool on: Curve.same(root.points, modelData.points)
                objectName: "fanCurvePreset-" + modelData.name
                height: 28
                width: presetText.implicitWidth + Theme.spacingL
                radius: on ? height / 2 : DC.Style.cornerRadiusS
                color: on ? Theme.primary : Theme.withAlpha(root.ink, 0.09)
                StyledText {
                    id: presetText
                    anchors.centerIn: parent
                    text: presetChip.modelData.name
                    font.pixelSize: Theme.fontSizeXSmall
                    font.weight: presetChip.on ? Font.Bold : Font.Medium
                    color: presetChip.on ? Theme.primaryText : root.ink
                }
                MouseArea {
                    anchors.fill: parent
                    enabled: !root.pending && !!root.saved && !presetChip.on
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.setPoints(presetChip.modelData.points)
                }
                Accessible.role: Accessible.Button
                Accessible.name: modelData.name + " fan curve"
            }
        }
    }
    Item {
        id: graph
        objectName: "fanCurveGraph"
        visible: root.fanMode === "curve"
        width: parent.width
        height: root.graphHeight
        readonly property real padL: 42
        readonly property real padB: 18
        readonly property real plotW: width - padL - 8
        readonly property real plotH: height - padB - 8
        function px(t) { return padL + (t - 30) / 70 * plotW; }
        function py(b) { return 8 + (1 - b / 100) * plotH; }
        function toT(x) { return 30 + (x - padL) / plotW * 70; }
        function toB(y) { return (1 - (y - 8) / plotH) * 100; }

        Canvas {
            id: canvas
            anchors.fill: parent
            property var pts: root.points
            property var wallT: root.shownWall
            onPtsChanged: requestPaint()
            onWallTChanged: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            // Hidden in Auto and Offset: draw again when Curve shows it.
            onVisibleChanged: if (visible) requestPaint()
            onPaint: {
                var ctx = getContext("2d");
                ctx.reset();
                if (!pts || pts.length !== 4) return;
                ctx.strokeStyle = Theme.withAlpha(root.ink, 0.12);
                ctx.lineWidth = 1;
                for (var b = 0; b <= 100; b += 50) { ctx.beginPath(); ctx.moveTo(graph.padL, graph.py(b)); ctx.lineTo(graph.padL + graph.plotW, graph.py(b)); ctx.stroke(); }
                for (var t = 40; t <= 100; t += 20) { ctx.beginPath(); ctx.moveTo(graph.px(t), 8); ctx.lineTo(graph.px(t), 8 + graph.plotH); ctx.stroke(); }
                if (wallT !== null) {
                    // Past the wall: shaded, since the CPU never gets there.
                    ctx.fillStyle = Theme.withAlpha(root.ink, 0.07);
                    ctx.fillRect(graph.px(wallT), 8, graph.px(100) - graph.px(wallT), graph.plotH);
                    ctx.strokeStyle = Theme.withAlpha(root.ink, 0.55);
                    ctx.setLineDash([4, 3]);
                    ctx.beginPath(); ctx.moveTo(graph.px(wallT), 8); ctx.lineTo(graph.px(wallT), 8 + graph.plotH); ctx.stroke();
                    ctx.setLineDash([]);
                }
                ctx.beginPath();
                ctx.moveTo(graph.px(30), graph.py(pts[0][1]));
                for (var i = 0; i < pts.length; i++) ctx.lineTo(graph.px(pts[i][0]), graph.py(pts[i][1]));
                ctx.lineTo(graph.px(100), graph.py(pts[3][1]));
                ctx.lineTo(graph.px(100), graph.py(0));
                ctx.lineTo(graph.px(30), graph.py(0));
                ctx.closePath();
                ctx.fillStyle = Theme.withAlpha(Theme.primary, 0.16);
                ctx.fill();
                ctx.beginPath();
                ctx.moveTo(graph.px(30), graph.py(pts[0][1]));
                for (var j = 0; j < pts.length; j++) ctx.lineTo(graph.px(pts[j][0]), graph.py(pts[j][1]));
                ctx.lineTo(graph.px(100), graph.py(pts[3][1]));
                ctx.strokeStyle = Theme.primary;
                ctx.lineWidth = 2;
                ctx.stroke();
            }
        }
        Repeater {
            model: [0, 50, 100]
            StyledText {
                required property int modelData
                x: 0; width: graph.padL - 6; y: graph.py(modelData) - height / 2
                horizontalAlignment: Text.AlignRight
                text: modelData + "%"
                font.pixelSize: Theme.fontSizeXSmall
                color: Theme.withAlpha(root.ink, 0.6)
            }
        }
        Repeater {
            model: [40, 60, 80, 100]
            StyledText {
                required property int modelData
                x: Math.min(graph.width - width, graph.px(modelData) - width / 2); y: graph.height - height
                text: modelData + "°"
                font.pixelSize: Theme.fontSizeXSmall
                color: Theme.withAlpha(root.ink, 0.6)
            }
        }
        StyledText {
            objectName: "fanCurveWall"
            visible: root.shownWall !== null
            readonly property real lineX: graph.px(root.shownWall ?? 30)
            x: lineX + width + 4 <= graph.width ? lineX + 4 : lineX - width - 4
            y: 10
            text: "Limit " + (root.shownWall ?? 0) + "°"
            font.pixelSize: Theme.fontSizeXSmall
            font.weight: Font.DemiBold
            color: Theme.withAlpha(root.ink, 0.75)
        }
        // Where the fan is now.
        Rectangle {
            visible: root.temp !== null && root.temp >= 30 && root.temp <= 100
            x: graph.px(root.temp ?? 30) - width / 2; y: 8
            width: 1; height: graph.plotH
            color: Theme.withAlpha(root.ink, 0.5)
        }
        Rectangle {
            objectName: "fanCurveNow"
            visible: root.temp !== null && root.boost !== null
            width: 8; height: 8; radius: 4
            x: graph.px(Math.max(30, Math.min(100, root.temp ?? 30))) - 4
            y: graph.py(root.boost ?? 0) - 4
            color: root.ink
        }
        Repeater {
            model: root.points.length
            Rectangle {
                id: handle
                required property int index
                readonly property var point: root.points[index] ?? [30, 0]
                objectName: "fanCurvePoint" + index
                width: 16; height: 16; radius: 8
                x: graph.px(point[0]) - 8; y: graph.py(point[1]) - 8
                color: drag.pressed || activeFocus ? Theme.primary : Theme.surfaceContainerHighest
                border.width: 2
                border.color: Theme.primary
                activeFocusOnTab: true
                Accessible.role: Accessible.Slider
                Accessible.name: root.fanName + " point " + (index + 1) + ": " + point[0] + " °C, boost " + point[1] + " %"
                Keys.onPressed: event => {
                    var dt = event.key === Qt.Key_Left ? -1 : event.key === Qt.Key_Right ? 1 : 0;
                    var db = event.key === Qt.Key_Down ? -5 : event.key === Qt.Key_Up ? 5 : 0;
                    if (!dt && !db) return;
                    root.move(index, point[0] + dt, point[1] + db);
                    event.accepted = true;
                }
                Keys.onReleased: event => { if (!event.isAutoRepeat && [Qt.Key_Left, Qt.Key_Right, Qt.Key_Up, Qt.Key_Down].indexOf(event.key) >= 0) root.commit(); }
                MouseArea {
                    id: drag
                    anchors.fill: parent
                    anchors.margins: -8
                    enabled: !root.pending && !!root.saved
                    cursorShape: Qt.SizeAllCursor
                    preventStealing: true
                    onPositionChanged: mouse => {
                        if (!pressed) return;
                        var p = mapToItem(graph, mouse.x, mouse.y);
                        root.move(handle.index, graph.toT(p.x), graph.toB(p.y));
                    }
                    onReleased: root.commit()
                }
            }
        }
    }
}
