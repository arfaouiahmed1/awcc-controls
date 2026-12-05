import QtQuick
import Quickshell.Services.UPower
import qs.Common
import qs.DCommon.Widgets
import qs.Services
import "." as Local

// Power: modes that follow the charger, and the link to the power-profile buttons in DMS.
Column {
    id: root
    required property var service
    function watts(key) { const v = service?.metricNumber?.(key) ?? null; return v === null ? null : v.toFixed(1) + " W"; }
    property var settings: ({})
    property var pluginService: null
    spacing: Theme.spacingM
    readonly property int columns: width >= 860 ? 2 : 1
    readonly property real cell: (width - spacing * (columns - 1)) / columns
    function value(key) { return settings[key] ?? "off"; }
    function save(key, value) { root.pluginService?.savePluginData?.("awccControls", key, value); }
    readonly property var rows: [
        {key: "onBatteryMode", label: "On battery", description: "Switch to this mode when you unplug.", choices: [{label: "Don't switch", value: "off"}, {label: "Battery Saver", value: "battery"}, {label: "Quiet", value: "quiet"}, {label: "Balanced", value: "balanced"}]},
        {key: "onAcMode", label: "Plugged in", description: "Switch to this mode when you plug in.", choices: [{label: "Don't switch", value: "off"}, {label: "Quiet", value: "quiet"}, {label: "Balanced", value: "balanced"}, {label: "Performance", value: "performance"}]},
        {key: "powerProfileSync", label: "Sync with power profile", description: "Link thermal modes to the power saver, balanced and performance profiles in DMS.", choices: [{label: "Off", value: "off"}, {label: "Both ways", value: "both"}, {label: "Profile changes the mode", value: "from_profile"}, {label: "Mode changes the profile", value: "to_profile"}]}
    ]

    Grid {
        width: parent.width
        spacing: root.spacing
        columns: root.columns
        Local.CpCard {
            id: nowCard
            objectName: "powerNow"
            width: root.cell
            height: root.columns === 2 ? Math.max(implicitHeight, rulesCard.implicitHeight) : implicitHeight
            family: "primary"
            title: BatteryService.isPluggedIn ? "Plugged in" : "On battery"
            subtitle: BatteryService.batteryAvailable ? "Battery " + Math.round(BatteryService.batteryLevel) + "%" + (BatteryService.isCharging ? ", charging" : "") : "No battery"
            icon: BatteryService.isPluggedIn ? "power" : "battery_full"; shape: "puffy"
            Local.CpGauge {
                visible: BatteryService.batteryAvailable
                anchors.horizontalCenter: parent.horizontalCenter
                width: 200; height: 200
                value: BatteryService.batteryLevel; unit: "%"; label: BatteryService.isCharging ? "Charging" : "Battery"
                color: Theme.onPrimaryContainer; textColor: Theme.onPrimaryContainer; labelColor: Theme.onPrimaryContainer
                track: Theme.withAlpha(Theme.onPrimaryContainer, 0.2)
            }
            Local.CpTiles {
                ink: Theme.onPrimaryContainer
                width: parent.width
                Local.CpTile { label: "Thermal mode"; icon: "mode_fan"; value: root.service?.displayIdentity?.mode ?? null }
                Local.CpTile { label: "CPU package"; icon: "bolt"; value: root.watts("cpu_power_w") }
                Local.CpTile { label: "GPU"; icon: "bolt"; accent: Theme.onPrimaryContainer; value: root.service?.gpuAsleep ? "Asleep" : root.watts("gpu_power_w") }
                Local.CpTile { label: "Whole laptop"; icon: "power"; accent: Theme.onPrimaryContainer; value: root.watts("platform_power_w") }
            }
        }
        Local.CpCard {
            id: rulesCard
            objectName: "powerRules"
            width: root.cell
            height: root.columns === 2 ? Math.max(implicitHeight, nowCard.implicitHeight) : implicitHeight
            title: "Automatic switching"
            subtitle: "A switch pauses the fans and keyboard for a moment"
            icon: "autorenew"; shape: "clover4"
            Column {
                width: parent.width
                spacing: 2
                Repeater {
                    model: root.rows
                    Local.AwccSettingRow {
                        required property var modelData
                        required property int index
                        width: parent.width
                        settingKey: modelData.key
                        label: modelData.label
                        description: modelData.description
                        kind: "select"
                        choices: modelData.choices
                        value: root.value(modelData.key)
                        first: index === 0
                        last: index === root.rows.length - 1
                        onUserEdited: value => root.save(modelData.key, value)
                    }
                }
            }
        }
    }
    Local.CpTrend { width: root.width; service: root.service; title: "Power draw"; icon: "bolt"; shape: "puffy"; lo: 0; hi: 400; minSpan: 10
        specs: [{key: "cpu_power_w", name: "CPU", color: Theme.primary, unit: " W"}, {key: "gpu_power_w", name: "GPU", color: Theme.tertiary, unit: " W"}, {key: "igpu_power_w", name: "iGPU", color: Theme.secondary, unit: " W"}] }
}
