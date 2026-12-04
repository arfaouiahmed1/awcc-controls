import QtQuick
import qs.Common
import qs.DCommon.Widgets
import qs.DCommon.Common as DC
import "." as Local

DCard {
    id: root
    required property string device
    required property var service
    property var settings: ({})
    readonly property bool cpu: device === "cpu"
    readonly property var temperature: service?.sensorNumber(device + "_temp") ?? null
    readonly property var rpm: service?.sensorNumber(device + "_rpm") ?? null
    readonly property var gpuUsage: cpu ? null : service?.metricNumber("gpu_utilization_pct") ?? null
    readonly property bool showUtilization: settings?.showGpuUtilization ?? true
    readonly property bool showPowerLine: settings?.showPowerLine ?? true
    readonly property color metricColor: settings?.accentRole === "secondary" ? Theme.secondary : settings?.accentRole === "tertiary" ? Theme.tertiary : Theme.primary
    readonly property bool motionOk: settings?.motionMode !== "reduced" && !DC.Style.reduceMotion
    property alias phase: tacho.phase
    implicitHeight: Math.max(Theme.spacingXL * 5 + Theme.spacingL, details.implicitHeight + pad * 2)
    height: implicitHeight
    pad: Theme.spacingM
    restRadius: Theme.cornerRadiusXL
    border.width: 0
    Accessible.name: (cpu ? "CPU" : "GPU") + " temperature and power" + (root.rpm === null ? ", fan speed unavailable" : ", fan " + root.rpm + " RPM")

    Local.DellFanDial {
        id: tacho
        objectName: "tachoPlate"
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        width: Theme.iconSize * 3 + Theme.spacingXS
        height: width
        rpm: root.rpm
        reverse: root.cpu
        accent: root.metricColor
        motionEnabled: root.motionOk
    }
    Column {
        id: details
        anchors.left: tacho.right
        anchors.leftMargin: Theme.spacingL
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.spacingXXS
        StyledText {
            text: root.cpu ? "CPU" : "GPU"
            font.pixelSize: Theme.fontSizeSmall
            font.weight: Font.DemiBold
            color: Theme.surfaceVariantText
        }
        Row {
            width: parent.width
            spacing: Theme.spacingXXS
            StyledText {
                objectName: "temperatureValue"
                text: root.temperature === null ? "Unavailable" : String(root.temperature)
                width: Math.min(implicitWidth, parent.width - unit.implicitWidth)
                font.pixelSize: root.temperature === null ? Theme.fontSizeLarge : Theme.fontSizeDisplay
                font.weight: Font.DemiBold
                minimumPixelSize: Theme.fontSizeSmall
                fontSizeMode: Text.HorizontalFit
                color: Theme.surfaceText
            }
            StyledText {
                id: unit
                text: root.temperature === null ? "" : "°C"
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Theme.spacingXS
                font.pixelSize: Theme.fontSizeMedium
                color: Theme.surfaceVariantText
            }
        }
        StyledText {
            objectName: "fanValue"
            width: parent.width
            text: "Fan " + (root.service?.sensorValue(root.device + "_rpm", " rpm") ?? "Unavailable")
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceVariantText
            elide: Text.ElideRight
            Accessible.name: text
        }
        StyledText {
            objectName: "usageValue"
            visible: !root.cpu && root.showUtilization
            width: parent.width
            text: "Utilization " + (root.gpuUsage === null ? "unavailable" : Math.round(root.gpuUsage) + "%")
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceVariantText
            elide: Text.ElideRight
            Accessible.name: text
        }
        StyledText {
            objectName: "powerValue"
            visible: root.showPowerLine
            width: parent.width
            text: root.cpu ? "Package " + (root.service?.metricValue("cpu_power_w", " W") ?? "Unavailable") : "Power " + (root.service?.metricValue("gpu_power_w", " W") ?? "Unavailable") + " · VRAM " + (root.service?.metricValue("gpu_vram_used_mb", " MiB") ?? "Unavailable")
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceVariantText
            elide: Text.ElideRight
            Accessible.name: text
            StateLayer {
                acceptedButtons: Qt.NoButton
                cursorShape: Qt.ArrowCursor
                stateColor: "transparent"
                enableRipple: false
                tooltipText: parent.text
            }
        }
    }
}
