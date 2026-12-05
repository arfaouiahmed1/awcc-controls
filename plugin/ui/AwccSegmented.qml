import QtQuick
import qs.Common
import qs.DCommon.Common as DC
import qs.DCommon.Widgets

// A small pill switch for the hero's corner: icons or short words, with the selection sliding between them.
Rectangle {
    id: root
    // [{value, name, icon?, text?}]: name is what a screen reader says.
    property var options: []
    property string value: ""
    property color contentColor: Theme.surfaceText
    property color containerColor: Theme.surfaceContainer
    property bool motionEnabled: true
    signal picked(string value)
    readonly property bool animOk: motionEnabled && visible && !DC.Style.reduceMotion && DC.Style.currentAnimationSpeed !== DC.Style.AnimationSpeed.None
    readonly property int chosen: Math.max(0, options.findIndex(o => o.value === value))
    implicitWidth: row.implicitWidth + 4
    implicitHeight: 26
    radius: height / 2
    color: Theme.withAlpha(contentColor, 0.14)
    Behavior on color { enabled: root.animOk; DC.DColorAnim {} }

    Rectangle {
        objectName: "segmentSelection"
        // itemAt (with count as a dependency) updates once the delegates exist; row.children could be read too early.
        readonly property Item target: segments.count > 0 ? segments.itemAt(root.chosen) : null
        x: 2 + (target?.x ?? 0)
        y: 2
        width: target?.width ?? 0
        height: parent.height - 4
        radius: height / 2
        color: root.contentColor
        Behavior on x { enabled: root.animOk; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        Behavior on width { enabled: root.animOk; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
    }
    Row {
        id: row
        x: 2
        anchors.verticalCenter: parent.verticalCenter
        Repeater {
            id: segments
            model: root.options
            Item {
                required property var modelData
                required property int index
                readonly property bool selected: index === root.chosen
                objectName: "segment_" + modelData.value
                width: modelData.icon ? 30 : label.implicitWidth + Theme.spacingS * 2
                height: 22
                Accessible.role: Accessible.RadioButton
                Accessible.name: modelData.name
                Accessible.checked: selected
                DIcon {
                    visible: !!modelData.icon
                    anchors.centerIn: parent
                    name: modelData.icon ?? ""
                    size: 15
                    color: parent.selected ? root.containerColor : root.contentColor
                    Behavior on color { enabled: root.animOk; DC.DColorAnim {} }
                }
                StyledText {
                    id: label
                    visible: !modelData.icon
                    anchors.centerIn: parent
                    text: modelData.text ?? ""
                    font.pixelSize: Theme.fontSizeXSmall
                    font.weight: Font.DemiBold
                    color: parent.selected ? root.containerColor : root.contentColor
                    Behavior on color { enabled: root.animOk; DC.DColorAnim {} }
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: if (!parent.selected) root.picked(parent.modelData.value)
                }
            }
        }
    }
}
