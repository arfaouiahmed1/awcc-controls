import QtQuick
import qs.Common
import qs.DCommon.Common as DC
import qs.DCommon.Widgets

// Several related on/off options as one tidy row of toggle chips (instead of a tall list of switches).
Rectangle {
    id: root
    required property string label
    property string description: ""
    property var chips: []          // [{key, label}]
    property var values: ({})       // key -> bool
    property bool first: false
    property bool last: false
    signal toggled(string key, bool value)
    readonly property real pad: Theme.spacingM
    color: Theme.surfaceContainer
    topLeftRadius: first ? DC.Style.groupedListOuterRadius : DC.Style.groupedListInnerRadius
    topRightRadius: topLeftRadius
    bottomLeftRadius: last ? DC.Style.groupedListOuterRadius : DC.Style.groupedListInnerRadius
    bottomRightRadius: bottomLeftRadius
    implicitHeight: column.height + pad * 2
    height: implicitHeight
    Column {
        id: column
        x: root.pad; y: root.pad
        width: parent.width - root.pad * 2
        spacing: Theme.spacingXS
        StyledText { width: parent.width; text: root.label; font.weight: Font.DemiBold; font.pixelSize: Theme.fontSizeMedium; wrapMode: Text.WordWrap }
        StyledText { width: parent.width; visible: root.description !== ""; text: root.description; font.pixelSize: Theme.fontSizeSmall; color: Theme.surfaceVariantText; wrapMode: Text.WordWrap }
        Flow {
            width: parent.width
            spacing: Theme.spacingXS
            Repeater {
                model: root.chips
                delegate: Rectangle {
                    id: chip
                    required property var modelData
                    readonly property bool on: root.values[modelData.key] === true
                    height: 40
                    width: chipLabel.implicitWidth + (on ? checkIcon.width + 6 : 0) + Theme.spacingM * 2
                    radius: on ? 20 : DC.Style.shapeMorph ? 12 : DC.Style.cornerRadiusL
                    color: on ? Theme.secondaryContainer : Theme.surfaceContainerHigh
                    opacity: root.enabled ? 1 : 0.5
                    readonly property bool animOk: !DC.Style.reduceMotion && DC.Style.currentAnimationSpeed !== DC.Style.AnimationSpeed.None
                    Behavior on radius { enabled: chip.animOk; NumberAnimation { duration: 240; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }
                    Behavior on color { enabled: chip.animOk; ColorAnimation { duration: 160 } }
                    Behavior on width { enabled: chip.animOk; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    Accessible.role: Accessible.CheckBox
                    Accessible.name: modelData.label
                    Accessible.checked: on
                    Accessible.focusable: true
                    activeFocusOnTab: true
                    Keys.onPressed: event => { if (event.key === Qt.Key_Space || event.key === Qt.Key_Return) { chip.flip(); event.accepted = true; } }
                    function flip() { if (root.enabled) root.toggled(modelData.key, !on); }
                    border.width: activeFocus ? 2 : 0
                    border.color: Theme.primary
                    Row {
                        anchors.centerIn: parent
                        spacing: 6
                        DIcon { id: checkIcon; visible: chip.on; name: "check"; size: Theme.iconSizeSmall; color: Theme.onSecondaryContainer; anchors.verticalCenter: parent.verticalCenter }
                        StyledText { id: chipLabel; text: modelData.label; font.pixelSize: Theme.fontSizeSmall; font.weight: chip.on ? Font.DemiBold : Font.Medium; color: chip.on ? Theme.onSecondaryContainer : Theme.surfaceVariantText; anchors.verticalCenter: parent.verticalCenter }
                    }
                    MouseArea { anchors.fill: parent; enabled: root.enabled; cursorShape: Qt.PointingHandCursor; onClicked: { chip.forceActiveFocus(Qt.MouseFocusReason); chip.flip(); } }
                }
            }
        }
    }
}
