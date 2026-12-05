import QtQuick
import qs.Common
import qs.DCommon.Widgets
import qs.DCommon.Common as DC
import "." as Local

// A Control Panel card: a shape icon and a title over its content.
Rectangle {
    id: root
    property string title: ""
    property string subtitle: ""
    property string icon: ""
    property string shape: "cookie6"
    // "primary", "secondary" or "tertiary" fills the card with that colour's container; "" is a neutral surface.
    property string family: ""
    readonly property color container: family === "primary" ? Theme.primaryContainer : family === "secondary" ? Theme.secondaryContainer
        : family === "tertiary" ? Theme.tertiaryContainer : Theme.surfaceContainerHigh
    readonly property color ink: family === "primary" ? Theme.onPrimaryContainer : family === "secondary" ? Theme.onSecondaryContainer
        : family === "tertiary" ? Theme.onTertiaryContainer : Theme.surfaceText
    property color accent: family ? ink : Theme.primary
    default property alias content: body.data
    width: parent?.width ?? 0
    implicitHeight: body.y + body.implicitHeight + 22
    height: implicitHeight
    radius: 32
    color: container
    Behavior on color { enabled: !DC.Style.reduceMotion && DC.Style.currentAnimationSpeed !== DC.Style.AnimationSpeed.None; ColorAnimation { duration: 400 } }
    Row {
        id: head
        x: 22; y: 20
        width: parent.width - 44
        spacing: Theme.spacingS
        Local.ShapeIcon { icon: root.icon; shape: root.shape; size: 34; color: root.accent; anchors.verticalCenter: parent.verticalCenter }
        Column {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 34 - parent.spacing
            StyledText { width: parent.width; elide: Text.ElideRight; text: root.title; color: root.ink; font.pixelSize: Theme.fontSizeLarge * 1.1; font.weight: Font.Black; font.variableAxes: ({wght: 850, wdth: 90}) }
            StyledText { visible: text !== ""; width: parent.width; wrapMode: Text.WordWrap; text: root.subtitle; font.pixelSize: Theme.fontSizeSmall; color: root.family ? Theme.withAlpha(root.ink, 0.75) : Theme.surfaceVariantText }
        }
    }
    Column {
        id: body
        x: 22
        y: head.y + head.height + Theme.spacingM
        width: parent.width - 44
        spacing: Theme.spacingM
    }
}
