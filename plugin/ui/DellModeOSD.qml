import QtQuick
import qs.Common
import qs.Widgets
import qs.DCommon.Common as DC
import "." as Local

// Mode pop-up drawn as a selector strip: the four presets sit in a row and the strip moves one notch per
// change, so Alt+Q shows where you are in the cycle. Applying = hollow icon and a filling line; confirmed = solid.
DOSD {
    id: root
    osdKind: "dellThermal"
    property var controller: null
    property string mode: ""
    property bool primed: false
    // Alt+Q presses queue in order; the head is the preset being applied now.
    readonly property var queue: controller?.queueTargets ?? []
    readonly property bool queueActive: queue.length > 0
    property bool queueFull: false
    Timer { id: fullTimer; interval: 1500; onTriggered: root.queueFull = false }
    readonly property string shownMode: queueActive ? queue[0] : mode
    readonly property string shownText: shownMode
    readonly property var modeSubtitles: ({
        "Battery Saver": "Extended runtime",
        "Quiet": "Low-noise acoustics",
        "Balanced": "Adaptive cooling",
        "Performance": "High thermal headroom",
        "Custom": "Custom CPU policy",
        "G-Mode": "Maximum cooling"
    })
    readonly property string shownSubtitle: queueFull ? "Queue full, wait for the current change"
        : queueActive ? "Applying" + (queue.length > 1 ? " · then " + queue.slice(1).join(", ") : "")
        : (modeSubtitles[mode] ?? "")
    readonly property var tones: ({"Battery Saver": Theme.tertiary, "Quiet": Theme.primary, "Balanced": Theme.primary,
        "Performance": Theme.secondary, "Custom": Theme.secondary, "G-Mode": Theme.error})

    readonly property real slot: 112
    osdWidth: slot * 3
    osdHeight: 104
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
    function osdOn() { return SettingsData.pluginSettings.dellG15?.osdEnabled ?? true; }
    Connections {
        target: root.controller
        function onDisplayIdentityChanged() { root.observe(); }
        function onQueueTargetsChanged() { if (root.primed && root.queue.length > 0 && root.osdOn()) root.show(); }
        function onRejectedAtChanged() {
            root.queueFull = true; fullTimer.restart();
            if (root.osdOn()) { root.show(); root.contentLoader.item?.refuse(); }
        }
    }
    Component.onCompleted: observe()
    readonly property color tone: tones[shownMode] ?? Theme.primary

    content: Item {
        id: stage
        readonly property bool animated: !DC.Style.reduceMotion && DC.Style.currentAnimationSpeed !== DC.Style.AnimationSpeed.None
        readonly property bool applying: root.queueActive
        readonly property var presets: ["Battery Saver", "Quiet", "Balanced", "Performance"]
        readonly property int target: presets.indexOf(root.shownMode)
        readonly property bool special: target < 0
        // Three copies of the presets; the strip lives in the middle copy and wraps by snapping back unseen.
        // Set once on creation, then moved one notch at a time (a binding here would move it twice).
        property int position: 4
        property bool ready: false
        Component.onCompleted: { position = 4 + Math.max(0, target); ready = true; }
        property bool snapping: false
        onTargetChanged: {
            if (!ready || target < 0) return;
            var delta = ((target - position % 4) + 4) % 4;
            position += delta === 3 ? -1 : delta;
            wrap.restart();
        }
        Timer {
            id: wrap
            interval: 320
            onTriggered: {
                if (stage.position >= 4 && stage.position < 8) return;
                stage.snapping = true;
                stage.position = 4 + ((stage.position % 4) + 4) % 4;
                stage.snapping = false;
            }
        }
        function refuse() { if (animated) shake.restart(); }

        Item {
            id: window
            objectName: "modeStrip"
            width: parent.width
            height: 64
            y: 10
            clip: true
            visible: !stage.special
            transform: Translate { id: nudge; x: 0 }
            Row {
                id: strip
                x: (window.width - root.slot) / 2 - stage.position * root.slot
                Behavior on x { enabled: stage.animated && !stage.snapping; NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                Repeater {
                    model: 12
                    Item {
                        id: cell
                        required property int index
                        readonly property string name: stage.presets[index % 4]
                        readonly property bool current: index === stage.position
                        width: root.slot
                        height: window.height
                        opacity: current ? 1 : 0.32
                        Behavior on opacity { enabled: stage.animated; NumberAnimation { duration: 200 } }
                        Column {
                            anchors.centerIn: parent
                            spacing: 4
                            Local.ModeGlyph {
                                anchors.horizontalCenter: parent.horizontalCenter
                                mode: cell.name
                                filled: !(cell.current && stage.applying)
                                size: cell.current ? 26 : 20
                                color: cell.current ? (root.tones[cell.name] ?? Theme.primary) : Theme.surfaceText
                            }
                            StyledText {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: cell.name
                                font.pixelSize: Theme.fontSizeSmall
                                font.weight: cell.current ? Font.Bold : Font.Medium
                                color: Theme.surfaceText
                            }
                        }
                    }
                }
            }
        }
        // Custom and G-Mode are not on the strip; they stand alone in the middle.
        Column {
            objectName: "specialMode"
            visible: stage.special
            anchors.horizontalCenter: parent.horizontalCenter
            y: 14
            spacing: 4
            Local.ModeGlyph {
                anchors.horizontalCenter: parent.horizontalCenter
                mode: root.shownMode
                filled: !stage.applying
                size: 28
                color: root.tone
            }
            StyledText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.shownText
                font.pixelSize: Theme.fontSizeSmall
                font.weight: Font.Bold
                color: Theme.surfaceText
            }
        }
        // Under the current mode: fills while the change is applied, then stays as a solid mark.
        Rectangle {
            id: progress
            objectName: "applyingLine"
            anchors.horizontalCenter: parent.horizontalCenter
            y: window.y + window.height + 2
            height: 2
            radius: 1
            color: root.tone
            readonly property real full: root.slot * 0.42
            property real fillWidth: full
            width: stage.applying ? fillWidth : full
            opacity: stage.applying ? 0.9 : 0.55
            NumberAnimation { id: fill; target: progress; property: "fillWidth"; from: 0; to: progress.full; duration: 1400; easing.type: Easing.OutCubic }
            function sync() {
                fill.stop();
                fillWidth = stage.applying && stage.animated ? 0 : full;
                if (stage.applying && stage.animated) fill.restart();
            }
            // The pop-up can open already applying, so start on creation as well as on change.
            Component.onCompleted: sync()
            Connections { target: stage; function onApplyingChanged() { progress.sync(); } }
        }
        StyledText {
            objectName: "modeSubtitle"
            anchors.horizontalCenter: parent.horizontalCenter
            y: progress.y + 8
            width: parent.width - Theme.spacingL * 2
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            text: root.shownSubtitle
            font.pixelSize: Theme.fontSizeXSmall
            font.weight: Font.Medium
            color: Theme.surfaceVariantText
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
