import QtQuick
import QtQuick.Window
import qs.Common
import qs.Services
import qs.DCommon.Widgets
import qs.DCommon.Common as DC
import qs.Modules.Plugins
import "Presentation.js" as Presentation
import "ui" as DellUI

DesktopPluginComponent {
    id: root
    // What this desktop widget shows: the fan card (default), the 30-minute history, a mode switcher or power draw.
    readonly property string kind: ["history", "modes", "power"].indexOf(pluginData.kind) >= 0 ? pluginData.kind : "fan"
    readonly property bool fanCard: kind === "fan"
    readonly property string sensor: pluginData.sensor === "both" ? "both" : pluginData.sensor === "gpu" ? "gpu" : "cpu"
    readonly property bool combined: fanCard && sensor === "both"
    property real defaultWidth: kind === "history" ? 380 : kind === "modes" ? 300 : kind === "power" ? 320 : combined ? 540 : 320
    property real defaultHeight: kind === "history" ? 190 : kind === "modes" ? 150 : kind === "power" ? 140 : combined ? 156 : 144
    minWidth: kind === "history" ? 260 : kind === "modes" ? 260 : combined ? 260 : 180
    minHeight: kind === "history" ? 140 : kind === "modes" ? 140 : kind === "power" ? 120
        : combined ? Math.max(120, combinedBody.implicitHeight) : Math.max(100, instrument.implicitHeight)
    width: widgetWidth
    height: Math.max(widgetHeight, minHeight)
    property var controller: PluginService.pluginDaemonInstances.awccControls ?? null
    property var leasedController: null
    readonly property var globalSettings: SettingsData.pluginSettings.awccControls ?? ({})
    readonly property var mergedSettings: Object.assign({}, globalSettings, pluginData)
    readonly property var appearance: Presentation.options(mergedSettings, DC.Style.densityLevel < 0)
    readonly property var cpuRpm: controller?.sensorNumber("cpu_rpm") ?? null
    readonly property var cpuTemp: controller?.sensorNumber("cpu_temp") ?? null
    readonly property var gpuRpm: controller?.sensorNumber("gpu_rpm") ?? null
    readonly property var gpuTemp: controller?.sensorNumber("gpu_temp") ?? null
    readonly property var cpuMaxRpm: controller?.sensorNumber("cpu_max_rpm") ?? null
    readonly property var gpuMaxRpm: controller?.sensorNumber("gpu_max_rpm") ?? null
    readonly property var rpm: sensor === "gpu" ? gpuRpm : cpuRpm
    readonly property var temperature: sensor === "gpu" ? gpuTemp : cpuTemp
    readonly property real wallC: (typeof controller?.metricNumber === "function" ? controller.metricNumber("tcc_target_c") : null) ?? 85
    readonly property bool gpuSleeping: controller?.gpuAsleep ?? false
    readonly property string accentRole: appearance.desktopFanAccent
    readonly property color rawPrimaryBox: Theme.currentThemeData?.primaryContainer ?? Theme.primaryContainer
    readonly property color containerColor: accentRole === "secondary" ? Theme.secondaryContainer
        : accentRole === "tertiary" ? Theme.tertiaryContainer : rawPrimaryBox
    readonly property color contentColor: accentRole === "secondary" ? Theme.onSecondaryContainer
        : accentRole === "tertiary" ? Theme.onTertiaryContainer : (Theme.currentThemeData?.onPrimaryContainer ?? Theme.onPrimaryContainer)
    readonly property bool showTemperature: appearance.desktopShowTemperature
    readonly property bool telemetryActive: visible && !lockScreen
    // Fans spin only while someone can see them: not when a window covers the desktop on this screen.
    readonly property string hostScreenName: root.Window.window?.screen?.name ?? ""
    readonly property bool desktopOccluded: typeof CompositorService !== "undefined" && CompositorService
        && typeof CompositorService.filterCurrentWorkspace === "function" && Array.isArray(CompositorService.sortedToplevels)
        ? CompositorService.filterCurrentWorkspace(CompositorService.sortedToplevels, hostScreenName).length > 0 : false
    readonly property bool spinOk: appearance.fanAnimation && telemetryActive && !desktopOccluded
    readonly property bool colorAnimOk: telemetryActive && !DC.Style.reduceMotion && DC.Style.currentAnimationSpeed !== DC.Style.AnimationSpeed.None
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

    Connections {
        target: root.controller
        ignoreUnknownSignals: true
        function onSnapshotChanged() {
            if (!root.telemetryActive) return;
            if (root.combined) { root.recordSensor("cpu"); root.recordSensor("gpu"); }
            else root.recordSensor(root.sensor);
        }
    }

    function usageChipFor(dev) {
        if (!controller || typeof controller.metricNumber !== "function") return "";
        if (dev === "gpu" && gpuSleeping) return "Asleep";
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
    DellUI.AwccInstrument {
        id: instrument
        objectName: "desktopInstrument"
        anchors.fill: parent
        visible: root.fanCard && !root.combined
        miniature: true
        sensor: root.sensor === "gpu" ? "gpu" : "cpu"
        mirrored: Presentation.fanMirrored(root.mergedSettings, root.sensor === "gpu" ? "gpu" : "cpu")
        rpm: root.rpm
        maxRpm: root.sensor === "gpu" ? root.gpuMaxRpm : root.cpuMaxRpm
        temperature: root.temperature
        mainReading: root.mainReading
        showTemperature: root.showTemperature
        temperatureUnit: root.appearance.temperatureUnit
        typeEmphasis: root.appearance.typeEmphasis
        accentRole: root.accentRole
        backgroundOpacity: root.bgOpacity
        motionEnabled: root.spinOk
        showDialArc: true
        showUsageChip: root.appearance.desktopShowChip
        usageLabel: root.usageChipFor(sensor)
        showTrend: root.appearance.desktopShowTrend
        trend: root.histories[sensor] ?? []
        asleep: sensor === "gpu" && root.gpuSleeping
    }

    // ---- Combined CPU + GPU dual desktop card ----
    Item {
        id: combinedBody
        objectName: "combinedDesktopCard"
        anchors.fill: parent
        visible: root.combined
        readonly property bool vertical: width < 380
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
            opacity: root.bgOpacity
            color: "transparent"
            radius: DC.Style.cornerRadiusXL
            border.width: 1
            border.color: Theme.withAlpha(root.contentColor, 0.14)
            Behavior on border.color { enabled: root.colorAnimOk; DC.DColorAnim {} }
        }
        DellUI.AwccInstrument {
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
            maxRpm: root.cpuMaxRpm
            temperature: root.cpuTemp
            mainReading: root.mainReading
            showTemperature: root.showTemperature
            temperatureUnit: root.appearance.temperatureUnit
            typeEmphasis: root.appearance.typeEmphasis
            accentRole: root.accentRole
            motionEnabled: root.spinOk
            showDialArc: true
            showUsageChip: root.appearance.desktopShowChip
            usageLabel: root.usageChipFor("cpu")
            chipEdgeInset: combinedModePill.visible ? combinedModePill.width / 2 + Theme.spacingS : 0
            flatRightEdge: !combinedBody.vertical
            flatBottomEdge: combinedBody.vertical
            showTrend: root.appearance.desktopShowTrend
            trend: root.histories.cpu ?? []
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
        DellUI.AwccInstrument {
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
            maxRpm: root.gpuMaxRpm
            temperature: root.gpuTemp
            mainReading: root.mainReading
            showTemperature: root.showTemperature
            temperatureUnit: root.appearance.temperatureUnit
            typeEmphasis: root.appearance.typeEmphasis
            accentRole: root.accentRole
            motionEnabled: root.spinOk
            showDialArc: true
            showUsageChip: root.appearance.desktopShowChip
            usageLabel: root.usageChipFor("gpu")
            chipEdgeInset: combinedModePill.visible ? combinedModePill.width / 2 + Theme.spacingS : 0
            flatLeftEdge: !combinedBody.vertical
            flatTopEdge: combinedBody.vertical
            showTrend: root.appearance.desktopShowTrend
            trend: root.histories.gpu ?? []
            asleep: root.gpuSleeping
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

    // ---- History, mode switcher and power cards: one main thing each, on the same card background ----
    Rectangle {
        objectName: "desktopCardBackground"
        visible: !root.fanCard
        anchors.fill: parent
        radius: DC.Style.cornerRadiusXL
        color: Theme.withAlpha(root.containerColor, root.bgOpacity)
        border.width: 1
        border.color: Theme.withAlpha(root.contentColor, 0.14 * root.bgOpacity)
    }
    DellUI.DesktopHistory {
        objectName: "desktopHistory"
        anchors.fill: parent
        visible: root.kind === "history"
        history: root.controller?.history ?? []
        metric: root.mainReading
        settings: root.mergedSettings
        contentColor: root.contentColor
        now: root.controller?.now ?? Date.now()
    }
    DellUI.DesktopModes {
        objectName: "desktopModes"
        anchors.fill: parent
        visible: root.kind === "modes"
        controller: root.controller
        contentColor: root.contentColor
    }
    DellUI.DesktopPower {
        objectName: "desktopPower"
        anchors.fill: parent
        visible: root.kind === "power"
        controller: root.controller
        contentColor: root.contentColor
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
        if (appearance.desktopClickAction === "panel" && kind !== "modes") lines.push("Click to open AWCC Controls");
        return lines.join("\n");
    }

    StateLayer {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        cursorShape: root.appearance.desktopClickAction === "panel" && root.kind !== "modes" ? Qt.PointingHandCursor : Qt.ArrowCursor
        stateColor: "transparent"
        enableRipple: false
        Accessible.description: root.tooltipDetails
    }
    MouseArea {
        anchors.fill: parent
        // The mode switcher takes its own clicks.
        enabled: root.appearance.desktopClickAction === "panel" && root.kind !== "modes"
        acceptedButtons: Qt.LeftButton
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: {
            if (typeof BarWidgetService !== "undefined" && BarWidgetService && typeof BarWidgetService.triggerWidgetPopout === "function")
                BarWidgetService.triggerWidgetPopout("awccControls");
        }
    }
}
