import QtQuick
import qs.Common
import qs.DCommon.Widgets
import qs.DCommon.Common as DC
import "." as Local

// A reading tile: shape icon, label and value. Hidden while its value is unknown.
Rectangle {
    id: root
    property string label: ""
    property var value: null
    property string icon: "info"
    property string shape: "cookie6"
    property color accent: Theme.primary
    visible: value !== null && value !== undefined && value !== ""
    readonly property bool motionOk: !DC.Style.reduceMotion && DC.Style.currentAnimationSpeed !== DC.Style.AnimationSpeed.None
    // A tile that gains a reading fades in instead of popping.
    onVisibleChanged: { if (parent && parent.fit) parent.fit(); if (visible && motionOk) fadeIn.restart(); }
    NumberAnimation { id: fadeIn; target: root; property: "opacity"; from: 0; to: 1; duration: 240; easing.type: Easing.OutCubic }
    Behavior on color { enabled: root.motionOk; ColorAnimation { duration: 400 } }
    height: 68
    radius: 22
    // The ink is the text colour of the card the tile sits on; the tile is a faint wash of it.
    property color ink: Theme.surfaceText
    property color labelColor: Theme.withAlpha(ink, 0.72)
    property color valueColor: ink
    color: Theme.withAlpha(ink, 0.10)
    Row {
        x: 14; anchors.verticalCenter: parent.verticalCenter
        width: parent.width - 28
        spacing: Theme.spacingS
        Local.ShapeIcon { icon: root.icon; shape: root.shape; size: 36; color: root.accent; anchors.verticalCenter: parent.verticalCenter }
        Column {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 44
            StyledText { width: parent.width; text: root.label; font.pixelSize: Theme.fontSizeSmall; color: root.labelColor; elide: Text.ElideRight }
            StyledText { width: parent.width; text: String(root.value ?? ""); font.pixelSize: Theme.fontSizeLarge; font.weight: Font.Bold; color: root.valueColor; font.features: ({tnum: 1}); elide: Text.ElideRight; wrapMode: Text.NoWrap; maximumLineCount: 1 }
        }
    }
}
