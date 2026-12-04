import QtQuick
import qs.Common
import "." as Local

// A mode glyph that shows a still partial fill while its mode is being applied, then fills and pops once the hardware confirms.
Item {
    id: root
    property string mode: ""
    property color color: Theme.primary
    property real size: 26
    property bool applying: false
    property bool animated: true
    // 0 = empty outline, 1 = full.
    property real level: 1
    width: size
    height: size

    Local.ModeGlyph {
        anchors.fill: parent
        mode: root.mode
        filled: true
        size: root.size
        color: Theme.withAlpha(root.color, 0.28)
    }
    Item {
        objectName: "liquid"
        anchors.bottom: parent.bottom
        width: parent.width
        height: Math.round(parent.height * Math.max(0, Math.min(1, root.level)))
        clip: true
        Local.ModeGlyph {
            y: -(root.size - parent.height)
            width: root.size
            height: root.size
            mode: root.mode
            filled: true
            size: root.size
            color: root.color
        }
    }

    // While applying the level sits still (the firmware freezes the CPU); it only moves once confirmed.
    onApplyingChanged: {
        settle.stop();
        if (applying) level = 0.35;
        else if (animated) settle.restart();
        else level = 1;
    }
    // Opening the pop-up mid-apply shows the still level; opening on a settled mode shows it full, no pop.
    Component.onCompleted: level = applying ? 0.35 : 1

    // Confirmed: top off and pop once.
    ParallelAnimation {
        id: settle
        NumberAnimation { target: root; property: "level"; to: 1; duration: 260; easing.type: Easing.OutCubic }
        SequentialAnimation {
            NumberAnimation { target: root; property: "scale"; to: 1.18; duration: 140; easing.type: Easing.OutQuad }
            NumberAnimation { target: root; property: "scale"; to: 1; duration: 260; easing.type: Easing.OutBack; easing.overshoot: 2.2 }
        }
    }
}
