import QtQuick
import qs.Common
import qs.DCommon.Common as DC
import qs.DCommon.Widgets
import "." as Local

// One measured fact: icon on an M3 shape, quiet label, bold value.
Rectangle {
    id: root
    property string icon: ""
    property string label: ""
    property string value: ""
    property color accent: Theme.primary
    // One letter on the icon's corner, "i" or "d", when the laptop has both an integrated and a discrete GPU.
    property string badge: ""
    readonly property string text: label + " " + value
    readonly property bool motionAllowed: !DC.Style.reduceMotion && DC.Style.currentAnimationSpeed !== DC.Style.AnimationSpeed.None
    implicitHeight: Math.max(46, textCol.implicitHeight + Theme.spacingXS * 2)
    height: implicitHeight
    radius: DC.Style.cornerRadiusL
    color: Theme.surfaceContainerHigh
    Behavior on color { enabled: root.motionAllowed; DC.DColorAnim {} }
    border.width: 1
    border.color: Theme.withAlpha(root.accent, 0.14)
    Behavior on border.color { enabled: root.motionAllowed; DC.DColorAnim {} }
    Row {
        anchors.verticalCenter: parent.verticalCenter
        x: Theme.spacingS
        width: parent.width - Theme.spacingS * 2
        spacing: Theme.spacingS
        // The icon sits on its M3 Expressive shape, like everywhere else in the plugin.
        Local.ShapeIcon {
            objectName: "statIcon"
            glyph: root.icon
            size: 30
            glyphScale: 0.56
            color: root.accent
            anchors.verticalCenter: parent.verticalCenter
            Rectangle {
                objectName: "statBadge"
                visible: root.badge !== ""
                x: parent.width - width * 0.7; y: parent.height - height * 0.8
                width: 17; height: 17; radius: 8.5
                color: root.accent
                border.width: 1.5
                border.color: Theme.surfaceContainerHigh
                StyledText {
                    anchors.centerIn: parent
                    text: root.badge
                    font.pixelSize: 11
                    font.weight: Font.Black
                    color: Theme.surfaceContainerHigh
                }
            }
        }
        Column {
            id: textCol
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 30 - parent.spacing
            StyledText { width: parent.width; text: root.label; font.pixelSize: Theme.fontSizeXSmall; color: Theme.surfaceVariantText; Behavior on color { enabled: root.motionAllowed; DC.DColorAnim {} } elide: Text.ElideRight }
            StyledText { width: parent.width; text: root.value; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.Bold; font.features: ({tnum:1}); color: Theme.surfaceText; Behavior on color { enabled: root.motionAllowed; DC.DColorAnim {} } elide: Text.ElideRight }
        }
    }
}
