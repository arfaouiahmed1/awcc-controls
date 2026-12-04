import QtQuick
import qs.Common
import qs.DCommon.Common as DC
import qs.DCommon.Widgets
import "." as Local

// One measured fact: crisp vector icon badge, quiet label, bold value.
Rectangle {
    id: root
    property string icon: ""
    property string label: ""
    property string value: ""
    property color accent: Theme.primary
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
        Rectangle {
            width: 28; height: 28; radius: 14
            color: Theme.withAlpha(root.accent, 0.16)
            Behavior on color { enabled: root.motionAllowed; DC.DColorAnim {} }
            anchors.verticalCenter: parent.verticalCenter
            Local.BarGlyph {
                id: vectorIcon
                anchors.centerIn: parent
                name: root.icon
                size: Theme.iconSizeSmall
                color: root.accent
                Behavior on color { enabled: root.motionAllowed; DC.DColorAnim {} }
            }
            DIcon {
                anchors.centerIn: parent
                visible: !vectorIcon.hasGlyph
                name: root.icon
                filled: true
                size: Theme.iconSizeSmall
                color: root.accent
                Behavior on color { enabled: root.motionAllowed; DC.DColorAnim {} }
            }
        }
        Column {
            id: textCol
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 28 - parent.spacing
            StyledText { width: parent.width; text: root.label; font.pixelSize: Theme.fontSizeXSmall; color: Theme.surfaceVariantText; Behavior on color { enabled: root.motionAllowed; DC.DColorAnim {} } elide: Text.ElideRight }
            StyledText { width: parent.width; text: root.value; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.Bold; font.features: ({tnum:1}); color: Theme.surfaceText; Behavior on color { enabled: root.motionAllowed; DC.DColorAnim {} } elide: Text.ElideRight }
        }
    }
}
