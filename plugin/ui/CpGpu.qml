import QtQuick
import qs.Common
import qs.DCommon.Widgets
import "." as Local

// GPU: the integrated GPU first, then the discrete one; each card hides when that GPU isn't there.
Column {
    id: root
    required property var service
    spacing: Theme.spacingM
    readonly property bool both: snap?.igpu_present === true && snap?.dgpu_present !== false
    readonly property int columns: both && width >= 860 ? 2 : 1
    readonly property real cell: (width - spacing * (columns - 1)) / columns
    function n(key) { return service?.sensorNumber?.(key) ?? null; }
    function m(key) { return service?.metricNumber?.(key) ?? null; }
    function f(v, unit, digits) { return v === null ? null : (digits ? v.toFixed(digits) : Math.round(v)) + unit; }
    readonly property var snap: service?.snapshot ?? null
    readonly property bool asleep: service?.gpuAsleep ?? false

    Grid {
        width: parent.width
        spacing: root.spacing
        columns: root.columns
        Local.CpCard {
            id: igpuCard
            objectName: "gpuIntegrated"
            width: root.cell
            height: root.columns === 2 && dgpuCard.visible ? Math.max(implicitHeight, dgpuCard.implicitHeight) : implicitHeight
            family: "secondary"
            visible: root.snap?.igpu_present === true
            readonly property var info: root.snap?.igpu_info ?? null
            // A string changes only when the engine list does, so the tiles aren't rebuilt each poll.
            readonly property string engineKeys: Object.keys(info?.engines ?? {}).join(",")
            title: "Integrated GPU"
            subtitle: (info?.name ?? "Built into the processor") + (info?.driver ? " · " + info.driver : "")
            icon: "developer_board"; shape: "clover4"; accent: Theme.onSecondaryContainer
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Theme.spacingL
                Local.CpGauge { width: 150; height: 150; label: "Load"; unit: "%"; value: root.m("igpu_load_pct")
                    color: Theme.onSecondaryContainer; textColor: Theme.onSecondaryContainer; labelColor: Theme.onSecondaryContainer; track: Theme.withAlpha(Theme.onSecondaryContainer, 0.2) }
                // Clock against the highest clock this GPU can reach, so the arc means something.
                Local.CpGauge { width: 150; height: 150; label: "Clock (MHz)"; unit: ""; value: root.m("igpu_clock_mhz"); maximum: igpuCard.info?.clock_max_mhz ?? 1500
                    color: Theme.onSecondaryContainer; textColor: Theme.onSecondaryContainer; labelColor: Theme.onSecondaryContainer; track: Theme.withAlpha(Theme.onSecondaryContainer, 0.2) }
            }
            Local.CpTiles {
                ink: Theme.onSecondaryContainer
                width: parent.width
                Local.CpTile { label: "Power"; icon: "bolt"; accent: Theme.onSecondaryContainer; value: root.f(root.m("igpu_power_w"), " W", 1) }
                Local.CpTile { label: "Time asleep"; icon: "bedtime"; accent: Theme.onSecondaryContainer; value: igpuCard.info?.sleep_pct === null || igpuCard.info?.sleep_pct === undefined ? null : igpuCard.info.sleep_pct + "%" }
                Local.CpTile { label: "Clock range (MHz)"; icon: "speed"; accent: Theme.onSecondaryContainer
                    value: igpuCard.info?.clock_max_mhz ? (igpuCard.info.clock_min_mhz ?? 0) + "–" + igpuCard.info.clock_max_mhz : null }
                Local.CpTile { label: "Asked for"; icon: "tune"; accent: Theme.onSecondaryContainer; value: igpuCard.info?.requested_mhz ? igpuCard.info.requested_mhz + " MHz" : null }
                Repeater {
                    model: igpuCard.engineKeys ? igpuCard.engineKeys.split(",") : []
                    Local.CpTile { required property string modelData; label: modelData; icon: "monitoring"; accent: Theme.onSecondaryContainer; value: igpuCard.info?.engines?.[modelData] === undefined ? null : igpuCard.info.engines[modelData] + "%" }
                }
                Local.CpTile { label: "Held back by"; icon: "error"; accent: Theme.onSecondaryContainer; value: (igpuCard.info?.throttle ?? []).length ? igpuCard.info.throttle.join(", ") : null }
            }
        }
        Local.CpCard {
            id: dgpuCard
            objectName: "gpuDiscrete"
            width: root.cell
            family: "tertiary"
            visible: !!root.snap && root.snap.dgpu_present !== false
            readonly property var info: root.snap?.dgpu_info ?? null
            function pct(v) { return root.asleep ? null : v === null || v === undefined ? null : Math.round(v) + "%"; }
            title: "Discrete GPU"
            subtitle: (info?.name ?? "NVIDIA") + (!root.asleep && info?.driver ? " · driver " + info.driver : "")
            icon: "gpu"; shape: "cookie9"; accent: Theme.onTertiaryContainer
            Row {
                objectName: "dgpuAsleep"
                visible: root.asleep
                anchors.horizontalCenter: parent.horizontalCenter
                height: 150
                spacing: Theme.spacingM
                Local.ShapeIcon { icon: "bedtime"; shape: "cookie9"; size: 88; color: Theme.onTertiaryContainer; container: Theme.withAlpha(Theme.onTertiaryContainer, 0.14); anchors.verticalCenter: parent.verticalCenter }
                StyledText { text: "Asleep"; color: Theme.onTertiaryContainer; font.pixelSize: Theme.fontSizeXLarge * 2; font.weight: Font.Light; anchors.verticalCenter: parent.verticalCenter }
            }
            Row {
                visible: !root.asleep
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Theme.spacingL
                Local.CpGauge { width: 150; height: 150; label: "Temp"; unit: "°"; color: Theme.onTertiaryContainer; textColor: Theme.onTertiaryContainer; labelColor: Theme.onTertiaryContainer; track: Theme.withAlpha(Theme.onTertiaryContainer, 0.2); value: root.asleep ? null : root.n("gpu_temp") }
                Local.CpGauge { width: 150; height: 150; label: "Load"; unit: "%"; color: Theme.onTertiaryContainer; textColor: Theme.onTertiaryContainer; labelColor: Theme.onTertiaryContainer; track: Theme.withAlpha(Theme.onTertiaryContainer, 0.2); value: root.asleep ? null : root.m("gpu_utilization_pct") }
            }
            Local.CpTiles {
                ink: Theme.onTertiaryContainer
                width: parent.width
                Local.CpTile { label: "Temperature"; icon: "thermostat"; accent: Theme.onTertiaryContainer; value: root.asleep ? null : root.f(root.n("gpu_temp"), "°C") }
                Local.CpTile { label: "Load"; icon: "monitoring"; accent: Theme.onTertiaryContainer; value: root.asleep ? null : root.f(root.m("gpu_utilization_pct"), "%") }
                Local.CpTile { label: "Clock"; icon: "speed"; accent: Theme.onTertiaryContainer
                    value: root.asleep ? null : root.m("gpu_clock_mhz") === null ? null : root.m("gpu_clock_mhz") + (dgpuCard.info?.clock_max_mhz ? " of " + dgpuCard.info.clock_max_mhz : "") + " MHz" }
                Local.CpTile { label: "Memory clock"; icon: "memory_alt"; accent: Theme.onTertiaryContainer; value: root.asleep ? null : root.f(dgpuCard.info?.mem_clock_mhz ?? null, " MHz") }
                Local.CpTile { label: "Power"; icon: "bolt"; accent: Theme.onTertiaryContainer; value: root.asleep ? null : root.f(root.m("gpu_power_w"), " W", 1) }
                Local.CpTile { label: "VRAM"; icon: "memory_alt"; accent: Theme.onTertiaryContainer
                    value: root.asleep ? null : root.m("gpu_vram_used_mb") === null ? null : (root.m("gpu_vram_used_mb") / 1024).toFixed(1) + " / " + ((root.m("gpu_vram_total_mb") ?? 0) / 1024).toFixed(0) + " GB" }
                Local.CpTile { label: "P-state"; icon: "tune"; accent: Theme.onTertiaryContainer; value: root.asleep ? null : dgpuCard.info?.pstate ?? root.snap?.gpu_pstate ?? null }
                Local.CpTile { label: "Fan"; icon: "mode_fan"; accent: Theme.onTertiaryContainer
                    value: root.n("gpu_rpm") === null ? null : root.n("gpu_rpm") + " rpm" }
                Local.CpTile { label: "Encoder"; icon: "videocam"; accent: Theme.onTertiaryContainer; value: dgpuCard.pct(dgpuCard.info?.encoder_pct) }
                Local.CpTile { label: "Decoder"; icon: "play_circle"; accent: Theme.onTertiaryContainer; value: dgpuCard.pct(dgpuCard.info?.decoder_pct) }
                Local.CpTile { label: "GPU VRM"; icon: "thermostat"; accent: Theme.onTertiaryContainer; value: root.f(root.n("gpu_vr_temp"), "°C") }
                Local.CpTile { label: "VRAM temperature"; icon: "thermostat"; accent: Theme.onTertiaryContainer; value: root.f(root.n("vram_temp"), "°C") }
            }
        }
    }
    Local.CpTrend { width: root.width; service: root.service; title: "Graphics power"; icon: "bolt"; shape: "puffy"; lo: 0; hi: 400; minSpan: 10
        specs: [{key: "igpu_power_w", name: "iGPU", color: Theme.secondary, unit: " W"}, {key: "gpu_power_w", name: "GPU", color: Theme.tertiary, unit: " W"}] }
}
