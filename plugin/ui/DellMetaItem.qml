import QtQuick
import qs.Common
import qs.DCommon.Widgets

Row {
    id: root
    property string icon: ""
    property string label: ""
    property string value: ""
    readonly property string text: label + " " + value
    spacing: Theme.spacingXS
    DIcon { name: root.icon; size: Theme.iconSizeSmall; color: Theme.surfaceVariantText; anchors.verticalCenter: parent.verticalCenter }
    StyledText { text: root.label; font.pixelSize: Theme.fontSizeSmall; color: Theme.surfaceVariantText; anchors.verticalCenter: parent.verticalCenter }
    StyledText { text: root.value; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.DemiBold; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
}
