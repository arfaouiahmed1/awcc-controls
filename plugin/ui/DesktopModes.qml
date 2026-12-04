import QtQuick
import qs.Common
import qs.DCommon.Widgets
import "../Presentation.js" as Presentation
import "." as Local

// Desktop card: the confirmed thermal mode, and one tap to switch to another preset.
Item {
    id: root
    property var controller: null
    property color contentColor: Theme.surfaceText
    readonly property string mode: controller?.displayIdentity?.mode ?? ""
    readonly property bool canAct: controller?.canAct ?? false
    readonly property var presets: [
        {mode: "Battery Saver", key: "battery"}, {mode: "Quiet", key: "quiet"},
        {mode: "Balanced", key: "balanced"}, {mode: "Performance", key: "performance"}]
    readonly property real pad: Theme.spacingL

    Column {
        x: root.pad; y: root.pad
        width: root.width - root.pad * 2
        spacing: Theme.spacingM
        Row {
            spacing: Theme.spacingS
            Local.ShapeIcon {
                mode: root.mode || "Balanced"
                size: 36
                color: root.mode ? Presentation.modeTone(root.mode, Theme) : Theme.withAlpha(root.contentColor, 0.5)
                anchors.verticalCenter: parent.verticalCenter
            }
            StyledText {
                objectName: "desktopModeName"
                text: root.mode || "Unknown"
                font.pixelSize: Theme.fontSizeXLarge
                font.weight: Font.Bold
                color: root.contentColor
                anchors.verticalCenter: parent.verticalCenter
            }
        }
        Row {
            id: tiles
            spacing: Theme.spacingS
            Repeater {
                model: root.presets
                Item {
                    id: tile
                    required property var modelData
                    readonly property bool on: root.mode === modelData.mode
                    objectName: "desktopMode-" + modelData.key
                    width: 44; height: 44
                    Local.ShapeIcon {
                        anchors.centerIn: parent
                        mode: tile.modelData.mode
                        size: tile.on ? 44 : 38
                        filled: tile.on
                        color: Presentation.modeTone(tile.modelData.mode, Theme)
                        container: tile.on ? Theme.withAlpha(color, 0.32) : Theme.withAlpha(root.contentColor, 0.1)
                        Behavior on size { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
                    }
                    MouseArea {
                        anchors.fill: parent
                        enabled: root.canAct && !tile.on
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.controller.act("mode", tile.modelData.key)
                    }
                    Accessible.role: Accessible.Button
                    Accessible.name: modelData.mode
                }
            }
        }
    }
}
