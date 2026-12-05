import QtQuick
import QtQuick.Window
import qs.Common
import qs.DCommon.Common as DC
import qs.DCommon.Widgets
import "../Presentation.js" as Presentation
import "../Model.js" as Model
import "." as Local

Rectangle {
    id: root
    required property var service
    property var settings: ({})
    property string selectedSensor: "cpu"
    property bool paused: false
    property var histories: ({cpu: [], gpu: []})
    // The graph follows its own setting (temperature, fan speed or off), not the big reading.
    readonly property string graph: options.panelGraph
    onGraphChanged: histories = ({cpu: [], gpu: []})
    // The runtime's 30-minute history when it has one; the local since-opened buffer otherwise.
    readonly property var historySeries: graph === "off" || service?.history === undefined ? null
        : Model.series(service.history, selectedSensor + (graph === "rpm" ? "_rpm" : "_temp"))
    readonly property real mainValue: (options.mainReading === "rpm" ? service?.sensorNumber(selectedSensor + "_rpm") : service?.sensorNumber(selectedSensor + "_temp")) ?? NaN
    function record(sensor) {
        if (graph === "off") return;
        var value = graph === "rpm" ? service?.sensorNumber(sensor + "_rpm") : service?.sensorNumber(sensor + "_temp");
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
    // The switch in the hero's corner; the panel saves it as the Graph setting.
    signal graphPicked(string value)
    readonly property bool sideBySide: graph === "off" && width >= Theme.fontSizeMedium * 40
    // An old backend says nothing about the dGPU: assume it is there, as before.
    readonly property bool dgpuPresent: root.service?.snapshot?.dgpu_present !== false
    readonly property bool igpuPresent: root.service?.snapshot?.igpu_present === true
    readonly property bool bothGpus: dgpuPresent && igpuPresent && options.showIgpu
    // Which GPU the GPU tab's cards describe: the iGPU while NVIDIA sleeps, the dGPU when it wakes, until you pick.
    property string gpuPick: ""
    onGpuSleepingChanged: gpuPick = ""
    readonly property string gpuView: gpuPick || (gpuSleeping ? "i" : "d")
    readonly property bool showDgpu: !bothGpus || gpuView === "d"
    readonly property bool showIgpuCards: !bothGpus || gpuView === "i"
    readonly property var igpuLoad: igpuPresent && options.showIgpu ? (root.service?.metricNumber("igpu_load_pct") ?? null) : null
    function boardValue(key) { return root.service?.sensorNumber(key) ?? null; }
    function percentText(v) { return v === null ? "Unavailable" : Presentation.usageText(v); }
    function mhzText(v) { return v === null ? "Unavailable" : Math.round(v) + " MHz"; }
    function wattText(v) { return v === null ? "Unavailable" : Presentation.numberLabel(v, v === 0 ? 0 : 1) + " W"; }
    readonly property string memoryText: {
        var used = root.service?.metricNumber("ram_used_gb") ?? null, total = root.service?.metricNumber("ram_total_gb") ?? null;
        if (used === null) return "Unavailable";
        return Presentation.numberLabel(used, 1) + (total !== null ? " / " + Math.round(total) : "") + " GB";
    }
    readonly property bool gpu: selectedSensor === "gpu"
    // The popout keeps its content alive while hidden, so motion follows the window.
    readonly property bool onScreen: root.Window?.window?.visible !== false
    readonly property bool motionOk: onScreen && !paused && !DC.Style.reduceMotion
        && DC.Style.currentAnimationSpeed !== DC.Style.AnimationSpeed.None
    readonly property real pad: Theme.spacingXS
    readonly property color accentContainer: instrument.containerColor
    readonly property color accentText: instrument.contentColor
    readonly property var spatial: DC.Style.springPreset("defaultSpatial", DC.Style.expressiveDurations.expressiveDefaultSpatial)
    readonly property bool gpuSleeping: root.service?.gpuAsleep ?? false
    readonly property real wallC: root.service?.metricNumber("tcc_target_c") ?? 85
    readonly property var selectedTemp: root.service?.sensorNumber(selectedSensor + "_temp") ?? null
    readonly property var selectedRpm: root.service?.sensorNumber(selectedSensor + "_rpm") ?? null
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
        if (gpuSleeping) return "Asleep";
        if (gpuPowerVal === null) return "Unavailable";
        var pstate = root.service?.snapshot?.gpu_pstate;
        return Presentation.numberLabel(gpuPowerVal, gpuPowerVal === 0 ? 0 : 1) + " W" + (pstate ? " · " + pstate : "");
    }
    readonly property var vramUsedVal: root.service?.metricNumber("gpu_vram_used_mb") ?? null
    readonly property var vramTotalVal: root.service?.metricNumber("gpu_vram_total_mb") ?? null
    readonly property string vramText: {
        if (gpuSleeping) return "Asleep";
        if (vramUsedVal === null) return "Unavailable";
        return Math.round(vramUsedVal) + (vramTotalVal !== null && vramTotalVal > 0 ? " / " + Math.round(vramTotalVal) : "") + " MiB";
    }
    implicitHeight: column.implicitHeight + pad * 2
    // Start the deck's height over when its layout changes or the panel reopens.
    // Again once the bindings settle: a layout switch passes through in-between heights that would latch.
    function resetHeight() { body.tallest = 0; Qt.callLater(() => body.tallest = 0); }
    onSettingsChanged: resetHeight()
    onSideBySideChanged: resetHeight()
    onWidthChanged: resetHeight()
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
                            text: modelData === "gpu" && root.gpuSleeping ? "Asleep" + (root.igpuLoad === null ? "" : " · iGPU " + Presentation.usageText(root.igpuLoad))
                                : Presentation.tempText(root.service?.sensorNumber(modelData + "_temp") ?? null, root.settings, false)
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
        // Graph off and room to spare: the cards sit beside the reading instead of under it.
        Item {
            id: body
            width: parent.width
            readonly property real natural: root.sideBySide ? Math.max(instrument.implicitHeight, grid.naturalHeight)
                : instrument.implicitHeight + (grid.naturalHeight > 0 ? Theme.spacingXS + grid.naturalHeight : 0)
            // The deck never shrinks while the panel is open: switching to the shorter tab, or a card going away,
            // would make DMS glide the whole popout (cut-off top, gap below). The reading takes the spare room instead.
            property real tallest: 0
            onNaturalChanged: if (natural > tallest) tallest = natural
            height: Math.max(natural, tallest)
            Local.AwccInstrument {
                id: instrument
                objectName: "thermalInstrument"
                // Beside the cards, the reading sits right under its own tab and is exactly as wide.
                readonly property real sideX: root.sideBySide && root.gpu ? selector.tabWidth + Theme.spacingXXS : 0
                x: sideX
                Behavior on x { enabled: root.motionOk; NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                width: root.sideBySide ? selector.tabWidth : parent.width
                // Beside the cards, the reading is as tall as they are, so both columns end on one line; above them it takes any spare room.
                height: root.sideBySide ? body.height : implicitHeight + body.height - body.natural
                sensor: root.gpu ? "gpu" : "cpu"
                temperature: root.selectedTemp
                rpm: root.selectedRpm
                maxRpm: root.service?.sensorNumber(root.selectedSensor + "_max_rpm") ?? null
                mainReading: root.options.mainReading
                typeEmphasis: root.options.typeEmphasis
                accentRole: root.options.accentRole
                compact: root.options.compact
                deck: true
                showTurboStatus: root.options.showTurboChip
                turboLabel: root.service?.displayIdentity?.turbo ?? ""
                temperatureUnit: root.options.temperatureUnit
                asleep: root.gpu && root.gpuSleeping
                asleepText: root.dgpuPresent && root.igpuPresent ? "dGPU asleep" : "Asleep"
                // With the iGPU picked, the big reading is the iGPU's; the fan line stays, since the fan is the board's.
                readonly property bool igpuHero: root.gpu && root.bothGpus && root.gpuView === "i"
                readonly property var igpuLoad: root.service?.metricNumber("igpu_load_pct") ?? null
                altHeading: igpuHero ? "iGPU" : ""
                altValue: igpuHero ? (igpuLoad === null ? "–" : String(Math.round(igpuLoad))) : ""
                altUnit: "%"
                altSecondary: [root.service?.metricNumber("igpu_clock_mhz") ?? null, root.service?.metricNumber("igpu_power_w") ?? null].every(v => v === null) ? "Clock and power unavailable"
                    : root.mhzText(root.service?.metricNumber("igpu_clock_mhz") ?? null) + " · " + root.wattText(root.service?.metricNumber("igpu_power_w") ?? null)
                    + (root.selectedRpm === null ? "" : " · fan " + Math.round(root.selectedRpm) + " rpm")
                trend: root.graph === "off" ? [] : root.historySeries ? root.historySeries.values.filter(v => v !== null) : (root.histories[root.selectedSensor] ?? [])
                trendCaption: Presentation.historyCaption(root.historySeries, root.graph, root.service?.now ?? Date.now(), root.settings)
                trendMetric: root.graph
                // The CPU graph tops out at its temp wall; the GPU has none of ours, so it uses 90°.
                trendScale: root.graph === "off" ? null : Presentation.graphScale(root.graph, trend,
                    root.service?.sensorNumber(root.selectedSensor + "_max_rpm") ?? null, root.gpu ? null : root.service?.metricNumber("tcc_target_c") ?? null, root.settings)
                motionEnabled: root.motionOk && root.options.fanAnimation
                graphSwitch: true
                gpuSwitch: root.gpu && root.bothGpus
                gpuView: root.gpuView
                onGpuPicked: value => root.gpuPick = value
                graphValue: root.graph
                onGraphPicked: value => root.graphPicked(value)
            }
            // Every card on one grid, so all edges line up. A short last row stretches across the full width.
            Flow {
                id: grid
                objectName: "deckCards"
                x: root.sideBySide && !root.gpu ? selector.tabWidth + Theme.spacingXXS : 0
                Behavior on x { enabled: root.motionOk; NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                y: root.sideBySide ? 0 : instrument.height + Theme.spacingXS
                width: root.sideBySide ? parent.width - selector.tabWidth - Theme.spacingXXS : parent.width
                spacing: Theme.spacingXS
                readonly property var shownCards: children.filter(c => c.visible)
                readonly property int columns: root.sideBySide || width < Theme.fontSizeMedium * 24 ? 2 : 3
                readonly property real cell: (width - spacing * (columns - 1)) / columns
                // Cards slide to their new places and fade in when the view changes.
                move: Transition { enabled: root.motionOk; NumberAnimation { properties: "x,y"; duration: 280; easing.type: Easing.OutCubic } }
                add: Transition { enabled: root.motionOk; NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 240; easing.type: Easing.OutCubic } }
                readonly property int rows: Math.ceil(shownCards.length / columns)
                readonly property real cardHeight: shownCards.length ? shownCards[0].implicitHeight : 0
                readonly property real naturalHeight: rows ? rows * cardHeight + (rows - 1) * spacing : 0
                // Beside the reading, cards share its full height so nothing is left empty under them.
                readonly property real rowHeight: root.sideBySide && rows ? Math.max(cardHeight, (body.height - (rows - 1) * spacing) / rows) : cardHeight
                function cellFor(card) {
                    var count = shownCards.length, rest = count % columns, at = shownCards.indexOf(card);
                    return rest && at >= count - rest ? (width - spacing * (rest - 1)) / rest : cell;
                }
                Local.AwccStatCard {
                    objectName: "powerValue"
                    width: grid.cellFor(this)
                    height: grid.rowHeight
                    visible: root.options.showPowerLine && (!root.gpu || root.dgpuPresent && root.showDgpu && !root.gpuSleeping)
                    icon: "bolt"
                    accent: Theme.primary
                    label: root.gpu ? "GPU power" : "Package"
                    value: root.gpu ? root.gpuPowerText : root.cpuPowerText
                }
                Local.AwccStatCard {
                    objectName: "tccChip"
                    width: grid.cellFor(this)
                    height: grid.rowHeight
                    visible: !root.gpu && root.options.showTccChip
                    icon: "thermo"
                    accent: Theme.tertiary
                    label: "Temp wall"
                    value: root.service?.metricNumber("tcc_target_c") === null ? "Unavailable" : Presentation.tempText(root.service?.metricNumber("tcc_target_c") ?? null, root.settings, true)
                }
                Local.AwccStatCard {
                    objectName: "vramValue"
                    width: grid.cellFor(this)
                    height: grid.rowHeight
                    visible: root.gpu && root.dgpuPresent && root.showDgpu && !root.gpuSleeping && root.options.showPowerLine
                    icon: "vram"
                    accent: Theme.secondary
                    label: "VRAM"
                    value: root.vramText
                }
                Local.AwccStatCard {
                    objectName: "usageValue"
                    width: grid.cellFor(this)
                    height: grid.rowHeight
                    // GPU only, and gone while it sleeps: the hero already says so.
                    visible: root.gpu && root.options.showGpuUtilization && root.dgpuPresent && root.showDgpu && !root.gpuSleeping
                    icon: "card"
                    accent: Theme.secondary
                    label: "GPU load"
                    value: root.service?.metricValue("gpu_utilization_pct", "%") ?? "Unavailable"
                }
                Local.AwccStatCard {
                    objectName: "gpuClockValue"
                    width: grid.cellFor(this)
                    height: grid.rowHeight
                    visible: root.gpu && root.dgpuPresent && root.showDgpu && !root.gpuSleeping && root.options.showGpuUtilization
                    icon: "gauge"
                    accent: Theme.secondary
                    label: "GPU clock"
                    value: root.mhzText(root.service?.metricNumber("gpu_clock_mhz") ?? null)
                }
                Local.AwccStatCard {
                    objectName: "cpuUsageValue"
                    width: grid.cellFor(this)
                    height: grid.rowHeight
                    visible: !root.gpu && root.options.showCpuDetails
                    icon: "chip"
                    accent: Theme.primary
                    label: "CPU load"
                    value: root.percentText(root.service?.metricNumber("cpu_utilization_pct") ?? null)
                }
                Local.AwccStatCard {
                    objectName: "cpuClockValue"
                    width: grid.cellFor(this)
                    height: grid.rowHeight
                    visible: !root.gpu && root.options.showCpuDetails
                    icon: "gauge"
                    accent: Theme.primary
                    label: "CPU clock"
                    value: root.mhzText(root.service?.metricNumber("cpu_avg_mhz") ?? null)
                }
                Local.AwccStatCard {
                    objectName: "memoryValue"
                    width: grid.cellFor(this)
                    height: grid.rowHeight
                    visible: !root.gpu && root.options.showCpuDetails
                    icon: "vram"
                    accent: Theme.secondary
                    label: "Memory"
                    value: root.memoryText
                }
                // Embedded-controller temperatures near the selected chip; a sensor the laptop lacks has no card.
                Local.AwccStatCard {
                    objectName: "cpu_vr_temp"
                    width: grid.cellFor(this)
                    height: grid.rowHeight
                    visible: !root.gpu && root.options.showBoardTemps && root.boardValue("cpu_vr_temp") !== null
                    icon: "thermo"
                    accent: Theme.tertiary
                    label: "CPU VRM"
                    value: Presentation.tempText(root.boardValue("cpu_vr_temp"), root.settings, true)
                }
                Local.AwccStatCard {
                    objectName: "gpu_vr_temp"
                    width: grid.cellFor(this)
                    height: grid.rowHeight
                    visible: root.gpu && root.showDgpu && root.options.showBoardTemps && root.boardValue("gpu_vr_temp") !== null
                    icon: "thermo"
                    accent: Theme.tertiary
                    label: "GPU VRM"
                    value: Presentation.tempText(root.boardValue("gpu_vr_temp"), root.settings, true)
                }
                Local.AwccStatCard {
                    objectName: "vram_temp"
                    width: grid.cellFor(this)
                    height: grid.rowHeight
                    visible: root.gpu && root.showDgpu && root.options.showBoardTemps && root.boardValue("vram_temp") !== null
                    icon: "thermo"
                    accent: Theme.tertiary
                    label: "VRAM temp"
                    value: Presentation.tempText(root.boardValue("vram_temp"), root.settings, true)
                }
                // The integrated GPU last; it keeps working while the NVIDIA card sleeps.
                Local.AwccStatCard {
                    objectName: "igpuLoad"
                    width: grid.cellFor(this)
                    height: grid.rowHeight
                    visible: root.gpu && root.igpuPresent && root.showIgpuCards && root.options.showIgpu
                    icon: "card"
                    accent: Theme.tertiary
                    label: "iGPU load"
                    value: root.percentText(root.service?.metricNumber("igpu_load_pct") ?? null)
                }
                Local.AwccStatCard {
                    objectName: "igpuClock"
                    width: grid.cellFor(this)
                    height: grid.rowHeight
                    visible: root.gpu && root.igpuPresent && root.showIgpuCards && root.options.showIgpu
                    icon: "gauge"
                    accent: Theme.tertiary
                    label: "iGPU clock"
                    value: root.mhzText(root.service?.metricNumber("igpu_clock_mhz") ?? null)
                }
                Local.AwccStatCard {
                    objectName: "igpuPower"
                    width: grid.cellFor(this)
                    height: grid.rowHeight
                    visible: root.gpu && root.igpuPresent && root.showIgpuCards && root.options.showIgpu
                    icon: "bolt"
                    accent: Theme.tertiary
                    label: "iGPU power"
                    value: root.wattText(root.service?.metricNumber("igpu_power_w") ?? null)
                }
            }
        }
    }
}
