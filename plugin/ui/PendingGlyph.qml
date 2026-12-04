import QtQuick
import QtQuick.Window
import qs.Common
import qs.DCommon.Common as DC

// Synchronized pending hourglass: flips 180° with gentle overshoot, squashes on landing, rests, repeats.
Item {
    id: root
    property real size: Theme.iconSizeSmall
    property color color: Theme.primary
    readonly property bool onScreen: root.Window.window?.visible ?? true
    readonly property bool animated: onScreen && !DC.Style.reduceMotion && DC.Style.currentAnimationSpeed !== DC.Style.AnimationSpeed.None
    width: size
    height: size
    BarGlyph {
        id: glass
        anchors.fill: parent
        name: "hourglass"
        size: root.size
        color: root.color
        transformOrigin: Item.Center
        // Single unified 1140ms cycle keeps flip and landing squash permanently synchronized.
        ParallelAnimation {
            running: root.visible && root.animated
            loops: Animation.Infinite
            SequentialAnimation {
                NumberAnimation { target: glass; property: "rotation"; from: 0; to: 180; duration: 600; easing.type: Easing.OutBack; easing.overshoot: 1.5 }
                PauseAnimation { duration: 540 }
                PropertyAction { target: glass; property: "rotation"; value: 0 }
            }
            SequentialAnimation {
                PauseAnimation { duration: 540 }
                NumberAnimation { target: glass; property: "scale"; to: 0.90; duration: 110; easing.type: Easing.OutQuad }
                NumberAnimation { target: glass; property: "scale"; to: 1.0; duration: 240; easing.type: Easing.OutBack }
                PauseAnimation { duration: 250 }
            }
        }
    }
}
