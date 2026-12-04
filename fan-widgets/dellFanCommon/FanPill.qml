import QtQuick
import QtQuick.Shapes
import Quickshell
import qs.Common
import qs.Services
import qs.DCommon.Common as DC
import qs.DCommon.Widgets
import qs.Modules.Plugins
import qs.Modules.DBar
import "Presentation.js" as Presentation
import "ui" as UI

PluginComponent {
    id: root
    property string device: "cpu"
    property var controller: PluginService.pluginDaemonInstances.dellG15 ?? null
    property var widgetService: BarWidgetService
    property var leasedController: null
    readonly property bool cpu: device === "cpu"
    readonly property string deviceLabel: cpu ? "CPU" : "GPU"
    readonly property var rawRpm: controller?.sensorNumber(device + "_rpm") ?? null
    readonly property var rawTemperature: controller?.sensorNumber(device + "_temp") ?? null
    readonly property int rpm: rawRpm === null ? -1 : Math.round(rawRpm)
    readonly property int temperature: rawTemperature === null ? -1 : Math.round(rawTemperature)
    readonly property bool rpmOk: rpm >= 0
    property var settingsOverride: null
    readonly property var shared: settingsOverride ?? SettingsData.pluginSettings.dellG15 ?? ({})
    // Both fans follow one shared accent role, so the CPU and GPU chips always match.
    readonly property color accent: shared.fanPillAccent === "secondary" ? Theme.secondary
        : shared.fanPillAccent === "tertiary" ? Theme.tertiary : Theme.primary
    readonly property int spinSign: Presentation.fanSpinSign(shared, device)
    readonly property var opts: Presentation.options(shared, false)
    readonly property bool icons: opts.fanPillIcons
    readonly property real wallC: controller?.metricNumber("tcc_target_c") ?? 85
    // Colour drifts from the base colour through warning to error as temperature and/or speed climb.
    readonly property real colorFactor: Presentation.colorFactor(shared, rawTemperature, wallC, rawRpm)
    // The shown factor glides toward the measured one, so colour flows instead of jumping.
    property real shownFactor: colorFactor
    Behavior on shownFactor { enabled: root.motionOk; NumberAnimation { duration: 1100; easing.type: Easing.OutCubic } }
    readonly property bool tintText: shownFactor > 0.002 && opts.fanPillHeatTarget !== "icon"
    readonly property bool tintIcon: shownFactor > 0.002 && opts.fanPillHeatTarget !== "text"
    function tone(base) {
        var f = shownFactor;
        if (f <= 0) return base;
        return f < 0.5 ? Theme.blend(base, Theme.warning, f * 2) : Theme.blend(Theme.warning, Theme.error, (f - 0.5) * 2);
    }
    // Smoothly track DMS theme/wallpaper colour changes while keeping heat/target switches instant.
    readonly property bool colorAnimOk: root.motionOk && root.telemetryActive
    property color animSurfaceText: Theme.surfaceText
    Behavior on animSurfaceText { enabled: root.colorAnimOk; DC.DColorAnim {} }
    property color animSurfaceVariantText: Theme.surfaceVariantText
    Behavior on animSurfaceVariantText { enabled: root.colorAnimOk; DC.DColorAnim {} }
    property color animAccent: accent
    Behavior on animAccent { enabled: root.colorAnimOk; DC.DColorAnim {} }
    readonly property color textColor: tintText ? tone(animSurfaceText) : animSurfaceText
    readonly property color iconTone: tintIcon ? tone(animSurfaceText) : animSurfaceText
    readonly property real usagePercent: controller?.metricNumber(cpu ? "cpu_utilization_pct" : "gpu_utilization_pct") ?? null
    readonly property real signalFactor: Presentation.signalFactor(rawTemperature, wallC, rawRpm)
    // Effects have use cases: wind for a fan working, lava for a chip heating; "subtle" mode warms in earlier.
    readonly property real windStrength: Presentation.effectiveWindLevel(shared, rawRpm)
    readonly property real lavaStrength: Presentation.effectiveLavaLevel(shared, rawTemperature, wallC)
    readonly property bool windOn: Presentation.effectHasWind(opts.fanPillEffect)
    readonly property bool lavaOn: Presentation.effectHasLava(opts.fanPillEffect)
    readonly property bool fireOn: Presentation.effectHasFire(opts.fanPillEffect)
    readonly property bool onBattery: typeof BatteryService !== "undefined" && BatteryService && BatteryService.batteryAvailable === true && BatteryService.isPluggedIn === false
    readonly property bool effectActive: ((windOn && windStrength > 0) || ((lavaOn || fireOn) && lavaStrength > 0) || surge > 0.01) && motionOk && telemetryActive && !onBattery
    readonly property int windDirection: mirrored ? -1 : 1
    readonly property string tempString: Presentation.tempText(rawTemperature, shared, !icons)
    readonly property string tempDigits: opts.temperatureUnit === "F" ? "888" : "88"
    readonly property bool boxes: Presentation.options(shared, false).fanPillSeparator === "boxes"
    // Host padding, so a boxed group is as wide as any other bar pill with the same content.
    readonly property real boxPadding: Theme.snap((barConfig?.widgetPadding ?? SettingsData.barWidgetPaddingDefault) * (widgetThickness / 30), 1) + 2
    readonly property bool mirrored: Presentation.fanMirrored(shared, device)
    readonly property bool mirrorOrder: Presentation.fanMirrorOrder(shared, device)
    readonly property bool mirrorIcons: Presentation.fanMirrorIcons(shared, device)
    readonly property string dot: Presentation.fanDot(shared, device)
    StyledText { id: rpmReserveRef; visible: false; text: "8888"; font.pixelSize: root.textSize; font.features: ({tnum:1}) }
    StyledText { id: unitReserveRef; visible: false; text: "RPM"; font.pixelSize: root.textSize }
    readonly property bool motionOk: (pluginData.motionMode ?? SettingsData.pluginSettings.dellG15?.motionMode) !== "reduced"
        && !DC.Style.reduceMotion && DC.Style.currentAnimationSpeed !== DC.Style.AnimationSpeed.None
    // Thermal alert for this fan (hot, at the limit, cooled, fan maxed), shown as a banner for a few seconds.
    property var alertInfo: null
    Timer { id: alertTimer; interval: 5200; onTriggered: root.alertInfo = null }
    Connections {
        target: root.controller
        ignoreUnknownSignals: true
        function onThermalAlert(info) {
            if (info.device !== root.device || root.opts.alerts === "off") return;
            root.alertInfo = info;
            alertTimer.restart();
        }
    }
    property real surge: alertInfo && (alertInfo.kind === "hot" || alertInfo.kind === "limit" || alertInfo.kind === "fan") ? 1 : 0
    Behavior on surge { enabled: root.motionOk; NumberAnimation { duration: 700; easing.type: Easing.InOutSine } }
    function alertTone(kind) { return kind === "limit" ? Theme.error : kind === "cooled" ? Theme.tertiary : Theme.warning; }
    property bool hiddenByRule: false
    // A pill hidden by the auto-hide rule must keep reading, or it could never come back.
    readonly property bool telemetryActive: (visible && surfaceLive)
        || (opts.fanPillAutoHide !== "off" && hiddenByRule && (surfaceContext?.live ?? true))
    function evaluateHide() {
        var rpmNow = rawRpm === null ? null : Math.round(rawRpm);
        var known = Presentation.fanReadingKnown(shared, rpmNow, rawTemperature);
        // Readings that stay unknown must not hide a fan: after a grace period the pill is revealed.
        if (known) revealTimer.stop(); else if (hiddenByRule && !revealTimer.running) revealTimer.start();
        var next = Presentation.fanHidden(hiddenByRule, shared, rpmNow, rawTemperature);
        // Hiding waits for the condition to hold for a while, so a fan that idles on and off cannot make the
        // pill flap in and out of the bar. Showing again is immediate.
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
    onHiddenByRuleChanged: { if (hiddenByRule) setVisibilityOverride(false); else clearVisibilityOverride(); }
    onRawRpmChanged: { evaluateHide(); if (opts.fanPillTrend && telemetryActive && trendValues.length === 0) recordTrend(); }
    onRawTemperatureChanged: { evaluateHide(); if (opts.fanPillTrend && telemetryActive && trendValues.length === 0) recordTrend(); }
    onOptsChanged: { evaluateHide(); if (opts.fanPillTrend && telemetryActive && trendValues.length === 0) recordTrend(); }
    // Trend history of the chosen metric, newest last. Only grows while the pill is live.
    property var trendValues: []
    function recordTrend() {
        var value = opts.fanPillTrendMetric === "rpm" ? rawRpm : rawTemperature;
        if (typeof value !== "number" || !isFinite(value)) return;
        var next = trendValues.concat([value]);
        trendValues = next.length > 40 ? next.slice(next.length - 40) : next;
    }
    Connections {
        target: root.controller
        enabled: root.opts.fanPillTrend && root.telemetryActive
        function onSnapshotChanged() { root.recordTrend(); }
    }
    readonly property string trendMetric: opts.fanPillTrendMetric
    onTrendMetricChanged: { trendValues = []; if (opts.fanPillTrend && telemetryActive) recordTrend(); }
    property real phase: 0
    // The shared daemon owns the only backend process. Hidden surfaces release their leases.
    function syncTelemetry() {
        var next = telemetryActive ? controller : null;
        if (leasedController === next) return;
        if (leasedController) leasedController.telemetrySubscribers--;
        leasedController = next;
        if (next) next.telemetrySubscribers++;
    }
    onControllerChanged: { syncTelemetry(); if (opts.fanPillTrend && telemetryActive && trendValues.length === 0) recordTrend(); }
    onTelemetryActiveChanged: { syncTelemetry(); if (opts.fanPillTrend && telemetryActive && trendValues.length === 0) recordTrend(); }
    Component.onCompleted: { syncTelemetry(); if (opts.fanPillTrend && telemetryActive) recordTrend(); }
    Component.onDestruction: { if (leasedController) leasedController.telemetrySubscribers--; if (leasedPanel) leasedPanel.expandedPanels--; }
    // The panel opens under the fan that was clicked, not under the mode chip.
    popoutWidth: Math.max(740, Math.min(960, Number(shared.panelWidth) || 900))
    popoutHeight: 690
    property var leasedPanel: null
    function syncPanel() {
        var next = interactionActive ? controller : null;
        if (leasedPanel === next) return;
        if (leasedPanel) leasedPanel.expandedPanels--;
        leasedPanel = next;
        if (next) next.expandedPanels++;
    }
    onInteractionActiveChanged: syncPanel()
    popoutContent: Component {
        Item {
            implicitWidth: panelLoader.item?.implicitWidth ?? 0
            implicitHeight: panelLoader.item?.implicitHeight ?? 0
            Loader {
                id: panelLoader
                anchors.fill: parent
                Component.onCompleted: setSource("ui/DellPanel.qml", {
                    service: Qt.binding(() => root.controller),
                    panelOpen: Qt.binding(() => root.interactionActive),
                    settings: Qt.binding(() => root.shared),
                    pluginService: Qt.binding(() => root.pluginService),
                    screenName: Qt.binding(() => root.parentScreen?.name ?? "")
                })
            }
        }
    }
    pillRightClickAction: () => {}

    // Smoothly damped rotor RPM + bounded 20 FPS timer when actively spinning, zero work at quiet idle or on battery.
    property real shownRpm: root.rpm > 0 ? root.rpm : 0
    Behavior on shownRpm { enabled: root.telemetryActive && root.motionOk; NumberAnimation { duration: 650; easing.type: Easing.OutCubic } }
    readonly property bool rotorSpinning: root.telemetryActive && root.motionOk && !root.onBattery && (root.rpm >= 1100 || (root.rpm > 0 && root.interactionActive)) && root.spinSign !== 0 && !Theme.wallpaperTransitionActive
    Timer {
        id: rotorTimer
        property double lastTickMs: 0
        interval: 50
        repeat: true
        running: root.rotorSpinning
        onRunningChanged: lastTickMs = Date.now()
        onTriggered: {
            var now = Date.now();
            var dt = Math.min(0.1, Math.max(0.008, (now - lastTickMs) / 1000));
            lastTickMs = now;
            var effRpm = root.shownRpm > 0 ? root.shownRpm : root.rpm;
            root.phase = ((root.phase + root.spinSign * effRpm / 250 * dt) % 12 + 12) % 12;
        }
    }
    // Shared chip tokens. The GPU chip reverses the token order, never the reading
    // direction, so letters and numbers stay readable in a mirrored chip.
    Component {
        id: rotorToken
        UI.BarGlyph {
            objectName: "rotorGlyph"
            name: "fan"
            size: root.textSize + Theme.spacingXS
            rotation: root.phase * 30
            color: root.rpm <= 0 ? root.animSurfaceVariantText : root.tintIcon ? root.tone(root.animAccent) : root.animAccent
            Behavior on color { enabled: root.motionOk; ColorAnimation { duration: 220 } }
            Accessible.ignored: true
        }
    }
    Component {
        id: labelToken
        Item {
            implicitWidth: root.icons ? chipIcon.width : chipName.implicitWidth
            implicitHeight: root.icons ? chipIcon.height : chipName.implicitHeight
            UI.BarGlyph {
                id: chipIcon
                visible: root.icons
                objectName: "chipLabelIcon"
                name: root.cpu ? "chip" : "card"
                size: root.textSize + Theme.spacingXS
                color: root.iconTone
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
    Component {
        id: rpmToken
        Item {
            implicitWidth: rpmNumber.implicitWidth
            implicitHeight: rpmNumber.implicitHeight
            StyledText {
                id: rpmNumber
                objectName: "rpmValue"
                text: root.rpmOk ? String(root.rpm) : "–"
                width: implicitWidth
                font.pixelSize: root.textSize
                font.features: ({tnum:1})
                color: root.textColor
                horizontalAlignment: Text.AlignLeft
                LayoutMirroring.enabled: false
            }
        }
    }
    Component {
        id: unitToken
        Item {
            implicitWidth: root.icons ? unitIcon.width : unitText.implicitWidth
            implicitHeight: root.icons ? unitIcon.height : unitText.implicitHeight
            UI.BarGlyph { id: unitIcon; visible: root.icons; objectName: "rpmUnitIcon"; name: "gauge"; size: root.textSize + Theme.spacingXS; color: root.iconTone }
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
    Component {
        id: usageToken
        Row {
            spacing: 3
            layoutDirection: root.mirrorIcons ? Qt.RightToLeft : Qt.LeftToRight
            UI.BarGlyph {
                visible: root.icons
                objectName: "usageIcon"
                name: root.cpu ? "chip" : "card"
                size: root.textSize + Theme.spacingXS
                color: root.iconTone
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
    Component {
        id: trendToken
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
            readonly property color lineColor: root.tintText ? root.tone(root.animAccent) : root.animAccent
            // Quiet reference baseline while collecting the first two samples so the pill never shows an empty gap.
            Rectangle {
                visible: trend.singlePoint
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 3
                height: 1.5
                radius: 1
                color: Theme.withAlpha(trend.lineColor, 0.35)
            }
            Shape {
                anchors.fill: parent
                visible: trend.path !== ""
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: "transparent"
                    strokeColor: trend.lineColor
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
                color: trend.lineColor
            }
        }
    }
    Component {
        id: tempToken
        Row {
            id: tempRow
            spacing: 3
            layoutDirection: root.mirrorIcons ? Qt.RightToLeft : Qt.LeftToRight
            UI.BarGlyph {
                id: tempIcon
                visible: root.icons
                objectName: "tempIcon"
                name: "thermo"
                size: root.textSize + Theme.spacingXS
                color: root.iconTone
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
    horizontalBarPill: Component {
      Item {
        id: pillHost
        implicitWidth: tokens.implicitWidth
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
        // Single shared FrameAnimation clock for separate-boxes mode (1 frame loop per pill instead of 5).
        property real boxLavaPhase: 0
        property real boxFirePhase: 0
        property real boxWindPhase: 0
        property real boxGustClock: 0
        readonly property real boxGust: root.windOn && (root.windStrength > 0.01 || root.surge > 0.01)
            ? Math.pow(Math.max(0, Math.sin(boxGustClock * 0.55) * Math.sin(boxGustClock * 0.24 + 0.9)), 3) * (0.35 + 0.45 * root.windStrength)
            : 0
        Timer {
            id: boxAmbientTimer
            property double lastTickMs: 0
            interval: 50
            repeat: true
            running: root.boxes && root.effectActive && pillHost.visible && !Theme.wallpaperTransitionActive
            onRunningChanged: lastTickMs = Date.now()
            onTriggered: {
                var now = Date.now();
                var dt = Math.min(0.1, Math.max(0.008, (now - lastTickMs) / 1000));
                lastTickMs = now;
                var h = Math.min(1, root.lavaStrength + root.surge * 0.4);
                var s = Math.min(1, root.windStrength + root.surge * 0.5);
                var g = Math.min(1, pillHost.boxGust + root.surge);
                pillHost.boxLavaPhase += dt * (0.65 + h * 0.55);
                pillHost.boxFirePhase += dt * (1.75 + h * 0.95 + root.surge * 0.5);
                pillHost.boxWindPhase += dt * (0.80 + s * 2.50 + g * 0.95);
                pillHost.boxGustClock += dt;
            }
        }
        UI.PillAmbient {
            z: 0
            anchors.centerIn: parent
            width: pillHost.hostPill ? pillHost.hostPill.width : pillHost.width + root.boxPadding * 2
            height: pillHost.hostPill ? pillHost.hostPill.height : root.widgetThickness
            visible: !root.boxes
            radius: pillHost.hostPill && typeof pillHost.hostPill.radius === "number"
                ? pillHost.hostPill.radius
                : BarMetrics.pillRadius(root.widgetThickness, BarMetrics.widgetStyle(root.barConfig))
            heat: (root.lavaOn || root.fireOn) ? root.lavaStrength : 0
            speed: root.windStrength
            rpm: Math.max(0, root.rpm)
            direction: root.windDirection
            wind: root.windOn
            lava: root.lavaOn
            fire: root.fireOn
            surge: root.surge
            intensity: root.tintText ? 0.50 : 0.68
            running: root.effectActive && !root.boxes
        }
        Row {
            id: tokens
            z: 1
            objectName: "chipTokens"
            spacing: root.boxes ? root.barSpacing : 6
            layoutDirection: Qt.LeftToRight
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
                    // When separator is "none", give adjacent data readings slightly more breathing room than rotor -> value.
                    readonly property real extraGap: (!root.boxes && root.opts.fanPillSeparator === "none" && index > 0 && tokens.isData(modelData) && tokens.isData(tokens.layout[index - 1])) ? 4 : 0
                    width: isDot ? dotText.implicitWidth : (groupBox.width + extraGap)
                    height: isDot ? dotText.implicitHeight : groupBox.height
                    anchors.verticalCenter: parent.verticalCenter
                    StyledText {
                        id: dotText
                        objectName: entry.isDot ? "chipDot" : ""
                        visible: entry.isDot
                        text: "·"
                        font.pixelSize: root.textSize
                        color: root.animSurfaceVariantText
                        anchors.centerIn: parent
                        LayoutMirroring.enabled: false
                    }
                    Rectangle {
                    id: groupBox
                    x: entry.extraGap
                    visible: !entry.isDot
                    readonly property bool isRpmGroup: !entry.isDot && (entry.modelData.tokens || []).indexOf("rpm") >= 0
                    readonly property real rpmGroupMinWidth: isRpmGroup && !root.boxes
                        ? rpmReserveRef.implicitWidth + (root.opts.fanPillShowUnit
                            ? (root.icons ? (root.textSize + Theme.spacingXS) : unitReserveRef.implicitWidth) + groupRow.spacing
                            : 0)
                        : 0
                    // Boxes are real bar pills: the host's own fill, radius and height, one per group.
                    height: entry.isDot ? 0 : root.boxes ? root.widgetThickness : groupRow.implicitHeight
                    width: entry.isDot ? 0 : Math.max(groupRow.implicitWidth, rpmGroupMinWidth) + (root.boxes ? root.boxPadding * 2 : 0)
                    radius: root.boxes ? BarMetrics.pillRadius(root.widgetThickness, BarMetrics.widgetStyle(root.barConfig)) : 0
                    color: root.boxes ? BarMetrics.widgetFill(root.barConfig) : "transparent"
                    Behavior on color { enabled: root.colorAnimOk && root.boxes; DC.DColorAnim {} }
                    UI.PillAmbient {
                        z: 0
                        anchors.fill: parent
                        visible: root.boxes
                        radius: groupBox.radius
                        externalClock: true
                        externalLavaPhase: pillHost.boxLavaPhase
                        externalFirePhase: pillHost.boxFirePhase
                        externalWindPhase: pillHost.boxWindPhase
                        externalGust: pillHost.boxGust
                        heat: (root.lavaOn || root.fireOn) ? root.lavaStrength : 0
                        speed: root.windStrength
                        rpm: Math.max(0, root.rpm)
                        direction: root.windDirection
                        wind: root.windOn
                        lava: root.lavaOn
                        fire: root.fireOn
                        surge: root.surge
                        intensity: root.tintText ? 0.50 : 0.68
                        running: root.effectActive && root.boxes
                    }
                    Row {
                        id: groupRow
                        z: 1
                        objectName: "chipGroup"
                        anchors.verticalCenter: parent.verticalCenter
                        x: (groupBox.isRpmGroup && !root.boxes)
                            ? (root.mirrorOrder ? 0 : Math.max(0, groupBox.width - width))
                            : (groupBox.width - width) / 2
                        spacing: root.icons ? 3 : Theme.spacingXS
                        layoutDirection: Qt.LeftToRight
                        Repeater {
                            model: entry.isDot ? [] : entry.modelData.tokens
                            delegate: Loader {
                                required property string modelData
                                anchors.verticalCenter: parent.verticalCenter
                                readonly property var token: {
                                    switch (modelData) {
                                    case "rotor": return rotorToken;
                                    case "label": return labelToken;
                                    case "rpm": return rpmToken;
                                    case "unit": return unitToken;
                                    case "trend": return trendToken;
                                    case "usage": return usageToken;
                                    default: return tempToken;
                                    }
                                }
                                sourceComponent: token
                            }
                        }
                    }
                    }
                }
            }
        }
        // Alert banner: slides over the full pill capsule with a tonal gradient, circular icon badge,
        // gentle rim pulse, and a smooth duration bar showing how long the notice stays up.
        Rectangle {
            id: banner
            objectName: "alertBanner"
            z: 10
            anchors.centerIn: parent
            readonly property real minBannerWidth: bannerRow.implicitWidth + Theme.spacingM * 2
            width: Math.max(minBannerWidth, pillHost.hostPill ? pillHost.hostPill.width : pillHost.width + root.boxPadding * 2)
            height: pillHost.hostPill ? pillHost.hostPill.height : root.widgetThickness
            radius: pillHost.hostPill && typeof pillHost.hostPill.radius === "number"
                ? pillHost.hostPill.radius
                : height / 2
            clip: true
            readonly property var info: root.alertInfo
            readonly property color tone: info ? root.alertTone(info.kind) : Theme.warning
            visible: opacity > 0.01
            opacity: info ? 1 : 0
            scale: info ? 1 : 0.94
            Behavior on opacity { enabled: root.motionOk; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            Behavior on scale { enabled: root.motionOk; NumberAnimation { duration: 300; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: Theme.blend(Theme.surfaceContainerHigh, banner.tone, Theme.isLightMode ? 0.24 : 0.34) }
                GradientStop { position: 0.55; color: Theme.blend(Theme.surfaceContainerHigh, banner.tone, Theme.isLightMode ? 0.16 : 0.24) }
                GradientStop { position: 1.0; color: Theme.blend(Theme.surfaceContainerHigh, banner.tone, Theme.isLightMode ? 0.28 : 0.40) }
            }
            border.width: 1.5
            border.color: Theme.withAlpha(banner.tone, 0.85)
            transform: Translate { y: banner.info ? 0 : 6; Behavior on y { enabled: root.motionOk; NumberAnimation { duration: 320; easing.type: Easing.OutBack; easing.overshoot: 1.5 } } }
            SequentialAnimation on border.color {
                running: banner.visible && root.motionOk
                loops: Animation.Infinite
                ColorAnimation { to: Theme.withAlpha(banner.tone, 0.32); duration: 750; easing.type: Easing.InOutSine }
                ColorAnimation { to: Theme.withAlpha(banner.tone, 0.92); duration: 750; easing.type: Easing.InOutSine }
            }
            // Subtle bottom countdown bar tracking alertTimer's 5.2s window.
            Rectangle {
                id: bannerProgress
                anchors.left: parent.left
                anchors.leftMargin: banner.radius * 0.55
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 1.5
                height: 2
                radius: 1
                property real progress: 1
                width: Math.max(0, (parent.width - banner.radius * 1.1) * progress)
                color: Theme.withAlpha(banner.tone, 0.82)
                visible: banner.info !== null && progress > 0.01
                NumberAnimation {
                    id: progressAnim
                    target: bannerProgress
                    property: "progress"
                    from: 1
                    to: 0
                    duration: alertTimer.interval
                    easing.type: Easing.Linear
                }
                Connections {
                    target: root
                    function onAlertInfoChanged() {
                        progressAnim.stop();
                        bannerProgress.progress = 1;
                        if (root.alertInfo && root.motionOk) progressAnim.restart();
                    }
                }
            }
            Row {
                id: bannerRow
                anchors.centerIn: parent
                spacing: 6
                Rectangle {
                    width: Math.max(18, root.textSize + 6)
                    height: width
                    radius: width / 2
                    color: Theme.withAlpha(banner.tone, Theme.isLightMode ? 0.22 : 0.24)
                    anchors.verticalCenter: parent.verticalCenter
                    UI.BarGlyph {
                        id: bannerGlyph
                        anchors.centerIn: parent
                        name: banner.info ? Presentation.eventGlyph(banner.info.kind) : "flame"
                        size: Math.max(11, root.textSize)
                        color: banner.tone
                        // A flame flickers; the others settle crisply.
                        SequentialAnimation on scale {
                            running: banner.visible && root.motionOk && banner.info && (banner.info.kind === "hot" || banner.info.kind === "limit")
                            loops: Animation.Infinite
                            NumberAnimation { to: 1.16; duration: 260; easing.type: Easing.InOutSine }
                            NumberAnimation { to: 0.92; duration: 220; easing.type: Easing.InOutSine }
                            NumberAnimation { to: 1.08; duration: 300; easing.type: Easing.InOutSine }
                        }
                    }
                }
                StyledText {
                    text: banner.info ? banner.info.text : ""
                    font.pixelSize: root.textSize
                    font.weight: Font.Bold
                    font.features: ({tnum: 1})
                    color: Theme.surfaceText
                    anchors.verticalCenter: parent.verticalCenter
                    LayoutMirroring.enabled: false
                }
            }
        }
        StateLayer {
                acceptedButtons: Qt.NoButton
                cursorShape: Qt.ArrowCursor
                stateColor: "transparent"
                enableRipple: false
                tooltipText: "Dell G15 " + root.deviceLabel + " fan\n" + (root.rpmOk ? root.rpm + " RPM" : "Fan speed unavailable") + " · " + (root.temperature >= 0 ? Presentation.tempText(root.rawTemperature, root.shared, true) : "Temperature unavailable") + "\nClick: open the Dell panel"
        }
      }
    }
    verticalBarPill: Component {
        Column {
            spacing: Theme.spacingXXS
            UI.BarGlyph {
                name: "fan"
                size: root.textSize + Theme.spacingXS
                rotation: root.phase * 30
                color: root.rpm <= 0 ? root.animSurfaceVariantText : root.tintIcon ? root.tone(root.animAccent) : root.animAccent
                Behavior on color { enabled: root.motionOk; ColorAnimation { duration: 220 } }
                anchors.horizontalCenter: parent.horizontalCenter
                Accessible.ignored: true
            }
            StyledText {
                id: verticalNumber
                objectName: "rpmValue"
                text: root.rpmOk ? String(root.rpm) : "–"
                font.pixelSize: root.textSize
                width: verticalReserve.implicitWidth
                horizontalAlignment: Text.AlignHCenter
                font.features: ({tnum:1})
                color: root.textColor
                anchors.horizontalCenter: parent.horizontalCenter
            }
            StyledText {
                visible: root.opts.fanPillTemperature
                text: Presentation.tempText(root.rawTemperature, root.shared, false)
                font.pixelSize: Math.max(9, root.textSize - 1)
                font.features: ({tnum:1})
                color: root.textColor
                anchors.horizontalCenter: parent.horizontalCenter
            }
            StyledText { id:verticalReserve;visible:false;text:"88888";font:verticalNumber.font }
        }
    }
}
