import QtQuick
import qs.Common
import "." as Local

// A mode glyph that fills from the bottom like a liquid while its mode is being applied, ripples
// near the top until the hardware confirms, then tops off with a small pop.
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

    onApplyingChanged: {
        rise.stop(); settle.stop();
        if (!animated) { level = applying ? 0.8 : 1; return; }
        if (applying) { level = 0; rise.restart(); } else settle.restart();
    }
    // Opening the pop-up mid-apply starts the fill; opening on a settled mode shows it full, no pop.
    Component.onCompleted: { level = applying ? 0 : 1; if (applying && animated) rise.restart(); else if (applying) level = 0.8; }

    // Rise to most of the way, then ripple until the change is confirmed.
    SequentialAnimation {
        id: rise
        NumberAnimation { target: root; property: "level"; to: 0.8; duration: 900; easing.type: Easing.OutCubic }
        SequentialAnimation {
            loops: Animation.Infinite
            NumberAnimation { target: root; property: "level"; to: 0.9; duration: 420; easing.type: Easing.InOutSine }
            NumberAnimation { target: root; property: "level"; to: 0.78; duration: 420; easing.type: Easing.InOutSine }
        }
    }
    // Confirmed: top off and pop once.
    ParallelAnimation {
        id: settle
        NumberAnimation { target: root; property: "level"; to: 1; duration: 180; easing.type: Easing.OutQuad }
        SequentialAnimation {
            NumberAnimation { target: root; property: "scale"; to: 1.18; duration: 140; easing.type: Easing.OutQuad }
            NumberAnimation { target: root; property: "scale"; to: 1; duration: 260; easing.type: Easing.OutBack; easing.overshoot: 2.2 }
        }
    }
}
