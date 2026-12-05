import QtQuick
import Quickshell.Io
import qs.Common
import qs.DCommon.Widgets
import "." as Local

// Health: drives, battery wear and what the plugin depends on. Everything here is read without root.
Column {
    id: root
    required property var service
    property bool active: false
    property var report: null
    spacing: Theme.spacingM
    function gb(bytes) { return bytes >= 1e12 ? (bytes / 1e12).toFixed(1) + " TB" : Math.round(bytes / 1e9) + " GB"; }
    function yes(ok) { return ok ? "Ready" : "Missing"; }

    Process {
        id: probe
        command: [root.service?.executable ?? "awcc-controls", "health"]
        stdout: StdioCollector { onStreamFinished: { try { root.report = JSON.parse(text); } catch (e) { root.report = null; } } }
    }
    Timer { interval: 60000; repeat: true; triggeredOnStart: true; running: root.active; onTriggered: if (!probe.running) probe.running = true }

    // Drive and battery sit side by side when the window is wide.
    Grid {
        id: pair
        width: parent.width
        spacing: Theme.spacingM
        columns: width >= 860 && (root.report?.drives ?? []).length <= 1 && !!root.report?.battery ? 2 : 1
        readonly property real cell: (width - spacing * (columns - 1)) / columns
    Column {
        width: pair.cell
        visible: (root.report?.drives ?? []).length > 0
        spacing: Theme.spacingM
    Repeater {
        model: root.report?.drives ?? []
        Local.CpCard {
            width: pair.cell
            height: pair.columns === 2 ? Math.max(implicitHeight, batteryCard.implicitHeight) : implicitHeight
            family: "primary"
            required property var modelData
            readonly property var d: modelData
            readonly property int life: d.percent_used === null || d.percent_used === undefined ? -1 : Math.max(0, 100 - d.percent_used)
            objectName: "drive"
            title: d.model ?? "Drive"
            subtitle: (d.size_bytes ? root.gb(d.size_bytes) + " · " : "") + (d.kind === "nvme" ? "NVMe" : d.kind === "ata" ? "SATA" : "Drive")
                + ((d.warnings ?? []).length ? " · warning: " + d.warnings.join(", ") : d.failing ? " · failing" : "")
            icon: "storage"; shape: "cookie6"
            accent: life >= 0 && life < 20 || (d.warnings ?? []).length || d.failing ? Theme.error : Theme.onPrimaryContainer
            Grid {
                id: driveBody
                width: parent.width
                spacing: Theme.spacingL
                // Beside the tiles when there's room for two tile columns, else above them.
                readonly property bool stacked: width < 132 + spacing + 480
                columns: stacked ? 1 : 2
                horizontalItemAlignment: Grid.AlignHCenter
                Local.CpGauge {
                    visible: life >= 0
                    width: 132; height: 132
                    value: life; unit: "%"; label: "Life left"
                    color: life < 20 ? Theme.error : Theme.onPrimaryContainer; textColor: Theme.onPrimaryContainer; labelColor: Theme.onPrimaryContainer
                    track: Theme.withAlpha(Theme.onPrimaryContainer, 0.2)
                }
                Local.CpTiles {
                    ink: Theme.onPrimaryContainer
                    width: driveBody.stacked || life < 0 ? driveBody.width : driveBody.width - 132 - driveBody.spacing
                    Local.CpTile { label: "Temperature"; icon: "thermostat"; value: d.temp_c === null || d.temp_c === undefined ? null : d.temp_c + "°C" }
                    Local.CpTile { label: "Powered on"; icon: "schedule"; value: d.power_on_hours === null || d.power_on_hours === undefined ? null : Math.round(d.power_on_hours).toLocaleString(Qt.locale(), "f", 0) + " h" }
                    Local.CpTile { label: "Written"; icon: "edit"; value: d.written_bytes ? root.gb(d.written_bytes) : null }
                    Local.CpTile { label: "Spare"; icon: "shield"; value: d.spare_pct === null || d.spare_pct === undefined ? null : d.spare_pct + "%" }
                    Local.CpTile { label: "Media errors"; icon: "error"; value: d.media_errors === null || d.media_errors === undefined ? null : String(d.media_errors) }
                    Local.CpTile { label: "Unsafe shutdowns"; icon: "power_off"; value: d.unsafe_shutdowns === null || d.unsafe_shutdowns === undefined ? null : String(d.unsafe_shutdowns) }
                }
            }
        }
    }
    }
    Local.CpCard {
        id: batteryCard
        objectName: "battery"
        width: pair.cell
        height: pair.columns === 2 ? Math.max(implicitHeight, pair.children[0].implicitHeight) : implicitHeight
        family: "secondary"
        readonly property var b: root.report?.battery ?? null
        visible: !!b
        title: "Battery"
        subtitle: b?.health_pct ? "Holds " + b.health_pct + "% of the charge it held when new" : ""
        icon: "battery_full"; shape: "puffy"
        accent: (b?.health_pct ?? 100) < 60 ? Theme.error : Theme.onSecondaryContainer
        Grid {
            id: batteryBody
            width: parent.width
            spacing: Theme.spacingL
            readonly property bool stacked: width < 132 + spacing + 480
            columns: stacked ? 1 : 2
            horizontalItemAlignment: Grid.AlignHCenter
            Local.CpGauge {
                visible: !!batteryCard.b?.health_pct
                width: 132; height: 132
                value: batteryCard.b?.health_pct ?? null; unit: "%"; label: "Health"
                color: Theme.onSecondaryContainer; textColor: Theme.onSecondaryContainer; labelColor: Theme.onSecondaryContainer
                track: Theme.withAlpha(Theme.onSecondaryContainer, 0.2)
            }
        Local.CpTiles {
            ink: Theme.onSecondaryContainer
            width: batteryBody.stacked || !batteryCard.b?.health_pct ? batteryBody.width : batteryBody.width - 132 - batteryBody.spacing
            Local.CpTile { label: "Charge"; icon: "battery_full"; value: batteryCard.b?.charge_pct === null || batteryCard.b?.charge_pct === undefined ? null : batteryCard.b.charge_pct + "%" + (batteryCard.b.status ? " · " + batteryCard.b.status.toLowerCase() : "") }
            Local.CpTile { label: "Full charge"; icon: "battery_full"; value: batteryCard.b?.full_wh ? batteryCard.b.full_wh + " of " + batteryCard.b.design_wh + " Wh" : null }
            Local.CpTile { label: "Stops charging at"; icon: "power"; value: batteryCard.b?.charge_limit_pct ? batteryCard.b.charge_limit_pct + "%" : null }
            Local.CpTile { label: "Charge cycles"; icon: "autorenew"; value: batteryCard.b?.cycles > 0 ? String(batteryCard.b.cycles) : null }
            Local.CpTile { label: "Temperature"; icon: "thermostat"; value: batteryCard.b?.temp_c ? batteryCard.b.temp_c + "°C" : null }
            Local.CpTile { label: "Voltage"; icon: "bolt"; value: batteryCard.b?.voltage_v ? batteryCard.b.voltage_v.toFixed(2) + " V" : null }
            Local.CpTile { label: "Cell"; icon: "info"; value: [batteryCard.b?.maker, batteryCard.b?.chemistry].filter(v => !!v).join(" · ") || null }
            Local.CpTile { label: "Made"; icon: "schedule"; value: batteryCard.b?.made ?? null }
        }
        }
    }
    }
    Local.CpCard {
        objectName: "system"
        title: "System"
        subtitle: root.report ? "Kernel " + (root.report.kernel ?? "unknown") : "Reading…"
        icon: "verified"; shape: "gem"
        Local.CpTiles {
            width: parent.width
            Local.CpTile { label: "Backend"; icon: "terminal"; value: root.service?.healthy ? "Responding" : "Not responding"; accent: root.service?.healthy ? Theme.primary : Theme.error }
            Local.CpTile { label: "AWCC"; icon: "deployed_code"; value: root.report ? root.yes(root.report.awcc) : null; accent: root.report?.awcc === false ? Theme.error : Theme.primary }
            Local.CpTile { label: "acpi_call module"; icon: "extension"; value: root.report ? (root.report.acpi_call ? "Loaded" : "Not loaded") : null; accent: root.report?.acpi_call === false ? Theme.error : Theme.primary }
            Local.CpTile { label: "alienware-wmi driver"; icon: "extension"; value: root.report ? (root.report.alienware_wmi ? "Loaded" : "Not loaded") : null }
            Local.CpTile { label: "CPU tuning"; icon: "memory"; value: root.service?.tuningOn ? "On" : "Off" }
            Local.CpTile { label: "Last error"; icon: "error"; accent: Theme.error; value: root.service?.error || null }
        }
    }
}
