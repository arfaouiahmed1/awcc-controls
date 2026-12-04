import QtQuick
import qs.Common
import qs.Widgets
import qs.DCommon.Common as DC
import "../Presentation.js" as Presentation
import "." as Local

// Dux on-screen display for thermal-mode changes: the queued preset being applied, then the confirmed one.
DOSD {
    id: root
    osdKind: "dellThermal"
    property var controller: null
    property string mode: ""
    property bool primed: false
    // A thermal alert (CPU hot, at its limit, cooled, fan maxed) borrows the same pop-up for a few seconds.
    property var alertInfo: null
    readonly property bool alertActive: alertInfo !== null
    Timer { id: alertTimer; interval: 3800; onTriggered: root.alertInfo = null }
    // Alt+Q presses queue in order; the head is the preset being applied now.
    readonly property var queue: controller?.queueTargets ?? []
    readonly property bool queueActive: !alertActive && queue.length > 0
    property bool queueFull: false
    Timer { id: fullTimer; interval: 1500; onTriggered: root.queueFull = false }
    readonly property string shownMode: queueActive ? queue[0] : mode
    readonly property string shownText: alertActive ? alertInfo.text : shownMode
    readonly property var modeSubtitles: ({
        "Battery Saver": "Extended runtime",
        "Quiet": "Low-noise acoustics",
        "Balanced": "Adaptive cooling",
        "Performance": "High thermal headroom",
        "Custom": "Custom CPU policy",
        "G-Mode": "Maximum cooling"
    })
    readonly property var alertSubtitles: ({
        "hot": "Approaching thermal limit",
        "limit": "Thermal limit active",
        "cooled": "Back in normal range",
        "fan": "Peak airflow active"
    })
    readonly property string shownSubtitle: alertActive ? (alertSubtitles[alertInfo.kind] ?? "")
        : queueFull ? "Queue full, wait for the current change"
        : queueActive ? "Applying" + (queue.length > 1 ? " · then " + queue.slice(1).join(", ") : "")
        : (modeSubtitles[mode] ?? "")
    readonly property var tones: ({"Battery Saver": Theme.tertiary, "Quiet": Theme.primary, "Balanced": Theme.primary,
        "Performance": Theme.secondary, "Custom": Theme.secondary, "G-Mode": Theme.error})

    // Measure with the exact same variable axes (wght 900, wdth 112) used by the drawn label so wide text never clips.
    StyledText {
        id: labelMeasure
        visible: false
        text: root.shownText
        font.pixelSize: Theme.fontSizeLarge
        font.weight: Font.Black
        font.variableAxes: ({wght: 900, wdth: 112})
    }
    StyledText {
        id: subtitleMeasure
        visible: false
        text: root.shownSubtitle
        font.pixelSize: Theme.fontSizeXSmall
        font.weight: Font.Medium
    }

    // A whole, even pixel width keeps the rounded surface edge crisp; a fractional width smears it.
    readonly property real textColumnWidth: Math.ceil(Math.max(labelMeasure.implicitWidth, subtitleMeasure.implicitWidth)) + 10
    osdWidth: Math.ceil((46 + Theme.spacingM + textColumnWidth + Theme.spacingXL * 2) / 2) * 2
    osdHeight: Math.max(Theme.osdHeight, 64)
    autoHideInterval: alertActive ? 3800 : 2200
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
        function onRejectedAtChanged() { root.queueFull = true; fullTimer.restart(); if (root.osdOn()) root.show(); }
    }
    Connections {
        target: root.controller
        ignoreUnknownSignals: true
        function onThermalAlert(info) {
            var s = SettingsData.pluginSettings.dellG15 ?? {};
            if (Presentation.options(s, false).alerts !== "both") return;
            root.alertInfo = info;
            alertTimer.restart();
            root.show();
            contentLoader.item?.replay();
        }
    }
    Component.onCompleted: observe()

    onOsdShown: contentLoader.item?.replay()
    onShownModeChanged: if (shouldBeVisible) contentLoader.item?.replay()
    readonly property color tone: alertActive ? (alertInfo.kind === "limit" ? Theme.error : alertInfo.kind === "cooled" ? Theme.tertiary : Theme.warning)
        : (tones[shownMode] ?? Theme.primary)

    content: Item {
        id: stage
        readonly property bool animated: !DC.Style.reduceMotion && DC.Style.currentAnimationSpeed !== DC.Style.AnimationSpeed.None
        // Properly bypasses all entrance animations when reduced motion or AnimationSpeed.None is active.
        function replay() {
            entrance.stop();
            if (!stage.animated) {
                disc.scale = 1;
                glyph.rotation = 0;
                glyph.scale = 1;
                label.y = 0;
                label.opacity = 1;
                subtitle.y = 0;
                subtitle.opacity = 1;
                return;
            }
            entrance.restart();
        }
        // Subtle left-to-right tonal wash anchoring the icon badge to the OSD pill.
        Rectangle {
            anchors.fill: parent
            radius: height / 2
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: Theme.withAlpha(root.tone, Theme.isLightMode ? 0.14 : 0.20) }
                GradientStop { position: 0.45; color: Theme.withAlpha(root.tone, Theme.isLightMode ? 0.04 : 0.06) }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }
        Row {
            anchors.centerIn: parent
            spacing: Theme.spacingM
            Item {
                id: badge
                width: 46; height: 46
                anchors.verticalCenter: parent.verticalCenter
                // Two expanding rings and a tonal disc behind the glyph.
                Repeater {
                    model: 2
                    Rectangle {
                        id: ring
                        required property int index
                        anchors.centerIn: parent
                        width: 46; height: 46; radius: 23
                        color: "transparent"
                        border.width: 2
                        border.color: root.tone
                        Behavior on border.color { enabled: stage.animated; DC.DColorAnim {} }
                        opacity: 0
                        scale: 0.6
                        SequentialAnimation {
                            id: ringAnim
                            running: false
                            PauseAnimation { duration: ring.index * 170 }
                            ParallelAnimation {
                                NumberAnimation { target: ring; property: "scale"; from: 0.8; to: 1.28; duration: 680; easing.type: Easing.OutCubic }
                                SequentialAnimation {
                                    NumberAnimation { target: ring; property: "opacity"; from: 0; to: 0.42; duration: 120 }
                                    NumberAnimation { target: ring; property: "opacity"; to: 0; duration: 600; easing.type: Easing.OutQuad }
                                }
                            }
                        }
                        Connections { target: entrance; function onStarted() { if (stage.animated) ringAnim.restart(); } }
                    }
                }
                Rectangle {
                    id: disc
                    anchors.fill: parent
                    radius: width / 2
                    color: Theme.withAlpha(root.tone, Theme.isLightMode ? 0.16 : 0.20)
                    Behavior on color { enabled: stage.animated; DC.DColorAnim {} }
                    border.width: 1
                    border.color: Theme.withAlpha(root.tone, 0.34)
                    Behavior on border.color { enabled: stage.animated; DC.DColorAnim {} }
                }
                Local.ModeGlyph {
                    id: glyph
                    visible: !root.alertActive
                    anchors.centerIn: parent
                    mode: root.shownMode
                    filled: true
                    size: 26
                    color: root.tone
                    Behavior on color { enabled: stage.animated; DC.DColorAnim {} }
                }
                Local.BarGlyph {
                    id: alertGlyph
                    visible: root.alertActive
                    anchors.centerIn: parent
                    name: root.alertActive ? Presentation.eventGlyph(root.alertInfo.kind) : "flame"
                    size: 26
                    color: root.tone
                    Behavior on color { enabled: stage.animated; DC.DColorAnim {} }
                    rotation: glyph.rotation
                    scale: glyph.scale
                }
            }
            Column {
                id: wordsCol
                anchors.verticalCenter: parent.verticalCenter
                width: root.textColumnWidth
                spacing: 1
                Item {
                    width: parent.width
                    height: label.implicitHeight
                    clip: true
                    StyledText {
                        id: label
                        text: root.shownText
                        font.pixelSize: Theme.fontSizeLarge
                        font.weight: Font.Black
                        font.variableAxes: ({wght: 900, wdth: 112})
                        color: Theme.surfaceText
                        Behavior on color { enabled: stage.animated; DC.DColorAnim {} }
                    }
                }
                Item {
                    width: parent.width
                    height: subtitle.visible ? subtitle.implicitHeight : 0
                    visible: root.shownSubtitle !== ""
                    clip: true
                    StyledText {
                        id: subtitle
                        text: root.shownSubtitle
                        font.pixelSize: Theme.fontSizeXSmall
                        font.weight: Font.Medium
                        color: Theme.surfaceVariantText
                        Behavior on color { enabled: stage.animated; DC.DColorAnim {} }
                    }
                }
            }
        }
        ParallelAnimation {
            id: entrance
            ParallelAnimation {
                NumberAnimation { target: disc; property: "scale"; from: 0.25; to: 1; duration: 480; easing.type: Easing.OutBack; easing.overshoot: 2.0 }
                NumberAnimation { target: glyph; property: "rotation"; from: -160; to: 0; duration: 540; easing.type: Easing.OutBack; easing.overshoot: 1.4 }
                NumberAnimation { target: glyph; property: "scale"; from: 0.25; to: 1; duration: 480; easing.type: Easing.OutBack; easing.overshoot: 2.2 }
            }
            SequentialAnimation {
                PauseAnimation { duration: 90 }
                ParallelAnimation {
                    NumberAnimation { target: label; property: "y"; from: label.implicitHeight; to: 0; duration: 420; easing.type: Easing.OutBack; easing.overshoot: 1.3 }
                    NumberAnimation { target: label; property: "opacity"; from: 0; to: 1; duration: 220; easing.type: Easing.OutCubic }
                }
            }
            SequentialAnimation {
                PauseAnimation { duration: 150 }
                ParallelAnimation {
                    NumberAnimation { target: subtitle; property: "y"; from: subtitle.implicitHeight; to: 0; duration: 380; easing.type: Easing.OutCubic }
                    NumberAnimation { target: subtitle; property: "opacity"; from: 0; to: 1; duration: 220; easing.type: Easing.OutCubic }
                }
            }
        }
    }
}
