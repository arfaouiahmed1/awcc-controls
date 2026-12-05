import QtQuick
import Quickshell
import qs.Common
import qs.Widgets
import qs.Services
import qs.DCommon.Common as DC
import qs.DCommon.Widgets
import QtQuick.Shapes
import QtQuick.Effects
import "../Presentation.js" as Presentation
import "." as Local

// The Alienware Control Panel: a floating window with a page rail, opened from the panel header, IPC or a keybind.
DFloatingWindow {
    id: win
    required property var service
    property var pluginService: null
    property string page: "overview"
    readonly property var settings: SettingsData.pluginSettings.awccControls ?? ({})
    readonly property bool motionOk: visible && !DC.Style.reduceMotion && DC.Style.currentAnimationSpeed !== DC.Style.AnimationSpeed.None
    readonly property string mode: service?.displayIdentity?.mode ?? ""
    readonly property color tone: mode ? Presentation.modeTone(mode, Theme) : Theme.primary
    // Seven pages and the settings button share the rail; items shrink a little in a short window.
    readonly property real railItemH: Math.max(54, Math.min(76, (height - 48 - 3 * Theme.spacingM - 16 - 8 * Theme.spacingXS) / 8))
    readonly property var pages: [
        {id: "overview", name: "Overview", icon: "dashboard", shape: "cookie9"},
        {id: "cpu", name: "CPU", icon: "memory", shape: "cookie6"},
        {id: "gpu", name: "GPU", icon: "gpu", shape: "clover4"},
        {id: "fans", name: "Fans", icon: "mode_fan", shape: "softBurst"},
        {id: "power", name: "Power", icon: "bolt", shape: "puffy"},
        {id: "health", name: "Health", icon: "health_and_safety", shape: "gem"},
        {id: "about", name: "About", icon: "info", shape: "flower"}
    ]

    // Colours the background animates towards, so a mode, theme or wallpaper change fades instead of snapping.
    property color toneAnim: tone
    property color tertiaryAnim: Theme.tertiary
    property color secondaryAnim: Theme.secondary
    property color surfaceTone: Theme.surface
    Behavior on toneAnim { enabled: win.motionOk; ColorAnimation { duration: 900 } }
    Behavior on tertiaryAnim { enabled: win.motionOk; ColorAnimation { duration: 900 } }
    Behavior on secondaryAnim { enabled: win.motionOk; ColorAnimation { duration: 900 } }
    Behavior on surfaceTone { enabled: win.motionOk; ColorAnimation { duration: 900 } }
    // Two image slots: a new wallpaper loads into the back one and fades over the old.
    readonly property string wallpaper: {
        const w = SessionData.getMonitorWallpaperImage?.(win.screen?.name ?? "") ?? SessionData.wallpaperPath;
        return w && !String(w).startsWith("#") ? String(w).replace(/^file:\/\//, "") : "";
    }
    property var wallSlots: ["", ""]
    property int wallFront: 0
    onWallpaperChanged: { const back = 1 - wallFront; const slots = wallSlots.slice(); slots[back] = wallpaper; wallSlots = slots; wallFront = back; }
    Component.onCompleted: { wallSlots = [wallpaper, ""]; }

    title: "Alienware Control Panel"
    minimumSize: Qt.size(720, 520)
    // Without a saved size the window takes a share of the screen it opens on.
    implicitWidth: Number(settings.windowWidth) || Math.round(Math.max(900, Math.min(1500, (screen?.width ?? 1600) * 0.62)))
    implicitHeight: heightWithin(Number(settings.windowHeight) || Math.round(Math.max(600, (screen?.height ?? 950) * 0.8)), 80)
    signal dismissed()
    onClosed: dismissed()
    onPageChanged: pageView.contentY = 0

    // A resize drag changes the size every frame; save it once it stops.
    onWidthChanged: if (visible) saveSize.restart()
    onHeightChanged: if (visible) saveSize.restart()
    Timer {
        id: saveSize
        interval: 800
        onTriggered: {
            win.pluginService?.savePluginData?.("awccControls", "windowWidth", Math.round(win.width));
            win.pluginService?.savePluginData?.("awccControls", "windowHeight", Math.round(win.height));
        }
    }

    Item {
        objectName: "controlPanelRoot"
        anchors.fill: parent
        // The window pops in rather than appearing.
        property real pop: win.visible ? 1 : 0
        Behavior on pop { enabled: win.motionOk; NumberAnimation { duration: 380; easing.type: Easing.OutBack; easing.overshoot: 1.1 } }
        scale: 0.94 + 0.06 * pop
        opacity: Math.min(1, pop * 1.4)

        // Solid, so the readings stay legible over any wallpaper or window behind; it fades to new theme colours.
        Rectangle { anchors.fill: parent; color: win.surfaceTone }

        // Frosted glass: the wallpaper, heavily blurred and dimmed, cross-fading when it changes.
        Repeater {
            model: 2
            Image {
                id: wall
                required property int index
                anchors.fill: parent
                fillMode: Image.PreserveAspectCrop
                asynchronous: true; cache: true
                sourceSize: Qt.size(320, 320)
                source: win.wallSlots[index] ? "file://" + win.wallSlots[index] : ""
                opacity: win.wallFront === index && status === Image.Ready ? (Theme.isLightMode ? 0.30 : 0.38) : 0
                Behavior on opacity { enabled: win.motionOk; NumberAnimation { duration: 1200; easing.type: Easing.InOutQuad } }
                layer.enabled: source != ""
                layer.textureSize: Qt.size(480, 320)
                layer.effect: MultiEffect { blurEnabled: true; blur: 1.0; blurMax: 64; saturation: 0.1; brightness: Theme.isLightMode ? 0.15 : -0.25 }
            }
        }

        // Three soft lights in the mode's colour and the accents; colours animate with the theme.
        Repeater {
            model: [{x: 0.15, y: 0.0, r: 0.7, a: 0.30, k: 0}, {x: 0.95, y: 0.95, r: 0.6, a: 0.22, k: 1}, {x: 1.0, y: 0.1, r: 0.4, a: 0.14, k: 2}]
            Shape {
                required property var modelData
                readonly property color c: [win.toneAnim, win.tertiaryAnim, win.secondaryAnim][modelData.k]
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeWidth: 0
                    fillGradient: RadialGradient {
                        centerX: modelData.x * win.width; centerY: modelData.y * win.height
                        focalX: centerX; focalY: centerY
                        centerRadius: modelData.r * Math.max(win.width, win.height)
                        GradientStop { position: 0; color: Theme.withAlpha(c, Theme.isLightMode ? modelData.a * 0.7 : modelData.a) }
                        GradientStop { position: 1; color: Theme.withAlpha(c, 0) }
                    }
                    PathRectangle { x: 0; y: 0; width: win.width; height: win.height }
                }
            }
        }

        DWindowHeader {
            id: titleBar
            anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
            z: 10
            controls: windowControls
            title: win.title
            onCloseRequested: win.dismissed()
        }

        // The rail: one pill slides to the page you pick.
        Rectangle {
            id: rail
            objectName: "controlRail"
            anchors.top: titleBar.bottom; anchors.left: parent.left
            anchors.margins: Theme.spacingM
            width: 92
            height: railItems.height + settingsItem.height + 24
            radius: 36
            color: Theme.withAlpha(Theme.surfaceContainerHigh, 0.85)
            Rectangle {
                objectName: "railSelection"
                readonly property Item target: railRepeater.itemAt(Math.max(0, win.pages.findIndex(p => p.id === win.page)))
                x: 8; width: parent.width - 16
                y: (target?.y ?? 0) + 8
                height: target?.height ?? 0
                radius: 28
                color: Theme.withAlpha(win.tone, Theme.isLightMode ? 0.18 : 0.28)
                Behavior on y { enabled: win.motionOk; NumberAnimation { duration: 320; easing.type: Easing.OutBack; easing.overshoot: 0.8 } }
            }
            Column {
                id: railItems
                x: 8; y: 8
                width: parent.width - 16
                spacing: Theme.spacingXS
                Repeater {
                    id: railRepeater
                    model: win.pages
                    Item {
                        required property var modelData
                        readonly property bool selected: win.page === modelData.id
                        objectName: "rail_" + modelData.id
                        width: railItems.width
                        height: win.railItemH
                        Accessible.role: Accessible.PageTab
                        Accessible.name: modelData.name
                        Accessible.checked: selected
                        Column {
                            anchors.centerIn: parent
                            spacing: Theme.spacingXS
                            Local.ShapeIcon {
                                anchors.horizontalCenter: parent.horizontalCenter
                                icon: modelData.icon
                                shape: modelData.shape
                                size: parent.parent.selected ? 38 : 32
                                color: parent.parent.selected ? win.tone : Theme.surfaceVariantText
                                container: parent.parent.selected ? Theme.withAlpha(win.tone, 0.2) : "transparent"
                                Behavior on size { enabled: win.motionOk; NumberAnimation { duration: 220; easing.type: Easing.OutBack } }
                            }
                            StyledText {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: modelData.name
                                font.pixelSize: Theme.fontSizeSmall
                                font.weight: parent.parent.selected ? Font.Bold : Font.Medium
                                color: parent.parent.selected ? Theme.surfaceText : Theme.surfaceVariantText
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: win.page = parent.modelData.id
                        }
                    }
                }
            }
        }

        // The rail's last button leaves for the plugin's own settings page in DMS.
        Item {
            id: settingsItem
            objectName: "rail_settings"
            x: rail.x + 8; y: rail.y + railItems.y + railItems.height + 8
            width: rail.width - 16
            height: win.railItemH
            Accessible.role: Accessible.Button
            Accessible.name: "Plugin settings"
            Column {
                anchors.centerIn: parent
                spacing: Theme.spacingXS
                Local.ShapeIcon { anchors.horizontalCenter: parent.horizontalCenter; icon: "tune"; shape: "cookie6"; size: 32; color: Theme.surfaceVariantText; container: "transparent" }
                StyledText { anchors.horizontalCenter: parent.horizontalCenter; text: "Settings"; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.Medium; color: Theme.surfaceVariantText }
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: PopoutService.openSettingsWithTab("plugin:awccControls")
            }
        }

        // DMS's own scroller: smooth wheel and touchpad momentum, an overlay scrollbar and faded edges.
        DFlickable {
            id: pageView
            objectName: "controlPage"
            anchors.top: titleBar.bottom; anchors.bottom: parent.bottom
            anchors.left: rail.right; anchors.right: parent.right
            anchors.margins: Theme.spacingM
            contentWidth: width
            contentHeight: pageColumn.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            // A page that fits stays put: no wheel or drag scrolling, no scrollbar.
            interactive: contentHeight > height + 1
            wheelEnabled: interactive
            showScrollBar: interactive
            // A page that gets shorter (a card hides) must not stay scrolled past its end.
            onContentHeightChanged: contentY = Math.max(0, Math.min(contentY, contentHeight - height))
            Column {
                id: pageColumn
                objectName: "pageColumn"
                width: pageView.width
                spacing: Theme.spacingM
                Item {
                    width: parent.width
                    height: pageTitle.implicitHeight + 6
                    StyledText {
                        id: pageTitle
                        objectName: "pageTitle"
                        text: win.pages.find(p => p.id === win.page)?.name ?? ""
                        font.pixelSize: Theme.fontSizeXLarge * 1.6
                        font.weight: Font.Black
                        font.variableAxes: ({wght: 880, wdth: 88})
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    // Live status on every page: the mode and what the laptop draws.
                    Rectangle {
                        objectName: "headerStatus"
                        anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                        height: 40; width: statusRow.implicitWidth + 28; radius: 20
                        color: Theme.withAlpha(win.tone, Theme.isLightMode ? 0.16 : 0.22)
                        Row {
                            id: statusRow
                            anchors.centerIn: parent
                            spacing: Theme.spacingS
                            Local.ModeGlyph { mode: win.mode; filled: true; size: 18; color: win.tone; anchors.verticalCenter: parent.verticalCenter }
                            StyledText { text: win.mode || "Unknown"; font.weight: Font.Bold; color: win.tone; anchors.verticalCenter: parent.verticalCenter }
                            StyledText {
                                anchors.verticalCenter: parent.verticalCenter
                                text: Presentation.headerStatus("", win.service?.metricNumber?.("cpu_power_w") ?? null, win.service?.metricNumber?.("gpu_power_w") ?? null,
                                    {available: BatteryService.batteryAvailable, level: BatteryService.batteryLevel, pluggedIn: BatteryService.isPluggedIn, charging: BatteryService.isCharging})
                                color: Theme.surfaceVariantText
                                font.features: ({tnum: 1})
                            }
                        }
                    }
                }
                // One loader per page: built the first time you open it, then kept, so switching back is instant and
                // keeps its graphs, photo and health report. Only the current page is shown (the Column skips hidden ones).
                Repeater {
                    model: win.pages
                    Loader {
                        id: pageLoader
                        required property var modelData
                        readonly property bool current: win.page === modelData.id
                        property bool visited: false
                        onCurrentChanged: if (current) { visited = true; reveal(); }
                        Component.onCompleted: if (current) visited = true
                        objectName: "pageLoader_" + modelData.id
                        width: parent.width
                        active: visited
                        visible: current
                        readonly property var components: ({overview: overviewPage, cpu: cpuPage, gpu: gpuPage, fans: fansPage, power: powerPage, health: healthPage, about: aboutPage})
                        sourceComponent: components[modelData.id]
                        // Each page rises and fades in when you switch to it.
                        function reveal() { if (win.motionOk) enter.restart(); else { opacity = 1; pageShift.y = 0; } }
                        onLoaded: if (current) reveal()
                        ParallelAnimation {
                            id: enter
                            NumberAnimation { target: pageLoader; property: "opacity"; from: 0; to: 1; duration: 260; easing.type: Easing.OutCubic }
                            NumberAnimation { target: pageShift; property: "y"; from: 18; to: 0; duration: 380; easing.type: Easing.OutBack; easing.overshoot: 0.9 }
                        }
                        transform: Translate { id: pageShift }
                    }
                }
            }
        }
    }

    Component { id: overviewPage; Local.CpOverview { service: win.service; settings: win.settings; pluginService: win.pluginService; motionEnabled: win.motionOk } }
    Component { id: cpuPage; Local.CpCpu { service: win.service } }
    Component { id: gpuPage; Local.CpGpu { service: win.service } }
    Component { id: fansPage; Local.CpFans { service: win.service; motionEnabled: win.motionOk } }
    Component { id: powerPage; Local.CpPower { service: win.service; settings: win.settings; pluginService: win.pluginService } }
    Component { id: aboutPage; Local.CpAbout { service: win.service; motionEnabled: win.motionOk } }
    Component { id: healthPage; Local.CpHealth { service: win.service; active: win.visible && win.page === "health" } }

    FloatingWindowControls {
        id: windowControls
        targetWindow: win
    }
}
