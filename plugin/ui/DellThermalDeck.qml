import QtQuick
import QtQuick.Window
import qs.Common
import qs.DCommon.Common as DC
import qs.DCommon.Widgets
import "../Presentation.js" as Presentation
import "." as Local

Rectangle {
    id: root
    required property var service
    property var settings: ({})
    property string selectedSensor: "cpu"
    property bool paused: false
    property var histories: ({cpu: [], gpu: []})
    readonly property string activeMainReading: options.mainReading
    onActiveMainReadingChanged: histories = ({cpu: [], gpu: []})
    readonly property real mainValue: (options.mainReading === "rpm" ? service?.sensorNumber(selectedSensor + "_rpm") : service?.sensorNumber(selectedSensor + "_temp")) ?? NaN
    function record(sensor) {
        var value = options.mainReading === "rpm" ? service?.sensorNumber(sensor + "_rpm") : service?.sensorNumber(sensor + "_temp");
        if (typeof value !== "number" || !isFinite(value)) return;
        var next = histories[sensor].concat([value]);
        if (next.length > 60) next = next.slice(next.length - 60);
        var copy = Object.assign({}, histories); copy[sensor] = next; histories = copy;
    }
    Connections {
        target: root.service
        function onSnapshotChanged() { root.record("cpu"); root.record("gpu"); }
    }
    onMainValueChanged: { if (histories[selectedSensor].length === 0) record(selectedSensor); }
    readonly property var options: Presentation.options(settings, DC.Style.densityLevel < 0)
    readonly property bool gpu: selectedSensor === "gpu"
    // The popout keeps its content alive while hidden, so motion follows the window.
    readonly property bool onScreen: root.Window.window?.visible ?? true
    readonly property bool motionOk: onScreen && !paused && options.motionMode !== "reduced" && !DC.Style.reduceMotion
        && DC.Style.currentAnimationSpeed !== DC.Style.AnimationSpeed.None
    readonly property real pad: Theme.spacingXS
    readonly property color accentContainer: instrument.containerColor
    readonly property color accentText: instrument.contentColor
    readonly property var spatial: DC.Style.springPreset("defaultSpatial", DC.Style.expressiveDurations.expressiveDefaultSpatial)
    readonly property bool telemetryFresh: !!(root.service?.healthy && !(root.service?.telemetryStale ?? true))
    readonly property bool gpuSleeping: telemetryFresh && root.service?.snapshot?.gpu_suspended === true
    readonly property real wallC: root.service?.metricNumber("tcc_target_c") ?? 85
    readonly property var selectedTemp: root.service?.sensorNumber(selectedSensor + "_temp") ?? null
    readonly property var selectedRpm: root.service?.sensorNumber(selectedSensor + "_rpm") ?? null
    readonly property bool deckWindOn: options.panelAmbient && Presentation.effectHasWind(options.fanPillEffect)
    readonly property bool deckLavaOn: options.panelAmbient && Presentation.effectHasLava(options.fanPillEffect)
    readonly property bool deckFireOn: options.panelAmbient && Presentation.effectHasFire(options.fanPillEffect)
    readonly property var cpuPowerVal: root.service?.metricNumber("cpu_power_w") ?? null
    readonly property var powerLimitVal: root.service?.metricNumber("power_limit_w") ?? null
    readonly property string cpuPowerText: {
        if (cpuPowerVal === null) return "Unavailable";
        var drawn = Presentation.numberLabel(cpuPowerVal, cpuPowerVal === 0 ? 0 : 1);
        if (powerLimitVal === null) return drawn + " W";
        return drawn + " / " + (powerLimitVal >= 115 ? "Auto" : Math.round(powerLimitVal) + " W");
    }
    readonly property var gpuPowerVal: root.service?.metricNumber("gpu_power_w") ?? null
    readonly property string gpuPowerText: {
        if (gpuSleeping) return "Sleeping";
        if (gpuPowerVal === null) return "Unavailable";
        var pstate = root.service?.snapshot?.gpu_pstate;
        return Presentation.numberLabel(gpuPowerVal, gpuPowerVal === 0 ? 0 : 1) + " W" + (pstate ? " · " + pstate : "");
    }
    readonly property var vramUsedVal: root.service?.metricNumber("gpu_vram_used_mb") ?? null
    readonly property var vramTotalVal: root.service?.metricNumber("gpu_vram_total_mb") ?? null
    readonly property string vramText: {
        if (gpuSleeping) return "Sleeping";
        if (vramUsedVal === null) return "Unavailable";
        return Math.round(vramUsedVal) + (vramTotalVal !== null && vramTotalVal > 0 ? " / " + Math.round(vramTotalVal) : "") + " MiB";
    }
    implicitHeight: column.implicitHeight + pad * 2
    height: implicitHeight
    color: Theme.surfaceContainer
    Behavior on color { enabled: root.motionOk; DC.DColorAnim {} }
    radius: DC.Style.cornerRadiusXL

    DC.SpringMotion {
        id: tabSlide
        enabled: root.motionOk
        reducedMotion: !root.motionOk
        stiffness: root.spatial.stiffness
        damping: root.spatial.damping
        value: root.gpu ? 1 : 0
    }
    onGpuChanged: tabSlide.retarget(gpu ? 1 : 0)
    onMotionOkChanged: if (!motionOk) tabSlide.snapTo(gpu ? 1 : 0)

    Column {
        id: column
        x: root.pad; y: root.pad
        width: parent.width - root.pad * 2
        spacing: Theme.spacingXXS
        Item {
            id: selector
            width: parent.width
            height: Math.max(40, Theme.fontSizeMedium * 2.15)
            readonly property real tabWidth: (width - Theme.spacingXXS) / 2
            // Single connected indicator pill driven by Dux's spatial spring.
            Rectangle {
                id: selectionPill
                objectName: "sensorSelection"
                x: tabSlide.value * (selector.tabWidth + Theme.spacingXXS)
                y: 0
                width: selector.tabWidth
                height: selector.height
                color: root.accentContainer
                Behavior on color { enabled: root.motionOk; DC.DColorAnim {} }
                topLeftRadius: DC.Style.shapeMorph ? 18 : DC.Style.cornerRadiusL
                topRightRadius: topLeftRadius
                bottomLeftRadius: DC.Style.shapeMorph ? 6 : DC.Style.cornerRadiusL
                bottomRightRadius: bottomLeftRadius
            }
            Row {
                anchors.fill: parent
                spacing: Theme.spacingXXS
                Repeater {
                    model: ["cpu", "gpu"]
                    DButton {
                        id: btn
                        required property string modelData
                        readonly property bool selected: root.gpu === (modelData === "gpu")
                        objectName: modelData === "cpu" ? "cpuSensor" : "gpuSensor"
                        width: selector.tabWidth
                        maximumWidth: width
                        height: selector.height
                        buttonHeight: height
                        variant: "text"
                        backgroundColor: "transparent"
                        textColor: selected ? root.accentText : Theme.surfaceVariantText
                        checkable: true
                        checked: selected
                        Accessible.name: (modelData === "cpu" ? "CPU" : "GPU") + " sensor, "
                            + (root.service?.sensorValue(modelData + "_temp", " degrees Celsius") ?? "unavailable")
                        onClicked: root.selectedSensor = modelData
                        Row {
                            x: Theme.spacingM
                            height: parent.height
                            width: parent.width - Theme.spacingM * 2
                            spacing: Theme.spacingS
                            Local.BarGlyph { name: modelData === "cpu" ? "chip" : "card"; color: btn.textColor; Behavior on color { enabled: root.motionOk; DC.DColorAnim {} } size: Theme.iconSizeSmall; opacity: selected ? 1 : 0.85; anchors.verticalCenter: parent.verticalCenter }
                            StyledText { text: modelData === "cpu" ? "CPU" : "GPU"; font.weight: selected ? Font.Black : Font.Medium; font.pixelSize: Theme.fontSizeMedium; color: btn.textColor; Behavior on color { enabled: root.motionOk; DC.DColorAnim {} } anchors.verticalCenter: parent.verticalCenter }
                        }
                        StyledText {
                            anchors.right: parent.right; anchors.rightMargin: Theme.spacingM; anchors.verticalCenter: parent.verticalCenter
                            text: Presentation.tempText(root.service?.sensorNumber(modelData + "_temp") ?? null, root.settings, false)
                            font.pixelSize: Theme.fontSizeMedium
                            font.weight: Font.Bold
                            font.features: ({tnum: 1})
                            color: btn.textColor
                            Behavior on color { enabled: root.motionOk; DC.DColorAnim {} }
                            visible: parent.width > Theme.fontSizeMedium * 8
                        }
                    }
                }
            }
        }
        Local.DellInstrument {
            id: instrument
            objectName: "thermalInstrument"
            width: parent.width
            sensor: root.gpu ? "gpu" : "cpu"
            temperature: root.selectedTemp
            rpm: root.selectedRpm
            mainReading: root.options.mainReading
            typeEmphasis: root.options.typeEmphasis
            accentRole: root.options.accentRole
            compact: root.options.compact
            deck: true
            showTurboStatus: root.options.showTurboChip
            turboLabel: root.service?.displayIdentity?.turbo ?? ""
            temperatureUnit: root.options.temperatureUnit
            trend: root.histories[root.selectedSensor] ?? []
            motionEnabled: root.motionOk
            ambientWind: root.deckWindOn
            ambientLava: root.deckLavaOn
            ambientFire: root.deckFireOn
            windStrength: Presentation.effectiveWindLevel(root.settings, root.selectedRpm)
            lavaStrength: Presentation.effectiveLavaLevel(root.settings, root.selectedTemp, root.wallC)
            ambientDirection: root.gpu ? -1 : 1
            ambientIntensity: 0.34
        }
        Flow {
            id: meta
            width: parent.width
            spacing: Theme.spacingXS
            topPadding: Theme.spacingXS
            readonly property int shown: (root.gpu
                ? [root.options.showPowerLine, root.options.showPowerLine, root.options.showGpuUtilization]
                : [root.options.showPowerLine, root.options.showTccChip, root.options.showGpuUtilization]
            ).filter(function(v) { return v; }).length
            readonly property int columns: width < Theme.fontSizeMedium * 24 ? Math.min(2, Math.max(1, shown)) : Math.max(1, shown)
            readonly property real cell: (width - spacing * (columns - 1)) / columns
            Local.DellStatCard {
                objectName: "powerValue"
                width: meta.cell
                visible: root.options.showPowerLine
                icon: "bolt"
                accent: Theme.primary
                label: root.gpu ? "GPU power" : "Package"
                value: root.gpu ? root.gpuPowerText : root.cpuPowerText
            }
            Local.DellStatCard {
                objectName: "tccChip"
                width: meta.cell
                visible: !root.gpu && root.options.showTccChip
                icon: "thermo"
                accent: Presentation.heatLevel(root.service?.sensorNumber("cpu_temp") ?? null, root.wallC) >= 1 ? Theme.warning : Theme.tertiary
                label: "Temp wall"
                value: root.service?.metricNumber("tcc_target_c") === null ? "Unavailable" : Presentation.tempText(root.service?.metricNumber("tcc_target_c") ?? null, root.settings, true)
            }
            Local.DellStatCard {
                objectName: "vramValue"
                width: meta.cell
                visible: root.gpu && root.options.showPowerLine
                icon: "vram"
                accent: Theme.secondary
                label: "VRAM"
                value: root.vramText
            }
            Local.DellStatCard {
                objectName: "usageValue"
                width: meta.cell
                visible: root.options.showGpuUtilization
                icon: "card"
                accent: root.gpuSleeping ? Theme.surfaceVariantText : Theme.secondary
                label: root.gpu ? "GPU load" : "GPU"
                value: root.gpuSleeping ? "Sleeping" : (root.service?.metricValue("gpu_utilization_pct", "%") ?? "Unavailable")
            }
        }
    }
}
