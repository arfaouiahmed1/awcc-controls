import QtQuick
import qs.Common
import qs.DCommon.Widgets
import "../CustomPolicy.js" as Policy
import "." as Local

// CPU: thermal mode, turbo, Custom and the per-mode tuning table.
Column {
    id: root
    required property var service
    readonly property var identity: service?.displayIdentity ?? null
    readonly property bool customActive: identity?.mode === "Custom"
    readonly property bool tuningOn: service?.tuningOn ?? false
    spacing: Theme.spacingM
    // Leaving Custom for G-Mode goes through Balanced first, as in the panel.
    property bool gmodeAfterCustom: false
    function requestGMode() {
        if (!(service?.canAct ?? false)) return;
        if (identity?.mode === "Custom") { service.act("mode", "balanced"); gmodeAfterCustom = !!service.pending; return; }
        service.act("gmode", true);
    }
    Connections {
        target: root.service
        function onPendingChanged() {
            if (!root.gmodeAfterCustom || root.service.pending) return;
            root.gmodeAfterCustom = false;
            if (root.service.canAct && !root.service.error && root.identity?.mode === "Balanced") root.service.act("gmode", true);
        }
    }

    Local.CpCard {
        objectName: "cpuModes"
        title: "Thermal mode"
        subtitle: "Read back from the firmware before it shows as set"
        icon: "mode_fan"; shape: "cookie9"
        Local.AwccProfileGroup {
            width: parent.width
            readonly property var order: ["Battery Saver", "Quiet", "Balanced", "Performance", "Custom"]
            currentIndex: order.indexOf(root.identity?.mode)
            model: [{text: "Battery Saver", mode: "Battery Saver", value: "battery"}, {text: "Quiet", mode: "Quiet", value: "quiet"}, {text: "Balanced", mode: "Balanced", value: "balanced"},
                    {text: "Performance", mode: "Performance", value: "performance"}, {text: "Custom", mode: "Custom", value: "custom"}]
            customShown: root.tuningOn
            controlsEnabled: root.service?.canAct ?? false
            customSelected: root.customActive
            customEnabled: (root.service?.canAct ?? false) && root.identity?.mode !== "G-Mode" && !!root.service?.customPolicy?.available
            gmodeSelected: root.identity?.mode === "G-Mode"
            gmodeEnabled: root.service?.canAct ?? false
            supportedModes: root.service?.snapshot?.supported_modes ?? null
            onActivated: index => {
                if (model[index].value !== "custom") root.service.act("mode", model[index].value);
                else if (!root.customActive) root.service.act("custom", Policy.draft(root.service.customPolicy.saved, root.service.customPolicy.limits));
            }
            onGmodeActivated: root.requestGMode()
        }
    }
    Local.CpCard {
        objectName: "cpuCustom"
        visible: root.customActive
        title: "Custom"
        subtitle: "Power cap, temperature wall and fans, applied as you move them"
        icon: "tune"; shape: "softBurst"
        Local.AwccCustomControl {
            width: parent.width
            service: root.service
            curveHeight: 200
            onApplyRequested: policy => root.service.act("custom", policy)
        }
    }
    // Turbo and the live readings share a row when the window is wide.
    Grid {
        id: pair
        width: parent.width
        spacing: Theme.spacingM
        readonly property bool turboShown: root.tuningOn && !root.customActive
        columns: turboShown && width >= 860 ? 2 : 1
        readonly property real cell: (width - spacing * (columns - 1)) / columns
        function n(key) { return root.service?.sensorNumber?.(key) ?? null; }
        function m(key) { return root.service?.metricNumber?.(key) ?? null; }
        Local.CpCard {
            id: turboCard
            objectName: "cpuTurbo"
            width: pair.cell
            height: pair.columns === 2 ? Math.max(implicitHeight, liveCard.implicitHeight) : implicitHeight
            visible: pair.turboShown
            title: "CPU turbo"
            subtitle: "How far the cores may boost, and the limits they boost under"
            icon: "speed"; shape: "clover4"
            Local.AwccTurboControl { width: parent.width; service: root.service }
            Local.CpTiles {
                width: parent.width
                Local.CpTile { label: "Sustained power"; icon: "bolt"; value: pair.m("power_limit_w") === null ? null : Math.round(pair.m("power_limit_w")) + " W" }
                Local.CpTile { label: "Short boost power"; icon: "bolt"; value: pair.m("power_limit_short_w") === null ? null : Math.round(pair.m("power_limit_short_w")) + " W" }
                Local.CpTile { label: "Temperature wall"; icon: "thermostat"; value: pair.m("tcc_target_c") === null ? null : Math.round(pair.m("tcc_target_c")) + "°C" }
                Local.CpTile { label: "Turbo boost"; icon: "speed"; value: root.service?.snapshot?.turbo_boost === undefined || root.service?.snapshot?.turbo_boost === null ? null : root.service.snapshot.turbo_boost ? "Allowed" : "Off" }
            }
        }
        Local.CpCard {
            id: liveCard
            objectName: "cpuLive"
            width: pair.cell
            height: pair.columns === 2 && turboCard.visible ? Math.max(implicitHeight, turboCard.implicitHeight) : implicitHeight
            family: "primary"
            title: "Right now"
            subtitle: "The processor, live"
            icon: "chip"; shape: "cookie9"
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Theme.spacingL
                Local.CpGauge { width: 130; height: 130; label: "Temp"; unit: "°"; value: pair.n("cpu_temp")
                    color: Theme.onPrimaryContainer; textColor: Theme.onPrimaryContainer; labelColor: Theme.onPrimaryContainer; track: Theme.withAlpha(Theme.onPrimaryContainer, 0.2) }
                Local.CpGauge { width: 130; height: 130; label: "Load"; unit: "%"; value: pair.m("cpu_utilization_pct")
                    color: Theme.onPrimaryContainer; textColor: Theme.onPrimaryContainer; labelColor: Theme.onPrimaryContainer; track: Theme.withAlpha(Theme.onPrimaryContainer, 0.2) }
            }
            Local.CpTiles {
                ink: Theme.onPrimaryContainer
                width: parent.width
                Local.CpTile { label: "Package power"; icon: "bolt"; accent: Theme.onPrimaryContainer; value: pair.m("cpu_power_w") === null ? null : pair.m("cpu_power_w").toFixed(1) + " W" }
                Local.CpTile { label: "Clock"; icon: "speed"; accent: Theme.onPrimaryContainer; value: pair.m("cpu_avg_mhz") === null ? null : Math.round(pair.m("cpu_avg_mhz")) + " MHz" }
                Local.CpTile { label: "Memory"; icon: "memory_alt"; accent: Theme.onPrimaryContainer
                    value: pair.m("ram_used_gb") === null ? null : pair.m("ram_used_gb").toFixed(1) + " of " + Math.round(pair.m("ram_total_gb") ?? 0) + " GB" }
                Local.CpTile { label: "Whole laptop"; icon: "power"; accent: Theme.onPrimaryContainer; value: pair.m("platform_power_w") === null ? null : pair.m("platform_power_w").toFixed(1) + " W" }
            }
        }
    }
    Local.CpCard {
        objectName: "cpuTuning"
        title: "Tuning"
        subtitle: "Power limits, temperature wall, turbo and energy preference for each mode"
        icon: "memory"; shape: "gem"
        Local.AwccTuningView { width: parent.width; service: root.service }
    }
    Grid {
        id: trends
        objectName: "cpuTrends"
        width: parent.width
        spacing: Theme.spacingM
        columns: width >= 860 ? 2 : 1
        readonly property real cell: (width - spacing * (columns - 1)) / columns
        Local.CpTrend { width: trends.cell; service: root.service; title: "CPU temperature"; icon: "thermostat"; shape: "cookie9"; lo: 0; hi: 120; minSpan: 10
            specs: [{key: "cpu_temp", name: "CPU", color: Theme.primary, unit: "°"}] }
        Local.CpTrend { width: trends.cell; service: root.service; title: "Package power"; icon: "bolt"; shape: "puffy"; lo: 0; hi: 400; minSpan: 10
            specs: [{key: "cpu_power_w", name: "CPU", color: Theme.primary, unit: " W"}] }
    }
}
