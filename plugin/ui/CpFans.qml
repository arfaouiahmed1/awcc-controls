import QtQuick
import qs.Common
import qs.DCommon.Widgets
import "../CustomPolicy.js" as Policy
import "." as Local

// Fans: both fans live, and in Custom the full-size curve editor for each.
Column {
    id: root
    required property var service
    property bool motionEnabled: true
    spacing: Theme.spacingM
    function n(key) { return service?.sensorNumber?.(key) ?? null; }
    function pct(rpm, max) { return rpm === null || !(max > 0) ? null : Math.min(100, rpm / max * 100); }
    readonly property var policy: service?.customPolicy ?? null
    readonly property bool curveReady: !!policy?.managed && !!policy?.fan_curve?.curve

    Row {
        id: live
        objectName: "fansLive"
        width: parent.width
        spacing: Theme.spacingM
        Repeater {
            model: [{key: "cpu", name: "CPU fan", box: Theme.primaryContainer, on: Theme.onPrimaryContainer, reverse: false}, {key: "gpu", name: "GPU fan", box: Theme.tertiaryContainer, on: Theme.onTertiaryContainer, reverse: true}]
            Rectangle {
                id: fanCard
                required property var modelData
                readonly property var rpm: root.n(modelData.key + "_rpm")
                readonly property var max: root.n(modelData.key + "_max_rpm")
                width: (live.width - live.spacing) / 2
                height: 230
                radius: 40
                color: modelData.box
                Local.AwccFanDial {
                    x: 22; anchors.verticalCenter: parent.verticalCenter
                    width: 150; height: 150
                    rpm: fanCard.rpm
                    reverse: fanCard.modelData.reverse
                    accent: fanCard.modelData.on
                    showArc: true
                    progress: fanCard.max > 0 && fanCard.rpm !== null ? Math.min(1, fanCard.rpm / fanCard.max) : 0
                    motionEnabled: root.motionEnabled
                }
                Column {
                    x: 190; anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 210
                    spacing: 2
                    StyledText { text: fanCard.modelData.name; color: fanCard.modelData.on; opacity: 0.8; font.weight: Font.Medium }
                    StyledText {
                        text: fanCard.rpm === null ? "–" : String(fanCard.rpm)
                        font.pixelSize: Theme.fontSizeXLarge * 1.9
                        font.weight: Font.Black
                        font.variableAxes: ({wght: 900, wdth: 85})
                        font.features: ({tnum: 1})
                        color: fanCard.modelData.on
                    }
                    StyledText {
                        visible: fanCard.rpm !== null && fanCard.rpm > 0
                        text: "rpm" + (fanCard.max > 0 ? " · " + Math.round(Math.min(100, fanCard.rpm / fanCard.max * 100)) + "% of " + Math.round(fanCard.max) : "")
                        color: fanCard.modelData.on
                        opacity: 0.8
                        font.features: ({tnum: 1})
                    }
                }
            }
        }
    }
    // What the fans are answering to.
    Local.CpTiles {
        objectName: "fansHeat"
        width: parent.width
        Local.CpTile { label: "CPU temperature"; icon: "thermostat"; value: root.n("cpu_temp") === null ? null : Math.round(root.n("cpu_temp")) + "°C" }
        Local.CpTile { label: "GPU temperature"; icon: "thermostat"; accent: Theme.tertiary; value: root.n("gpu_temp") === null ? null : Math.round(root.n("gpu_temp")) + "°C" }
        Local.CpTile { label: "CPU VRM"; icon: "memory"; value: root.n("cpu_vr_temp") === null ? null : Math.round(root.n("cpu_vr_temp")) + "°C" }
        Local.CpTile { label: "Ambient"; icon: "air"; accent: Theme.secondary; value: root.n("ambient_temp") === null ? null : Math.round(root.n("ambient_temp")) + "°C" }
    }
    Local.CpCard {
        objectName: "fansCurve"
        title: "Fan settings"
        subtitle: root.curveReady ? "Dell's curve, a fixed offset, or a curve you drag, for each fan" : "Your own fan settings run in Custom mode"
        icon: "tune"; shape: "cookie9"
        Local.AwccFanCurve {
            visible: root.curveReady
            width: parent.width
            service: root.service
            fanCurve: root.policy?.fan_curve ?? null
            wall: root.policy?.saved?.target_c ?? null
            graphHeight: 260
        }
        DButton {
            visible: !root.curveReady
            text: root.service?.tuningOn ? "Switch to Custom" : "Turn on CPU tuning on the CPU page to use Custom"
            variant: "tonal"
            enabled: !!root.service?.tuningOn && !!root.policy?.available && (root.service?.canAct ?? false)
            onClicked: root.service.act("custom", Policy.draft(root.policy.saved, root.policy.limits))
        }
    }
    Grid {
        id: trends
        objectName: "fansTrends"
        width: parent.width
        spacing: Theme.spacingM
        columns: width >= 860 ? 2 : 1
        readonly property real cell: (width - spacing * (columns - 1)) / columns
        Local.CpTrend { width: trends.cell; service: root.service; title: "Fan speed"; icon: "mode_fan"; shape: "softBurst"; lo: 0; hi: 100; minSpan: 20
            specs: [{key: "cpu_rpm", name: "CPU", color: Theme.primary, unit: "%", rpmMax: "cpu_max_rpm"}, {key: "gpu_rpm", name: "GPU", color: Theme.tertiary, unit: "%", rpmMax: "gpu_max_rpm"}] }
        Local.CpTrend { width: trends.cell; service: root.service; title: "What they answer to"; icon: "thermostat"; shape: "cookie9"; lo: 0; hi: 120; minSpan: 10
            specs: [{key: "cpu_temp", name: "CPU", color: Theme.primary, unit: "°"}, {key: "gpu_temp", name: "GPU", color: Theme.tertiary, unit: "°"}] }
    }
}
