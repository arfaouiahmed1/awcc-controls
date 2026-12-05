import QtQuick
import QtQuick.Shapes
import qs.Common
import qs.Services
import qs.DCommon.Common as DC
import qs.DCommon.Widgets
import qs.Modules.DBar
import "../Presentation.js" as Presentation
import "." as UI

// CPU or GPU fan reading for the bar. The host is the AWCC Controls bar widget (a PluginComponent); this item
// owns only fan state and supplies the pill components. Nothing here animates: the glyph is static.
Item {
    id: root
    property var host: null
    property string device: "cpu"
    property bool active: false
    property var controller: host?.controller ?? null
    property var settingsOverride: null
    // Live settings store, so edits reach the pill immediately (as they did when it was its own plugin).
    readonly property var shared: settingsOverride ?? SettingsData.pluginSettings.awccControls ?? host?.pluginData ?? ({})
    property var leasedController: null
    readonly property bool cpu: device === "cpu"
    readonly property string deviceLabel: cpu ? "CPU" : "GPU"
    readonly property real textSize: host?.textSize ?? Theme.fontSizeSmall
    readonly property real widgetThickness: host?.widgetThickness ?? 30
    readonly property var barConfig: host?.barConfig ?? null
    readonly property real barSpacing: host?.barSpacing ?? 4
    readonly property var rawRpm: controller?.sensorNumber(device + "_rpm") ?? null
    readonly property var rawTemperature: controller?.sensorNumber(device + "_temp") ?? null
    readonly property int rpm: rawRpm === null ? -1 : Math.round(rawRpm)
    readonly property int temperature: rawTemperature === null ? -1 : Math.round(rawTemperature)
    readonly property bool rpmOk: rpm >= 0
    // A sleeping dGPU has no load or GPU temperature to show; the pill says so instead of printing 0%.
    readonly property bool asleep: !cpu && (controller?.gpuAsleep ?? false)
    // While the dGPU sleeps the built-in GPU is doing the work: its load takes the pill's place, if wanted.
    readonly property var igpuLoad: asleep && opts.fanPillIgpu && controller?.snapshot?.igpu_present === true
        ? (controller?.metricNumber?.("igpu_load_pct") ?? null) : null
    readonly property var opts: Presentation.options(shared, false)
    // Both fans follow one shared accent role, so the CPU and GPU chips always match.
    readonly property color accent: opts.fanPillAccent === "secondary" ? Theme.secondary
        : opts.fanPillAccent === "tertiary" ? Theme.tertiary : Theme.primary
    readonly property bool icons: opts.fanPillIcons
    readonly property color textColor: Theme.surfaceText
    readonly property color iconTone: Theme.surfaceText
    // `var`, not `real`: a missing reading must stay null and show "–", never 0%.
    readonly property var usagePercent: controller?.metricNumber(cpu ? "cpu_utilization_pct" : "gpu_utilization_pct") ?? null
    readonly property string tempString: Presentation.tempText(rawTemperature, shared, !icons)
    readonly property string tempDigits: opts.temperatureUnit === "F" ? "888" : "88"
    readonly property bool boxes: opts.fanPillSeparator === "boxes"
    // Host padding, so a boxed group is as wide as any other bar pill with the same content.
    readonly property real boxPadding: Theme.snap((barConfig?.widgetPadding ?? SettingsData.barWidgetPaddingDefault) * (widgetThickness / 30), 1) + 2
    readonly property bool mirrored: Presentation.fanMirrored(shared, device)
    readonly property bool mirrorOrder: Presentation.fanMirrorOrder(shared, device)
    readonly property bool mirrorIcons: Presentation.fanMirrorIcons(shared, device)
    StyledText { id: rpmReserveRef; visible: false; text: "8888"; font.pixelSize: root.textSize; font.features: ({tnum:1}) }
    StyledText { id: unitReserveRef; visible: false; text: "RPM"; font.pixelSize: root.textSize }


    property bool hiddenByRule: false
    // A pill hidden by the auto-hide rule must keep reading, or it could never come back.
    readonly property bool telemetryActive: active && (((host?.visible ?? true) && (host?.surfaceLive ?? true))
        || (opts.fanPillAutoHide !== "off" && hiddenByRule && (host?.surfaceContext?.live ?? true)))
    function evaluateHide() {
        if (!active) return;
        var rpmNow = rawRpm === null ? null : Math.round(rawRpm);
        var known = Presentation.fanReadingKnown(shared, rpmNow, rawTemperature);
        // Readings that stay unknown must not hide a fan: after a grace period the pill is revealed.
        if (known) revealTimer.stop(); else if (hiddenByRule && !revealTimer.running) revealTimer.start();
        var next = Presentation.fanHidden(hiddenByRule, shared, rpmNow, rawTemperature);
        // Hiding waits for the condition to hold, so a fan that idles on and off cannot make the pill flap.
        // Showing again is immediate.
        if (next && !hiddenByRule) { if (!hideTimer.running) hideTimer.start(); return; }
        hideTimer.stop();
        if (next !== hiddenByRule) hiddenByRule = next;
    }
    property int hideDelayMs: 8000
    Timer {
        id: hideTimer
        interval: root.hideDelayMs
        onTriggered: {
            var rpmNow = root.rawRpm === null ? null : Math.round(root.rawRpm);
            if (Presentation.fanHidden(false, root.shared, rpmNow, root.rawTemperature)) root.hiddenByRule = true;
        }
    }
    Timer { id: revealTimer; interval: 8000; onTriggered: root.hiddenByRule = false }
    onHiddenByRuleChanged: {
        if (!host) return;
        if (hiddenByRule) host.setVisibilityOverride(false); else host.clearVisibilityOverride();
    }
    onActiveChanged: { if (!active && hiddenByRule) hiddenByRule = false; evaluateHide(); syncTelemetry(); }
    onRawRpmChanged: { evaluateHide(); seedTrend(); }
    onRawTemperatureChanged: { evaluateHide(); seedTrend(); }
    onOptsChanged: { evaluateHide(); seedTrend(); }
    // Trend history of the chosen metric, newest last. Only grows while the pill is live.
    property var trendValues: []
    function recordTrend() {
        var value = opts.fanPillTrendMetric === "rpm" ? rawRpm : rawTemperature;
        if (typeof value !== "number" || !isFinite(value)) return;
        var next = trendValues.concat([value]);
        trendValues = next.length > 40 ? next.slice(next.length - 40) : next;
    }
    function seedTrend() { if (opts.fanPillTrend && telemetryActive && trendValues.length === 0) recordTrend(); }
    Connections {
        target: root.controller
        enabled: root.opts.fanPillTrend && root.telemetryActive
        function onSnapshotChanged() { root.recordTrend(); }
    }
    readonly property string trendMetric: opts.fanPillTrendMetric
    onTrendMetricChanged: { trendValues = []; seedTrend(); }
    // The shared daemon owns the only backend process. Hidden surfaces release their leases.
    function syncTelemetry() {
        var next = telemetryActive ? controller : null;
        if (leasedController === next) return;
        if (leasedController) leasedController.telemetrySubscribers--;
        leasedController = next;
        if (next) next.telemetrySubscribers++;
    }
    onControllerChanged: { syncTelemetry(); seedTrend(); }
    onTelemetryActiveChanged: { syncTelemetry(); seedTrend(); }
    Component.onCompleted: { syncTelemetry(); seedTrend(); }
    Component.onDestruction: { if (leasedController) leasedController.telemetrySubscribers--; leasedController = null; }

    // Shared chip tokens. A mirrored chip reverses the token order, never the reading direction,
    // so letters and numbers stay readable.
    // Spins at a speed that follows the measured RPM, only while the fan turns and the pill is shown.
    readonly property bool spinning: opts.fanAnimation && rpm > 0 && telemetryActive && (host?.visible ?? true)
    readonly property real spinPeriod: rpm > 0 ? Math.max(600, 4000000 / rpm) : 4000
    readonly property real iconSize: root.textSize + Theme.spacingS + 2
    readonly property real iconGlyphScale: 0.66
    // Unit marks (gauge, thermometer, usage chip) sit beside their numbers like a unit, without a shape.
    readonly property real unitGlyphSize: root.textSize + 2
    readonly property color unitTone: Theme.withAlpha(root.accent, 0.85)
    property Component rotorToken: Component {
        UI.ShapeIcon {
            objectName: "rotorGlyph"
            glyph: "fan"
            size: root.textSize + Theme.spacingS + 2
            glyphScale: 0.66
            color: root.rpm <= 0 ? Theme.surfaceVariantText : root.accent
            spinning: root.spinning
            period: root.spinPeriod
            Accessible.ignored: true
        }
    }
    property Component labelToken: Component {
        Item {
            implicitWidth: root.icons ? chipIcon.width : chipName.implicitWidth
            implicitHeight: root.icons ? chipIcon.height : chipName.implicitHeight
            UI.ShapeIcon {
                id: chipIcon
                visible: root.icons
                objectName: "chipLabelIcon"
                glyph: root.cpu ? "chip" : "card"
                size: root.iconSize
                glyphScale: root.iconGlyphScale
                color: Theme.surface
                container: root.accent
                Accessible.ignored: true
            }
            StyledText {
                id: chipName
                objectName: "chipLabel"
                visible: !root.icons
                text: root.deviceLabel
                font.pixelSize: root.textSize
                font.weight: Font.DemiBold
                color: root.textColor
                LayoutMirroring.enabled: false
            }
        }
    }
    property Component rpmToken: Component {
        StyledText {
            objectName: "rpmValue"
            text: root.rpmOk ? String(root.rpm) : "–"
            font.pixelSize: root.textSize
            font.features: ({tnum:1})
            color: root.textColor
            LayoutMirroring.enabled: false
        }
    }
    property Component unitToken: Component {
        Item {
            implicitWidth: root.icons ? unitIcon.width : unitText.implicitWidth
            implicitHeight: root.icons ? unitIcon.height : unitText.implicitHeight
            UI.BarGlyph { id: unitIcon; visible: root.icons; objectName: "rpmUnitIcon"; name: "gauge"; size: root.unitGlyphSize; color: root.unitTone; anchors.verticalCenter: parent.verticalCenter; Accessible.ignored: true }
            StyledText {
                id: unitText
                visible: !root.icons
                objectName: "rpmUnit"
                text: "RPM"
                font.pixelSize: root.textSize
                color: root.textColor
                LayoutMirroring.enabled: false
            }
        }
    }
    property Component usageToken: Component {
        Row {
            spacing: root.icons ? Theme.spacingXS : 3
            layoutDirection: root.mirrorIcons ? Qt.RightToLeft : Qt.LeftToRight
            UI.BarGlyph {
                visible: root.icons
                objectName: "usageIcon"
                name: root.cpu ? "chip" : "card"
                size: root.unitGlyphSize
                color: root.unitTone
                Accessible.ignored: true
                anchors.verticalCenter: parent.verticalCenter
            }
            StyledText {
                id: usageNumber
                objectName: "usageValue"
                text: Presentation.usageText(root.usagePercent)
                width: root.boxes ? implicitWidth : Math.max(usageReserve.implicitWidth, implicitWidth)
                font.pixelSize: root.textSize
                font.features: ({tnum:1})
                color: root.textColor
                horizontalAlignment: (root.icons ? root.mirrorIcons : root.mirrorOrder) ? Text.AlignRight : Text.AlignLeft
                anchors.verticalCenter: parent.verticalCenter
                LayoutMirroring.enabled: false
            }
            StyledText { id: usageReserve; visible: false; text: "88%"; font: usageNumber.font }
        }
    }
    property Component trendToken: Component {
        Item {
            id: trend
            objectName: "chipTrend"
            readonly property real boxWidth: 56
            readonly property real boxHeight: root.textSize + Theme.spacingXS
            implicitWidth: boxWidth
            implicitHeight: boxHeight
            readonly property var pts: Presentation.sparkPoints(root.trendValues, boxWidth, boxHeight, 3, 3, root.opts.fanPillTrendMetric === "rpm" ? 250 : 4)
            readonly property string path: Presentation.sparkPath(pts)
            readonly property bool singlePoint: trend.path === "" && root.trendValues.length === 1
            // A quiet baseline while the first two samples arrive, so the pill never shows a gap.
            Rectangle {
                visible: trend.singlePoint
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 3
                height: 1.5
                radius: 1
                color: Theme.withAlpha(root.accent, 0.35)
            }
            Shape {
                anchors.fill: parent
                visible: trend.path !== ""
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: "transparent"
                    strokeColor: root.accent
                    strokeWidth: 2
                    capStyle: ShapePath.RoundCap
                    joinStyle: ShapePath.RoundJoin
                    PathSvg { path: trend.path }
                }
            }
            Rectangle {
                visible: trend.path !== "" || trend.singlePoint
                readonly property var last: trend.pts.length >= 2 ? trend.pts[trend.pts.length - 1] : [trend.boxWidth - 3, trend.boxHeight / 2]
                x: last[0] - width / 2; y: last[1] - height / 2
                width: 5; height: 5; radius: 3
                color: root.accent
            }
        }
    }
    property Component tempToken: Component {
        Row {
            spacing: root.icons ? Theme.spacingXS : 3
            layoutDirection: root.mirrorIcons ? Qt.RightToLeft : Qt.LeftToRight
            UI.BarGlyph {
                visible: root.icons
                objectName: "tempIcon"
                name: "thermo"
                size: root.unitGlyphSize
                color: root.unitTone
                Accessible.ignored: true
                anchors.verticalCenter: parent.verticalCenter
            }
            StyledText {
                id: tempNumber
                objectName: "tempValue"
                text: root.tempString
                anchors.verticalCenter: parent.verticalCenter
                width: root.boxes ? implicitWidth : Math.max(tempReserve.implicitWidth, implicitWidth)
                font.pixelSize: root.textSize
                font.features: ({tnum:1})
                color: root.textColor
                horizontalAlignment: (root.icons ? root.mirrorIcons : root.mirrorOrder) ? Text.AlignRight : Text.AlignLeft
                LayoutMirroring.enabled: false
            }
            StyledText { id: tempReserve; visible: false; text: root.icons ? root.tempDigits + "°" : root.tempDigits + (root.opts.temperatureUnit === "F" ? "°F" : "°C"); font: tempNumber.font }
        }
    }
    function tokenComponent(name) {
        switch (name) {
        case "rotor": return rotorToken;
        case "label": return labelToken;
        case "rpm": return rpmToken;
        case "unit": return unitToken;
        case "trend": return trendToken;
        case "usage": return usageToken;
        default: return tempToken;
        }
    }
    readonly property string tooltip: asleep
        ? "GPU is asleep\nThe driver has powered it down; it wakes when an app needs it.\n"
            + (igpuLoad === null ? "" : "Integrated GPU: " + Presentation.usageText(igpuLoad) + " load\n") + "Board sensor near the GPU: "
            + (temperature >= 0 ? Presentation.tempText(rawTemperature, shared, true) : "unavailable") + " · fan " + (rpm === 0 ? "stopped" : rpmOk ? rpm + " RPM" : "unavailable")
        : deviceLabel + " fan\n" + (rpmOk ? rpm + " RPM" : "Fan speed unavailable") + " · "
        + (temperature >= 0 ? Presentation.tempText(rawTemperature, shared, true) : "Temperature unavailable") + "\nClick: open the panel"

    property Component horizontalPill: Component {
      Item {
        id: pillHost
        implicitWidth: asleepRow.visible ? asleepRow.implicitWidth : tokens.implicitWidth
        implicitHeight: tokens.implicitHeight
        property var hostPill: null
        // In "separate boxes" mode the host's single capsule is switched off; each group draws its own.
        function applyBackground() {
            if (!hostPill || !("noBackground" in hostPill)) return;
            hostPill.noBackground = root.boxes ? true : !hostPill.widgetBackground;
        }
        Component.onCompleted: {
            var p = parent;
            while (p && !("noBackground" in p && "widgetBackground" in p)) p = p.parent;
            hostPill = p;
            applyBackground();
        }
        Component.onDestruction: if (hostPill) hostPill.noBackground = !hostPill.widgetBackground
        Connections { target: root; function onBoxesChanged() { pillHost.applyBackground(); } }
        Row {
            id: tokens
            objectName: "chipTokens"
            visible: !asleepRow.visible
            spacing: root.boxes ? root.barSpacing : root.icons ? Theme.spacingM : 6
            readonly property var layout: Presentation.fanLayout(root.shared, root.device)
            readonly property var order: Presentation.fanTokens(root.shared, root.device)
            function isData(item) {
                return !!item && !item.dot && (item.tokens || []).some(function(t) {
                    return t === "rpm" || t === "unit" || t === "temp" || t === "usage" || t === "trend";
                });
            }
            Repeater {
                model: tokens.layout
                delegate: Item {
                    id: entry
                    required property var modelData
                    required property int index
                    readonly property bool isDot: !!modelData.dot
                    // Icon mode uses spacing between readings, not dot separators.
                    visible: !(isDot && root.icons)
                    // With no separator, adjacent readings get a little more room than icon -> value.
                    readonly property real extraGap: (!root.boxes && root.opts.fanPillSeparator === "none" && !root.icons && index > 0 && tokens.isData(modelData) && tokens.isData(tokens.layout[index - 1])) ? 4 : 0
                    width: isDot ? dotText.implicitWidth : (groupBox.width + extraGap)
                    height: isDot ? dotText.implicitHeight : groupBox.height
                    anchors.verticalCenter: parent.verticalCenter
                    StyledText {
                        id: dotText
                        objectName: entry.isDot ? "chipDot" : ""
                        visible: entry.isDot
                        text: "·"
                        font.pixelSize: root.textSize
                        color: Theme.surfaceVariantText
                        anchors.centerIn: parent
                        LayoutMirroring.enabled: false
                    }
                    Rectangle {
                        id: groupBox
                        x: entry.extraGap
                        visible: !entry.isDot
                        readonly property bool isRpmGroup: !entry.isDot && (entry.modelData.tokens || []).indexOf("rpm") >= 0
                        // Room for four digits keeps a spinning fan's pill steady; a stopped fan ("0 RPM")
                        // needs none, or the reserve shows as a gap next to the name.
                        readonly property real rpmGroupMinWidth: isRpmGroup && !root.boxes && root.rpm !== 0
                            ? rpmReserveRef.implicitWidth + (root.opts.fanPillShowUnit
                                ? (root.icons ? root.unitGlyphSize : unitReserveRef.implicitWidth) + groupRow.spacing
                                : 0)
                            : 0
                        // Boxes are real bar pills: the host's own fill, radius and height, one per group.
                        height: entry.isDot ? 0 : root.boxes ? root.widgetThickness : groupRow.implicitHeight
                        width: entry.isDot ? 0 : Math.max(groupRow.implicitWidth, rpmGroupMinWidth) + (root.boxes ? root.boxPadding * 2 : 0)
                        radius: root.boxes ? BarMetrics.pillRadius(root.widgetThickness, BarMetrics.widgetStyle(root.barConfig)) : 0
                        color: root.boxes ? BarMetrics.widgetFill(root.barConfig) : "transparent"
                        Row {
                            id: groupRow
                            objectName: "chipGroup"
                            anchors.verticalCenter: parent.verticalCenter
                            x: (groupBox.isRpmGroup && !root.boxes)
                                ? (root.mirrorOrder ? 0 : Math.max(0, groupBox.width - width))
                                : (groupBox.width - width) / 2
                            spacing: Theme.spacingXS
                            Repeater {
                                model: entry.isDot ? [] : entry.modelData.tokens
                                delegate: Loader {
                                    required property string modelData
                                    anchors.verticalCenter: parent.verticalCenter
                                    sourceComponent: root.tokenComponent(modelData)
                                }
                            }
                        }
                    }
                }
            }
        }
        // Asleep: a moon and one word replace the readings. Mirrored pills keep the moon on the outer edge.
        Row {
            id: asleepRow
            objectName: "asleepLabel"
            anchors.centerIn: parent
            spacing: 5
            visible: root.asleep
            layoutDirection: root.mirrored ? Qt.RightToLeft : Qt.LeftToRight
            UI.ShapeIcon {
                anchors.verticalCenter: parent.verticalCenter
                icon: "bedtime"
                size: root.textSize + Theme.spacingS + 2
                glyphScale: 0.66
                color: root.accent
                Accessible.ignored: true
            }
            StyledText {
                visible: root.opts.fanPillShowLabel || root.igpuLoad !== null
                anchors.verticalCenter: parent.verticalCenter
                text: root.igpuLoad === null ? "GPU" : "iGPU"
                font.pixelSize: root.textSize
                font.weight: Font.DemiBold
                color: root.textColor
                LayoutMirroring.enabled: false
            }
            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                objectName: "asleepValue"
                text: root.igpuLoad === null ? "Asleep" : Presentation.usageText(root.igpuLoad)
                font.pixelSize: root.textSize
                font.features: ({tnum: 1})
                color: Theme.surfaceVariantText
                LayoutMirroring.enabled: false
            }
        }
        StateLayer {
            acceptedButtons: Qt.NoButton
            cursorShape: Qt.ArrowCursor
            stateColor: "transparent"
            enableRipple: false
            // No hover tooltip: it covered the readings it repeated. Screen readers still get the text.
            Accessible.description: root.tooltip
        }
      }
    }
    property Component verticalPill: Component {
        Column {
            spacing: Theme.spacingXXS
            UI.BarGlyph {
                visible: !root.asleep
                name: "fan"
                size: root.textSize + Theme.spacingXS
                color: root.rpm <= 0 ? Theme.surfaceVariantText : root.accent
                anchors.horizontalCenter: parent.horizontalCenter
                Accessible.ignored: true
            }
            DIcon {
                visible: root.asleep
                name: "bedtime"
                size: root.textSize + Theme.spacingXS
                color: root.accent
                anchors.horizontalCenter: parent.horizontalCenter
                Accessible.ignored: true
            }
            StyledText {
                id: verticalNumber
                objectName: "rpmValue"
                text: root.asleep ? "zz" : root.rpmOk ? String(root.rpm) : "–"
                font.pixelSize: root.textSize
                width: verticalReserve.implicitWidth
                horizontalAlignment: Text.AlignHCenter
                font.features: ({tnum:1})
                color: root.textColor
                anchors.horizontalCenter: parent.horizontalCenter
            }
            StyledText {
                visible: root.opts.fanPillTemperature && !root.asleep
                text: Presentation.tempText(root.rawTemperature, root.shared, false)
                font.pixelSize: Math.max(9, root.textSize - 1)
                font.features: ({tnum:1})
                color: root.textColor
                anchors.horizontalCenter: parent.horizontalCenter
            }
            StyledText { id: verticalReserve; visible: false; text: "88888"; font: verticalNumber.font }
        }
    }
}
