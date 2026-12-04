import QtQuick
import QtQuick.Shapes
import qs.Common
import qs.Widgets
import qs.DCommon.Common as DC
import qs.DCommon.Widgets
import "." as Local
import "../Presentation.js" as Presentation

// Mode pop-up drawn as a selector strip: the four presets sit in a row and the strip moves one notch per
// change, so Alt+Q shows where you are in the cycle. Applying = hollow icon and a filling line; confirmed = solid.
DOSD {
    id: root
    osdKind: "awccThermal"
    property var controller: null
    property string mode: ""
    property bool primed: false
    // Alt+Q presses queue in order; the head is the preset being applied now.
    readonly property var queue: controller?.queueTargets ?? []
    readonly property bool queueActive: queue.length > 0
    readonly property string shownMode: queueActive ? queue[0] : mode
    readonly property string shownText: shownMode

    readonly property real slot: 112
    readonly property bool specialMode: ["Custom", "G-Mode"].indexOf(shownMode) >= 0
    osdWidth: specialMode ? 216 : slot * 3
    osdHeight: 86
    autoHideInterval: 2200
    enableMouseInteraction: false

    function observe() {
        var confirmed = controller?.displayIdentity?.mode ?? "";
        if (!confirmed) return;
        var changed = primed && confirmed !== mode;
        mode = confirmed;
        // The first confirmed read after startup only primes the display.
        if (!primed) { primed = true; return; }
        if (changed && osdOn()) root.show();
    }
    function osdOn() { return SettingsData.pluginSettings.awccControls?.osdEnabled ?? true; }
    Connections {
        target: root.controller
        function onDisplayIdentityChanged() { root.observe(); }
        function onQueueTargetsChanged() { if (root.primed && root.queue.length > 0 && root.osdOn()) root.show(); }
        function onRejectedAtChanged() {
            if (root.osdOn()) { root.show(); root.contentLoader.item?.refuse(); }
        }
    }
    Component.onCompleted: observe()
    readonly property color tone: Presentation.modeTone(shownMode, Theme)

    content: Item {
        id: stage
        readonly property bool animated: !DC.Style.reduceMotion && DC.Style.currentAnimationSpeed !== DC.Style.AnimationSpeed.None
        readonly property bool applying: root.queueActive
        readonly property var presets: ["Battery Saver", "Quiet", "Balanced", "Performance"]
        readonly property int target: presets.indexOf(root.shownMode)
        readonly property bool special: target < 0
        // Six copies of the presets. This content is created each time the pop-up opens, so the strip starts
        // in the middle on the mode being left and slides one notch per change; it never needs to snap back
        // while on screen, so the current cell (and its fill animation) is never handed to another copy.
        readonly property int copies: 6
        readonly property int base: 4 * (copies / 2)
        property int position: base
        property bool ready: false
        property bool snapping: false
        function step() {
            if (!ready || target < 0) return;
            var delta = ((target - position % 4) + 4) % 4;
            position += delta === 3 ? -1 : delta;
            // shortcut: more than ~8 presses one way in one opening runs off the strip; snap back then.
            if (position < 4 || position >= 4 * (copies - 1)) { snapping = true; position = base + target; snapping = false; }
        }
        Component.onCompleted: {
            var from = presets.indexOf(root.mode);
            // The first placement isn't a move: no slide in from the base copy.
            snapping = true;
            position = base + (from >= 0 ? from : Math.max(0, target));
            snapping = false;
            ready = true;
            // Opened by a press: slide from the mode being left to the one being applied.
            if (target >= 0 && target !== from) Qt.callLater(step);
        }
        // Deferred and coalesced: a one-frame flip of the target (queue and confirmation landing apart) is a no-op.
        onTargetChanged: Qt.callLater(step)
        function refuse() { if (animated) shake.restart(); }

        Item {
            id: window
            objectName: "modeStrip"
            width: parent.width
            height: 62
            y: 6
            clip: true
            visible: !stage.special
            transform: Translate { id: nudge; x: 0 }
            Row {
                id: strip
                x: (window.width - root.slot) / 2 - stage.position * root.slot
                Behavior on x { enabled: stage.animated && !stage.snapping; NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                Repeater {
                    model: 4 * stage.copies
                    Item {
                        id: cell
                        required property int index
                        readonly property string name: stage.presets[index % 4]
                        readonly property bool current: index === stage.position
                        width: root.slot
                        height: window.height
                        opacity: current ? 1 : 0.32
                        Behavior on opacity { enabled: stage.animated; NumberAnimation { duration: 200 } }
                        // Only cells near the window exist; an empty cell still holds its slot in the Row.
                        Loader {
                            anchors.centerIn: parent
                            active: Math.abs(cell.index - stage.position) <= 2
                            sourceComponent: Column {
                                spacing: 4
                                // Scale, not size: it eases with the slide and doesn't redraw the glyph. It sits
                                // on a wrapper because the glyph's own scale belongs to its confirm pop.
                                Item {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: 26; height: 26
                                    scale: cell.current ? 1 : 0.77
                                    Behavior on scale { enabled: stage.animated && !stage.snapping; NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                                    Local.LiquidGlyph {
                                        mode: cell.name
                                        applying: cell.current && stage.applying && cell.name === root.shownMode
                                        animated: stage.animated
                                        size: 26
                                        color: cell.current ? Presentation.modeTone(cell.name, Theme) : Theme.surfaceText
                                        Behavior on color { enabled: stage.animated; ColorAnimation { duration: 200 } }
                                    }
                                }
                                StyledText {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: cell.name
                                    font.pixelSize: Theme.fontSizeSmall
                                    // One weight for every cell, so labels don't reflow as they pass the centre.
                                    font.weight: Font.DemiBold
                                    color: Theme.surfaceText
                                }
                            }
                        }
                    }
                }
            }
        }
        // Custom and G-Mode are not on the strip: a compact card, the icon on an expressive M3 shape
        // that spins while the change is applied and lands with a pop.
        Row {
            objectName: "specialMode"
            visible: stage.special
            anchors.horizontalCenter: parent.horizontalCenter
            y: window.y + (window.height - height) / 2
            spacing: Theme.spacingM
            Item {
                width: 50; height: 50
                anchors.verticalCenter: parent.verticalCenter
                DMaterialShape {
                    id: blob
                    objectName: "specialShape"
                    anchors.fill: parent
                    shape: root.shownMode === "G-Mode" ? "burst" : "cookie9"
                    color: Theme.withAlpha(root.tone, Theme.isLightMode ? 0.18 : 0.26)
                    RotationAnimator on rotation {
                        running: stage.applying && stage.animated && blob.visible
                        from: 0; to: 360; duration: root.shownMode === "G-Mode" ? 900 : 1600
                        loops: Animation.Infinite
                    }
                }
                Local.LiquidGlyph {
                    anchors.centerIn: parent
                    mode: root.shownMode
                    applying: stage.applying
                    animated: stage.animated
                    size: 26
                    color: root.tone
                }
                Connections {
                    target: stage
                    function onApplyingChanged() { if (!stage.applying && stage.animated && stage.special) land.restart(); }
                }
                ParallelAnimation {
                    id: land
                    RotationAnimation { target: blob; to: blob.rotation + 45; duration: 420; easing.type: Easing.OutBack; easing.overshoot: 1.8 }
                    SequentialAnimation {
                        NumberAnimation { target: blob; property: "scale"; to: 1.16; duration: 150; easing.type: Easing.OutQuad }
                        NumberAnimation { target: blob; property: "scale"; to: 1; duration: 320; easing.type: Easing.OutBack; easing.overshoot: 2 }
                    }
                }
            }
            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: root.shownText
                font.pixelSize: Theme.fontSizeLarge
                font.weight: Font.Bold
                color: Theme.surfaceText
            }
        }
        // Under the current mode: a travelling wave while the change is applied, which flattens into a
        // straight line once the hardware confirms it.
        Item {
            id: wave
            objectName: "applyingLine"
            readonly property real full: root.slot * 0.46
            property real phase: 0
            // The wave takes the character of the mode being applied.
            readonly property var style: ({
                "Battery Saver": {amp: 2, cycles: 1.5, period: 1500, form: "sine"},
                "Quiet":         {amp: 1.4, cycles: 2, period: 1900, form: "sine"},
                "Balanced":      {amp: 3, cycles: 3, period: 950, form: "sine"},
                "Performance":   {amp: 3.6, cycles: 5, period: 420, form: "zigzag"},
                "G-Mode":        {amp: 4, cycles: 6, period: 340, form: "surge"},
                "Custom":        {amp: 3, cycles: 4, period: 800, form: "step"}
            })[root.shownMode] ?? {amp: 3, cycles: 3, period: 900, form: "sine"}
            property real amplitude: stage.applying ? style.amp : 0
            // Fades to the new mode's colour while the strip slides, instead of switching before it moves.
            property color lineTone: root.tone
            Behavior on lineTone { enabled: stage.animated; ColorAnimation { duration: 280; easing.type: Easing.OutCubic } }
            Behavior on amplitude { enabled: stage.animated; NumberAnimation { duration: 360; easing.type: Easing.OutCubic } }
            anchors.horizontalCenter: parent.horizontalCenter
            y: window.y + window.height - 2
            width: full
            height: 10
            NumberAnimation on phase {
                running: stage.applying && stage.animated
                from: 0; to: Math.PI * 2; duration: wave.style.period; loops: Animation.Infinite
            }
            function form(t) {
                var a = t * Math.PI * 2 * style.cycles - phase;
                switch (style.form) {
                case "zigzag": return 2 / Math.PI * Math.asin(Math.sin(a));
                case "step": return Math.tanh(3 * Math.sin(a)) / Math.tanh(3);
                case "surge": return (Math.sin(a) + 0.45 * Math.sin(2.3 * a + phase * 1.7)) / 1.3;
                default: return Math.sin(a);
                }
            }
            readonly property string path: {
                var out = "", steps = 40;
                for (var k = 0; k <= steps; k++) {
                    var x = k / steps * width;
                    // Ends stay pinned to the centre line; the middle carries the wave.
                    var y = height / 2 + amplitude * Math.sin(k / steps * Math.PI) * form(k / steps);
                    out += (k ? " L" : "M") + x.toFixed(1) + " " + y.toFixed(2);
                }
                return out;
            }
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: wave.lineTone
                    strokeWidth: 2
                    capStyle: ShapePath.RoundCap
                    joinStyle: ShapePath.RoundJoin
                    fillColor: "transparent"
                    PathSvg { path: wave.path }
                }
            }
        }
        // A refused press (queue full): a short sideways shake, like a locked selector.
        SequentialAnimation {
            id: shake
            NumberAnimation { target: nudge; property: "x"; to: -5; duration: 50 }
            NumberAnimation { target: nudge; property: "x"; to: 5; duration: 70 }
            NumberAnimation { target: nudge; property: "x"; to: -3; duration: 60 }
            NumberAnimation { target: nudge; property: "x"; to: 0; duration: 50 }
        }
    }
}
