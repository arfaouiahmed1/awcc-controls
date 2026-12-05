import QtQuick
import qs.Common
import qs.Services
import qs.DCommon.Common as DC
import qs.DCommon.Widgets
import "../Presentation.js" as Presentation
import "../Model.js" as Model
import "." as Local

// Overview: the laptop and its four key gauges, three graphs, then every other reading as tiles.
Column {
    id: root
    required property var service
    property var settings: ({})
    property var pluginService: null
    property bool motionEnabled: true
    property string range: "5"
    readonly property real rangeMs: Number(range) * 60 * 1000
    readonly property string mode: service?.displayIdentity?.mode ?? ""
    readonly property color tone: mode ? Presentation.modeTone(mode, Theme) : Theme.primary
    readonly property bool wide: width >= 860
    function n(key) { return service?.sensorNumber?.(key) ?? null; }
    function m(key) { return service?.metricNumber?.(key) ?? null; }
    function pct(rpm, max) { return rpm === null || rpm === undefined || !(max > 0) ? null : Math.min(100, rpm / max * 100); }
    function col(key) { var s = Model.series(service?.history ?? [], key); return s ? s.values : (service?.history ?? []).map(() => null); }
    readonly property var times: (service?.history ?? []).map(h => h.t)
    readonly property real cpuMax: n("cpu_max_rpm") ?? 0
    readonly property real gpuMax: n("gpu_max_rpm") ?? 0
    readonly property bool gpuAsleep: service?.gpuAsleep ?? false
    spacing: Theme.spacingM

    // Bento: the laptop on a large card, four gauges on tinted cards beside it.
    Item {
        id: bento
        objectName: "overviewHero"
        width: parent.width
        readonly property real gaugeSide: root.wide ? 190 : (width - Theme.spacingS) / 2
        height: root.wide ? 400 : 340 + gaugeSide * 2 + Theme.spacingS
        Rectangle {
            id: hero
            width: root.wide ? bento.width * 0.56 : bento.width
            height: root.wide ? bento.height : 330
            radius: 40
            color: Theme.surfaceContainerHigh
            clip: true
            // A cookie of colour behind the laptop, in the mode's tone.
            Local.ShapeIcon {
                x: (hero.width - width) / 2; y: hero.height * 0.60 - height / 2
                size: hero.width * 0.95; glyphScale: 0.001
                icon: ""; shape: "cookie9"; color: root.tone
                container: Theme.withAlpha(root.tone, Theme.isLightMode ? 0.28 : 0.30)
            }
            Local.CpLaptop {
                x: 20; y: 78
                width: hero.width - 40
                height: hero.height - 98
                service: root.service
                photoChoice: root.settings.photoSource ?? "dell"
                onChoiceMade: choice => root.pluginService?.savePluginData?.("awccControls", "photoSource", choice)
            }
            Column {
                x: 30; y: 26
                width: hero.width - 60
                spacing: 0
                StyledText {
                    objectName: "overviewModel"
                    width: parent.width
                    text: Presentation.panelTitle(root.settings, root.service?.snapshot?.device_model)
                    font.pixelSize: Theme.fontSizeXLarge * 1.35
                    font.weight: Font.Black
                    font.variableAxes: ({wght: 900, wdth: 86})
                    elide: Text.ElideRight
                }
                StyledText { text: "Alienware Control Panel"; font.pixelSize: Theme.fontSizeSmall; color: Theme.surfaceVariantText; font.letterSpacing: 1.2; font.capitalization: Font.AllUppercase }
            }
        }
        Grid {
            objectName: "overviewGauges"
            x: root.wide ? hero.width + Theme.spacingS : 0
            y: root.wide ? 0 : hero.height + Theme.spacingS
            width: root.wide ? bento.width - x : bento.width
            columns: 2
            spacing: Theme.spacingS
            readonly property real cell: (width - spacing) / 2
            readonly property real cellH: root.wide ? (bento.height - spacing) / 2 : cell
            // The list is rebuilt on every poll; a fixed count keeps the gauges alive so their arcs animate.
            readonly property var gauges: [
                    {label: "CPU", unit: "°", value: root.n("cpu_temp"), box: Theme.primaryContainer, on: Theme.onPrimaryContainer, hint: root.m("cpu_power_w") === null ? "" : Math.round(root.m("cpu_power_w")) + " W package"},
                    {label: "GPU", unit: "°", value: root.n("gpu_temp"), box: Theme.tertiaryContainer, on: Theme.onTertiaryContainer, hint: root.gpuAsleep ? "Asleep" : root.m("gpu_power_w") === null ? "" : Math.round(root.m("gpu_power_w")) + " W"},
                    {label: "CPU fan", unit: "%", value: root.pct(root.n("cpu_rpm"), root.cpuMax), box: Theme.primaryContainer, on: Theme.onPrimaryContainer, hint: root.n("cpu_rpm") === null ? "" : Math.round(root.n("cpu_rpm")) + " rpm"},
                    {label: "GPU fan", unit: "%", value: root.pct(root.n("gpu_rpm"), root.gpuMax), box: Theme.tertiaryContainer, on: Theme.onTertiaryContainer, hint: root.n("gpu_rpm") === null ? "" : Math.round(root.n("gpu_rpm")) + " rpm"}
                ]
            Repeater {
                model: 4
                Rectangle {
                    required property int index
                    readonly property var modelData: parent.gauges[index]
                    width: parent.cell; height: parent.cellH
                    radius: 36
                    color: modelData.box
                    Local.CpGauge {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 14
                        width: Math.min(parent.width - 28, parent.height - 46); height: width
                        label: modelData.label; unit: modelData.unit; value: modelData.value; maximum: 100
                        color: modelData.on; textColor: modelData.on; labelColor: modelData.on; track: Theme.withAlpha(modelData.on, 0.18); motionEnabled: root.motionEnabled
                    }
                    StyledText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: parent.height - height - 12
                        text: modelData.hint
                        font.pixelSize: Theme.fontSizeSmall
                        color: modelData.on
                        opacity: 0.8
                        font.features: ({tnum: 1})
                    }
                }
            }
        }
    }

    Grid {
        id: charts
        objectName: "overviewCharts"
        width: parent.width
        columns: root.width >= 900 ? 3 : root.wide ? 2 : 1
        spacing: Theme.spacingM
        readonly property real cell: (width - spacing * (columns - 1)) / columns
        Local.CpChart {
            width: charts.cell; title: "Temperatures"; icon: "thermostat"; shape: "cookie9"
            times: root.times; rangeMs: root.rangeMs; now: root.service?.now ?? Date.now()
            lo: 0; hi: 120; minSpan: 10
            series: [{name: "CPU", color: root.tone, unit: "°", values: root.col("cpu_temp")}, {name: "GPU", color: Theme.tertiary, unit: "°", values: root.col("gpu_temp")}]
        }
        Local.CpChart {
            width: charts.cell; title: "Fans"; icon: "mode_fan"; shape: "softBurst"
            times: root.times; rangeMs: root.rangeMs; now: root.service?.now ?? Date.now()
            lo: 0; hi: 100; minSpan: 20
            series: [{name: "CPU", color: root.tone, unit: "%", values: root.col("cpu_rpm").map(v => root.pct(v, root.cpuMax))},
                     {name: "GPU", color: Theme.tertiary, unit: "%", values: root.col("gpu_rpm").map(v => root.pct(v, root.gpuMax))}]
        }
        Local.CpChart {
            width: charts.columns === 2 ? parent.width : charts.cell; title: "Power"; icon: "bolt"; shape: "puffy"
            times: root.times; rangeMs: root.rangeMs; now: root.service?.now ?? Date.now()
            readonly property var cpu: root.col("cpu_power_w")
            readonly property var gpu: root.col("gpu_power_w")
            lo: 0; hi: 400; minSpan: 10
            series: [{name: "CPU", color: root.tone, unit: " W", values: cpu}, {name: "GPU", color: Theme.tertiary, unit: " W", values: gpu},
                     {name: "iGPU", color: Theme.secondary, unit: " W", values: root.col("igpu_power_w")}]
        }
    }

    StyledText { text: "Sensors"; font.pixelSize: Theme.fontSizeLarge; font.weight: Font.Bold }
    Flow {
        id: tiles
        objectName: "overviewTiles"
        width: parent.width
        spacing: Theme.spacingS
        readonly property int columns: Math.max(2, Math.floor((width + spacing) / (200 + spacing)))
        readonly property real cell: (width - spacing * (columns - 1)) / columns
        property int count: 0
        // The last row stretches across the full width.
        function widthFor(i) {
            var rest = count % columns;
            return rest && i >= count - rest ? (width - spacing * (rest - 1)) / rest : cell;
        }
        function t(v, unit) { return v === null ? null : Math.round(v) + unit; }
        readonly property var entries: [
                {key: "cpu_vr_temp", label: "CPU VRM", icon: "thermostat", value: tiles.t(root.n("cpu_vr_temp"), "°C")},
                {key: "gpu_vr_temp", label: "GPU VRM", icon: "thermostat", value: tiles.t(root.n("gpu_vr_temp"), "°C")},
                {key: "vram_temp", label: "VRAM", icon: "memory", value: tiles.t(root.n("vram_temp"), "°C")},
                {key: "ambient_temp", label: "Ambient", icon: "air", value: tiles.t(root.n("ambient_temp"), "°C")},
                {key: "battery_temp", label: "Battery", icon: "battery_full", value: tiles.t(root.n("battery_temp"), "°C")},
                {key: "cpu_clock", label: "CPU clock", icon: "speed", value: tiles.t(root.m("cpu_avg_mhz"), " MHz")},
                {key: "cpu_load", label: "CPU load", icon: "monitoring", value: tiles.t(root.m("cpu_utilization_pct"), "%")},
                {key: "memory", label: "Memory", icon: "memory_alt", value: root.m("ram_used_gb") === null ? null : root.m("ram_used_gb").toFixed(1) + " / " + Math.round(root.m("ram_total_gb") ?? 0) + " GB"}
            ]
        // Only the set of shown keys feeds the Repeater: a string changes only when a tile comes or goes, so tiles aren't rebuilt each poll.
        readonly property string shownKeys: entries.filter(e => e.value !== null).map(e => e.key).join(",")
        Repeater {
            model: tiles.shownKeys ? tiles.shownKeys.split(",") : []
            onCountChanged: tiles.count = count
            Rectangle {
                required property string modelData
                required property int index
                readonly property var entry: tiles.entries.find(e => e.key === modelData) ?? {key: modelData, label: "", icon: "", value: null}
                objectName: "tile_" + modelData
                width: tiles.widthFor(index); height: 64
                radius: 20
                color: Theme.surfaceContainerHigh
                Row {
                    x: 14; anchors.verticalCenter: parent.verticalCenter
                    spacing: Theme.spacingS
                    Local.ShapeIcon { icon: entry.icon; size: 34; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        StyledText { text: entry.label; font.pixelSize: Theme.fontSizeSmall; color: Theme.surfaceVariantText }
                        StyledText { text: entry.value ?? ""; font.pixelSize: Theme.fontSizeLarge; font.weight: Font.Bold; font.features: ({tnum: 1}) }
                    }
                }
            }
        }
    }
}
