import QtQuick
import qs.Common
import qs.DCommon.Widgets

// Desktop card: CPU and GPU power draw, with the CPU's cap and each chip's usage underneath.
Item {
    id: root
    property var controller: null
    property color contentColor: Theme.surfaceText
    readonly property bool gpuAsleep: controller?.gpuAsleep ?? false
    function metric(key) { return typeof controller?.metricNumber === "function" ? controller.metricNumber(key) : null; }
    readonly property real pad: Theme.spacingL

    Row {
        x: root.pad; y: root.pad
        width: root.width - root.pad * 2
        height: root.height - root.pad * 2
        Repeater {
            model: [
                {name: "CPU", watts: root.metric("cpu_power_w"), cap: root.metric("power_limit_w"), usage: root.metric("cpu_utilization_pct"), asleep: false},
                {name: "GPU", watts: root.metric("gpu_power_w"), cap: null, usage: root.metric("gpu_utilization_pct"), asleep: root.gpuAsleep}]
            Column {
                required property var modelData
                objectName: "desktopPower-" + modelData.name
                width: parent.width / 2
                spacing: Theme.spacingXXS
                StyledText { text: parent.modelData.name; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.Bold; color: Theme.withAlpha(root.contentColor, 0.78) }
                Row {
                    spacing: Theme.spacingXS
                    StyledText {
                        id: watts
                        objectName: "watts"
                        text: parent.parent.modelData.asleep ? "Asleep" : parent.parent.modelData.watts === null ? "–" : Math.round(parent.parent.modelData.watts)
                        font.pixelSize: parent.parent.modelData.asleep ? Theme.fontSizeXLarge : 40
                        font.weight: Font.Light
                        font.features: ({tnum: 1})
                        color: root.contentColor
                    }
                    StyledText { visible: !parent.parent.modelData.asleep; anchors.baseline: watts.baseline; text: "W"; font.pixelSize: Theme.fontSizeLarge; font.weight: Font.Bold; color: root.contentColor }
                }
                StyledText {
                    visible: !parent.modelData.asleep
                    text: [parent.modelData.cap !== null ? "of " + Math.round(parent.modelData.cap) + " W" : "",
                           parent.modelData.usage !== null ? Math.round(Math.min(100, parent.modelData.usage)) + "% busy" : ""].filter(s => s).join(" · ")
                    font.pixelSize: Theme.fontSizeSmall
                    font.features: ({tnum: 1})
                    color: Theme.withAlpha(root.contentColor, 0.72)
                }
            }
        }
    }
}
