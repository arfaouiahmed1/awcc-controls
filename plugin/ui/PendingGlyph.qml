import QtQuick
import QtQuick.Window
import qs.Common
import qs.DCommon.Common as DC
import qs.DCommon.Widgets

// M3 Expressive loading indicator: a shape that keeps turning and changes form every beat
// (soft burst, cookie, pentagon, pill…). Still, as a single shape, with reduced motion.
Item {
    id: root
    property real size: Theme.iconSizeSmall
    property color color: Theme.primary
    readonly property bool onScreen: root.Window?.window?.visible !== false
    readonly property bool animated: visible && onScreen && !DC.Style.reduceMotion && DC.Style.currentAnimationSpeed !== DC.Style.AnimationSpeed.None
    readonly property var forms: ["softBurst", "cookie9", "pentagon", "pill", "sunny", "cookie4", "oval"]
    property int form: 0
    width: size
    height: size

    DMaterialShape {
        id: blob
        objectName: "pendingShape"
        anchors.centerIn: parent
        width: root.size * 0.9
        height: width
        shape: root.forms[root.form]
        color: root.color
        RotationAnimator on rotation { from: 0; to: 360; duration: 1600; loops: Animation.Infinite; running: root.animated }
    }
    Timer {
        interval: 520; repeat: true; running: root.animated
        onTriggered: { root.form = (root.form + 1) % root.forms.length; beat.restart(); }
    }
    SequentialAnimation {
        id: beat
        NumberAnimation { target: blob; property: "scale"; to: 0.72; duration: 120; easing.type: Easing.InQuad }
        NumberAnimation { target: blob; property: "scale"; to: 1; duration: 300; easing.type: Easing.OutBack; easing.overshoot: 2 }
    }
}
