import QtQuick
import qs.Common
import qs.Services
import qs.DCommon.Widgets
import qs.DCommon.Common as DC
import qs.Modules.Plugins
import "Presentation.js" as Presentation
import "ui" as DellUI

DesktopPluginComponent {
    id: root
    readonly property string sensor: pluginData.sensor === "both" ? "both" : pluginData.sensor === "gpu" ? "gpu" : "cpu"
    readonly property bool combined: sensor === "both"
    property real defaultWidth: combined ? 540 : 320
    property real defaultHeight: combined ? 156 : 144
    minWidth: combined ? 260 : 180
    minHeight: combined ? Math.max(120, combinedBody.implicitHeight) : Math.max(100, instrument.implicitHeight)
    width: widgetWidth
    height: Math.max(widgetHeight, minHeight)
    property var controller: PluginService.pluginDaemonInstances.dellG15 ?? null
    property var leasedController: null
    readonly property var globalSettings: SettingsData.pluginSettings.dellG15 ?? ({})
    readonly property var mergedSettings: Object.assign({}, globalSettings, pluginData)
    readonly property var appearance: Presentation.options(mergedSettings, DC.Style.densityLevel < 0)
    readonly property var cpuRpm: controller?.sensorNumber("cpu_rpm") ?? null
    readonly property var cpuTemp: controller?.sensorNumber("cpu_temp") ?? null
    readonly property var gpuRpm: controller?.sensorNumber("gpu_rpm") ?? null
    readonly property var gpuTemp: controller?.sensorNumber("gpu_temp") ?? null
    readonly property var rpm: sensor === "gpu" ? gpuRpm : cpuRpm
    readonly property var temperature: sensor === "gpu" ? gpuTemp : cpuTemp
    readonly property real wallC: (typeof controller?.metricNumber === "function" ? controller.metricNumber("tcc_target_c") : null) ?? 85
    readonly property bool telemetryFresh: !!(controller?.healthy && !(controller?.telemetryStale ?? true))
    readonly property bool gpuSleeping: telemetryFresh && controller?.snapshot?.gpu_suspended === true
    readonly property string accentRole: appearance.desktopFanAccent
    readonly property color rawPrimaryBox: Theme.currentThemeData?.primaryContainer ?? Theme.primaryContainer
    readonly property color containerColor: accentRole === "secondary" ? Theme.secondaryContainer
        : accentRole === "tertiary" ? Theme.tertiaryContainer : rawPrimaryBox
    readonly property color contentColor: accentRole === "secondary" ? Theme.onSecondaryContainer
        : accentRole === "tertiary" ? Theme.onTertiaryContainer : (Theme.currentThemeData?.onPrimaryContainer ?? Theme.onPrimaryContainer)
    readonly property color accent: accentRole === "tertiary" ? Theme.tertiary : accentRole === "secondary" ? Theme.secondary : Theme.primary
    readonly property bool showTemperature: appearance.desktopShowTemperature
    readonly property bool onBattery: typeof BatteryService !== "undefined" && BatteryService && BatteryService.batteryAvailable === true && BatteryService.isPluggedIn === false
    readonly property string hostScreenName: root.Window.window?.screen?.name ?? ""
    readonly property bool desktopOccluded: typeof CompositorService !== "undefined" && CompositorService && typeof CompositorService.filterCurrentWorkspace === "function" && Array.isArray(CompositorService.sortedToplevels) ? CompositorService.filterCurrentWorkspace(CompositorService.sortedToplevels, hostScreenName).length > 0 : false
    readonly property string motionPreference: Presentation.desktopMotion(appearance, isInstance ? pluginData.motionMode : null)
    readonly property bool motionOk: motionPreference !== "reduced" && !DC.Style.reduceMotion && !onBattery && !desktopOccluded
    readonly property bool colorAnimOk: motionOk && telemetryActive && DC.Style.currentAnimationSpeed !== DC.Style.AnimationSpeed.None
    readonly property bool telemetryActive: visible && !lockScreen
    readonly property string desktopEffect: Presentation.resolvedDesktopEffect(mergedSettings)
    readonly property bool windOn: Presentation.effectHasWind(desktopEffect)
    readonly property bool lavaOn: Presentation.effectHasLava(desktopEffect)
    readonly property bool fireOn: Presentation.effectHasFire(desktopEffect)
    readonly property real bgOpacity: appearance.desktopBackgroundOpacity / 100
    readonly property real pad: Math.min(Theme.spacingM, width * 0.05)

    // Live trend history per sensor; collects only while visible and unlocked (zero extra polling).
    property var histories: ({cpu: [], gpu: []})
    readonly property string mainReading: appearance.desktopMainReading
    onMainReadingChanged: histories = ({cpu: [], gpu: []})
    function recordSensor(dev) {
        var val = mainReading === "temperature"
            ? (dev === "gpu" ? gpuTemp : cpuTemp)
            : (dev === "gpu" ? gpuRpm : cpuRpm);
        if (typeof val !== "number" || !isFinite(val)) return;
        var arr = (histories[dev] || []).concat([val]);
        if (arr.length > 40) arr = arr.slice(arr.length - 40);
        var copy = Object.assign({}, histories); copy[dev] = arr; histories = copy;
    }

    // Transient alert pulse & ambient surge when a thermal alert hits this widget's sensor.
    property real cpuSurge: 0
    property real gpuSurge: 0
    property color cpuAlertTone: Theme.warning
    property color gpuAlertTone: Theme.warning
    Behavior on cpuSurge { enabled: root.motionOk; NumberAnimation { duration: 650; easing.type: Easing.InOutSine } }
    Behavior on gpuSurge { enabled: root.motionOk; NumberAnimation { duration: 650; easing.type: Easing.InOutSine } }
    Timer { id: cpuSurgeTimer; interval: 4200; onTriggered: root.cpuSurge = 0 }
    Timer { id: gpuSurgeTimer; interval: 4200; onTriggered: root.gpuSurge = 0 }
    Connections {
        target: root.controller
        ignoreUnknownSignals: true
        function onSnapshotChanged() {
            if (!root.telemetryActive) return;
            if (root.combined) { root.recordSensor("cpu"); root.recordSensor("gpu"); }
            else root.recordSensor(root.sensor);
        }
        function onThermalAlert(info) {
            if (!info || !root.telemetryActive) return;
            var tone = info.kind === "limit" ? Theme.error : info.kind === "cooled" ? Theme.tertiary : Theme.warning;
            var hot = info.kind === "hot" || info.kind === "limit" || info.kind === "fan";
            if (info.device === "cpu" && (root.combined || root.sensor === "cpu")) {
                root.cpuAlertTone = tone;
                root.cpuSurge = hot ? 1 : 0.45;
                cpuSurgeTimer.restart();
            } else if (info.device === "gpu" && (root.combined || root.sensor === "gpu")) {
                root.gpuAlertTone = tone;
                root.gpuSurge = hot ? 1 : 0.45;
                gpuSurgeTimer.restart();
            }
        }
    }

    function usageChipFor(dev) {
        if (!controller || typeof controller.metricNumber !== "function") return "";
        if (dev === "gpu" && gpuSleeping) return "Sleep";
        var parts = [];
        var pct = controller.metricNumber(dev === "gpu" ? "gpu_utilization_pct" : "cpu_utilization_pct");
        if (typeof pct === "number" && isFinite(pct) && pct >= 0) parts.push(Math.round(Math.min(100, pct)) + "%");
        var watts = controller.metricNumber(dev === "gpu" ? "gpu_power_w" : "cpu_power_w");
        if (typeof watts === "number" && isFinite(watts) && watts >= 0) parts.push(Math.round(watts) + " W");
        return parts.join(" · ");
    }

    Accessible.name: combined
        ? ("CPU and GPU fans: CPU " + (cpuRpm === null ? "unavailable" : cpuRpm + " RPM") + ", GPU " + (gpuRpm === null ? "unavailable" : gpuRpm + " RPM"))
        : ((sensor === "gpu" ? "GPU" : "CPU") + " fan: " + (rpm === null ? "unavailable" : rpm + " RPM"))

    function syncTelemetry() {
        var next = telemetryActive ? controller : null;
        if (leasedController === next) return;
        if (leasedController) leasedController.telemetrySubscribers--;
        leasedController = next;
        if (next) next.telemetrySubscribers++;
    }
    onControllerChanged: syncTelemetry()
    onTelemetryActiveChanged: syncTelemetry()
    Component.onCompleted: syncTelemetry()
    Component.onDestruction: { if (leasedController) leasedController.telemetrySubscribers--; }

    // ---- Single-sensor desktop card (CPU or GPU) ----
    DellUI.DellInstrument {
        id: instrument
        objectName: "desktopInstrument"
        anchors.fill: parent
        visible: !root.combined
        miniature: true
        sensor: root.sensor === "gpu" ? "gpu" : "cpu"
        mirrored: Presentation.fanMirrored(root.mergedSettings, root.sensor === "gpu" ? "gpu" : "cpu")
        rpm: root.rpm
        temperature: root.temperature
        mainReading: root.mainReading
        showTemperature: root.showTemperature
        temperatureUnit: root.appearance.temperatureUnit
        typeEmphasis: root.appearance.typeEmphasis
        accentRole: root.accentRole
        backgroundOpacity: root.bgOpacity
        motionEnabled: root.motionOk && root.telemetryActive
        showDialArc: true
        showUsageChip: root.appearance.desktopShowChip
        usageLabel: root.usageChipFor(sensor)
        showTrend: root.appearance.desktopShowTrend
        trend: root.histories[sensor] ?? []
        ambientWind: root.windOn
        ambientLava: root.lavaOn
        ambientFire: root.fireOn
        windStrength: Presentation.effectiveWindLevel(root.mergedSettings, root.rpm)
        lavaStrength: Presentation.effectiveLavaLevel(root.mergedSettings, root.temperature, root.wallC)
        ambientSurge: root.sensor === "gpu" ? root.gpuSurge : root.cpuSurge
        ambientIntensity: 0.78
        thermalFactor: root.appearance.desktopThermalTint ? Presentation.signalFactor(root.temperature, root.wallC, root.rpm) : 0
        alertPulse: root.sensor === "gpu" ? root.gpuSurge : root.cpuSurge
        alertToneColor: root.sensor === "gpu" ? root.gpuAlertTone : root.cpuAlertTone
    }

    // ---- Combined CPU + GPU dual desktop card ----
    Item {
        id: combinedBody
        objectName: "combinedDesktopCard"
        anchors.fill: parent
        visible: root.combined
        readonly property bool vertical: width < 380
        readonly property real combinedThermal: root.appearance.desktopThermalTint
            ? Math.max(Presentation.signalFactor(root.cpuTemp, root.wallC, root.cpuRpm),
                       Presentation.signalFactor(root.gpuTemp, root.wallC, root.gpuRpm))
            : 0
        readonly property real combinedPulse: Math.max(root.cpuSurge, root.gpuSurge)
        readonly property string modeLabel: root.controller?.displayIdentity?.mode ?? ""
        implicitHeight: vertical ? (cpuHalf.implicitHeight + gpuHalf.implicitHeight + 1) : Math.max(120, Math.max(cpuHalf.implicitHeight, gpuHalf.implicitHeight))

        Rectangle {
            objectName: "combinedBackground"
            anchors.fill: parent
            color: root.containerColor
            Behavior on color { enabled: root.colorAnimOk; DC.DColorAnim {} }
            opacity: root.bgOpacity
            radius: DC.Style.cornerRadiusXL
        }
        Rectangle {
            anchors.fill: parent
            visible: opacity > 0.01
            opacity: Math.max(root.bgOpacity, combinedBody.combinedPulse * 0.85)
            color: "transparent"
            radius: DC.Style.cornerRadiusXL
            border.width: combinedBody.combinedPulse > 0.02 ? 1.5 : 1
            border.color: combinedBody.combinedPulse > 0.02
                ? Theme.withAlpha(root.cpuSurge >= root.gpuSurge ? root.cpuAlertTone : root.gpuAlertTone, 0.30 + 0.50 * combinedBody.combinedPulse)
                : combinedBody.combinedThermal > 0.01
                    ? Theme.withAlpha(combinedBody.combinedThermal < 0.5 ? Theme.warning : Theme.error, 0.22 + 0.35 * combinedBody.combinedThermal)
                    : Theme.withAlpha(root.contentColor, 0.14)
            Behavior on border.color { enabled: root.colorAnimOk; DC.DColorAnim {} }
        }
        DellUI.DellInstrument {
            id: cpuHalf
            objectName: "cpuDesktopInstrument"
            x: 0
            y: 0
            width: combinedBody.vertical ? parent.width : (parent.width - 1) / 2
            height: combinedBody.vertical ? (parent.height - 1) / 2 : parent.height
            miniature: true
            sensor: "cpu"
            mirrored: Presentation.fanMirrored(root.mergedSettings, "cpu")
            showBackground: false
            effectiveBackgroundOpacity: root.bgOpacity
            topInset: combinedModePill.visible ? combinedModePill.y + combinedModePill.height : 0
            rpm: root.cpuRpm
            temperature: root.cpuTemp
            mainReading: root.mainReading
            showTemperature: root.showTemperature
            temperatureUnit: root.appearance.temperatureUnit
            typeEmphasis: root.appearance.typeEmphasis
            accentRole: root.accentRole
            motionEnabled: root.motionOk && root.telemetryActive
            showDialArc: true
            showUsageChip: root.appearance.desktopShowChip
            usageLabel: root.usageChipFor("cpu")
            chipEdgeInset: combinedModePill.visible ? combinedModePill.width / 2 + Theme.spacingS : 0
            flatRightEdge: !combinedBody.vertical
            flatBottomEdge: combinedBody.vertical
            showTrend: root.appearance.desktopShowTrend
            trend: root.histories.cpu ?? []
            ambientWind: root.windOn
            ambientLava: root.lavaOn
            ambientFire: root.fireOn
            windStrength: Presentation.effectiveWindLevel(root.mergedSettings, root.cpuRpm)
            lavaStrength: Presentation.effectiveLavaLevel(root.mergedSettings, root.cpuTemp, root.wallC)
            ambientSurge: root.cpuSurge
            ambientIntensity: 0.72
            thermalFactor: root.appearance.desktopThermalTint ? Presentation.signalFactor(root.cpuTemp, root.wallC, root.cpuRpm) : 0
            alertPulse: root.cpuSurge
            alertToneColor: root.cpuAlertTone
        }
        Rectangle {
            visible: opacity > 0.01
            opacity: root.bgOpacity
            x: combinedBody.vertical ? Theme.spacingM : cpuHalf.width
            y: combinedBody.vertical ? cpuHalf.height : (combinedModePill.visible ? combinedModePill.y + combinedModePill.height + Theme.spacingXS : Theme.spacingM)
            width: combinedBody.vertical ? parent.width - Theme.spacingM * 2 : 1
            height: combinedBody.vertical ? 1 : parent.height - y - Theme.spacingM
            color: Theme.withAlpha(root.contentColor, 0.16)
            Behavior on color { enabled: root.colorAnimOk; DC.DColorAnim {} }
        }
        DellUI.DellInstrument {
            id: gpuHalf
            objectName: "gpuDesktopInstrument"
            x: combinedBody.vertical ? 0 : cpuHalf.width + 1
            y: combinedBody.vertical ? cpuHalf.height + 1 : 0
            width: combinedBody.vertical ? parent.width : parent.width - cpuHalf.width - 1
            height: combinedBody.vertical ? parent.height - cpuHalf.height - 1 : parent.height
            miniature: true
            sensor: "gpu"
            mirrored: Presentation.fanMirrored(root.mergedSettings, "gpu")
            showBackground: false
            effectiveBackgroundOpacity: root.bgOpacity
            topInset: combinedModePill.visible ? combinedModePill.y + combinedModePill.height : 0
            rpm: root.gpuRpm
            temperature: root.gpuTemp
            mainReading: root.mainReading
            showTemperature: root.showTemperature
            temperatureUnit: root.appearance.temperatureUnit
            typeEmphasis: root.appearance.typeEmphasis
            accentRole: root.accentRole
            motionEnabled: root.motionOk && root.telemetryActive
            showDialArc: true
            showUsageChip: root.appearance.desktopShowChip
            usageLabel: root.usageChipFor("gpu")
            chipEdgeInset: combinedModePill.visible ? combinedModePill.width / 2 + Theme.spacingS : 0
            flatLeftEdge: !combinedBody.vertical
            flatTopEdge: combinedBody.vertical
            showTrend: root.appearance.desktopShowTrend
            trend: root.histories.gpu ?? []
            ambientWind: root.windOn
            ambientLava: root.lavaOn
            ambientFire: root.fireOn
            windStrength: Presentation.effectiveWindLevel(root.mergedSettings, root.gpuRpm)
            lavaStrength: Presentation.effectiveLavaLevel(root.mergedSettings, root.gpuTemp, root.wallC)
            ambientSurge: root.gpuSurge
            ambientIntensity: 0.72
            thermalFactor: root.appearance.desktopThermalTint ? Presentation.signalFactor(root.gpuTemp, root.wallC, root.gpuRpm) : 0
            alertPulse: root.gpuSurge
            alertToneColor: root.gpuAlertTone
        }
        // Subtle confirmed thermal mode badge centered above the two halves with full clearance.
        Rectangle {
            id: combinedModePill
            objectName: "combinedModePill"
            visible: !combinedBody.vertical && combinedBody.modeLabel !== "" && combinedBody.width >= 440
            anchors.horizontalCenter: parent.horizontalCenter
            y: Theme.spacingXS
            implicitWidth: combinedModeText.implicitWidth + Theme.spacingS * 2
            implicitHeight: combinedModeText.implicitHeight + 4
            width: implicitWidth
            height: implicitHeight
            radius: height / 2
            color: root.bgOpacity < 0.5 ? root.containerColor : Theme.blend(root.containerColor, root.contentColor, 0.14)
            Behavior on color { enabled: root.colorAnimOk; DC.DColorAnim {} }
            opacity: root.bgOpacity < 0.5 ? 0.9 : 1
            StyledText {
                id: combinedModeText
                anchors.centerIn: parent
                text: combinedBody.modeLabel
                font.pixelSize: Theme.fontSizeXSmall
                font.weight: Font.Bold
                color: root.contentColor
                Behavior on color { enabled: root.colorAnimOk; DC.DColorAnim {} }
            }
        }
    }

    readonly property string tooltipDetails: {
        var lines = [];
        var mode = controller?.displayIdentity?.mode;
        var turbo = controller?.displayIdentity?.turbo;
        if (mode) lines.push(mode + (turbo ? " · Turbo " + turbo : ""));
        if (combined) {
            lines.push("CPU: " + (cpuRpm === null ? "–" : Math.round(cpuRpm) + " RPM") + " · " + Presentation.tempText(cpuTemp, mergedSettings, true) + (usageChipFor("cpu") ? " · " + usageChipFor("cpu") : ""));
            lines.push("GPU: " + (gpuRpm === null ? "–" : Math.round(gpuRpm) + " RPM") + " · " + Presentation.tempText(gpuTemp, mergedSettings, true) + (usageChipFor("gpu") ? " · " + usageChipFor("gpu") : ""));
        } else {
            var label = sensor === "gpu" ? "GPU" : "CPU";
            lines.push(label + ": " + (rpm === null ? "–" : Math.round(rpm) + " RPM") + " · " + Presentation.tempText(temperature, mergedSettings, true) + (usageChipFor(sensor) ? " · " + usageChipFor(sensor) : ""));
        }
        lines.push("Temp wall: " + Presentation.tempText(wallC, mergedSettings, true));
        if (appearance.desktopClickAction === "panel") lines.push("Click to open Dell controls");
        return lines.join("\n");
    }

    StateLayer {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        cursorShape: root.appearance.desktopClickAction === "panel" ? Qt.PointingHandCursor : Qt.ArrowCursor
        stateColor: "transparent"
        enableRipple: false
        tooltipText: root.tooltipDetails
    }
    MouseArea {
        anchors.fill: parent
        enabled: root.appearance.desktopClickAction === "panel"
        acceptedButtons: Qt.LeftButton
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: {
            if (typeof BarWidgetService !== "undefined" && BarWidgetService && typeof BarWidgetService.triggerWidgetPopout === "function")
                BarWidgetService.triggerWidgetPopout("dellG15");
        }
    }
}
