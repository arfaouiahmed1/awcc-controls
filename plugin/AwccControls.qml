import QtQuick
import qs.Common
import qs.Services
import qs.Modules.Plugins
import qs.DCommon.Common as DC
import qs.DCommon.Widgets
import "Presentation.js" as Presentation
import "ui" as UI

PluginComponent {
    id: root
    layerNamespacePlugin: "awccControls"
    popoutWidth: Presentation.options(settingsData,false).panelWidth
    // Only the first frame: DMS then follows the panel's own height, which AwccPanel caps at the screen.
    popoutHeight: 690
    // One plugin, three bar widgets. DMS sets variantId after creation for "awccControls:cpu" / "awccControls:gpu";
    // a bare "awccControls" entry (no variant) is the thermal-mode chip.
    property string variantId: ""
    property var variantData: null
    readonly property string device: variantId === "cpu" || variantId === "gpu" ? variantId : "mode"
    property bool registered: false
    property bool watchingPanel: false
    property var leasedController: null
    property var controller: pluginService?.pluginDaemonInstances[pluginId] ?? null
    // Settings previews and test fixtures can render a widget with settings other than the stored ones.
    property var settingsOverride: null
    readonly property var settingsData: settingsOverride ?? pluginData ?? {}
    property alias fan: fanBar
    readonly property var appearance: Presentation.options(settingsData,false)
    readonly property string barDisplay: appearance.barDisplay
    readonly property bool showStatusBadge: appearance.showStatusBadge
    readonly property real barTextScale: appearance.barPillTextSize / 100
    // Each confirmed mode gets its own glyph, the same ones the panel's profile buttons use.
    readonly property string modeGlyph: ({"Battery Saver":"battery_saver","Quiet":"volume_off","Balanced":"balance",
        "Performance":"speed","G-Mode":"rocket_launch","Custom":"tune"})[controller?.displayIdentity?.mode] ?? "mode_fan"
    readonly property string modeExtra: Presentation.modeExtra(settingsData, typeof controller?.metricNumber === "function" ? controller.metricNumber("power_limit_w") : null, controller?.displayIdentity?.turbo ?? null)
    readonly property string modeText: (controller?.displayIdentity?.mode ?? "Reading…") + (modeExtra !== "" ? "  ·  " + modeExtra : "")
    // Watts come from live telemetry, so the chip holds a telemetry lease only while it shows them.
    readonly property bool wantsTelemetry: device === "mode" && (appearance.barModeExtra === "watts" || appearance.barModeExtra === "both")
    property var leasedTelemetry: null
    function syncTelemetry() {
        if (!registered) return;
        const next = wantsTelemetry && effectiveVisible ? controller : null;
        if (leasedTelemetry === next) return;
        if (leasedTelemetry) leasedTelemetry.telemetrySubscribers--;
        leasedTelemetry = next;
        if (next) next.telemetrySubscribers++;
    }
    onWantsTelemetryChanged: syncTelemetry()
    onEffectiveVisibleChanged: syncTelemetry()
    // A known mode shows in its own colour (as in the panel and pop-up); the accent setting covers the rest.
    readonly property string shownMode: controller?.displayIdentity?.mode ?? ""
    readonly property color accent: shownMode ? Presentation.modeTone(shownMode, Theme)
        : settingsData.accentRole === "secondary" ? Theme.secondary : settingsData.accentRole === "tertiary" ? Theme.tertiary : Theme.primary
    readonly property bool colorAnimOk: !DC.Style.reduceMotion && DC.Style.currentAnimationSpeed !== DC.Style.AnimationSpeed.None

    // Control Center tile (the mode chip only): tap steps to the next mode, the arrow opens the mode switcher.
    ccWidgetIcon: device === "mode" ? modeGlyph : ""
    ccWidgetPrimaryText: "Thermal mode"
    ccWidgetSecondaryText: controller?.displayIdentity?.mode ?? "Reading…"
    ccWidgetIsActive: shownMode !== ""
    onCcWidgetToggled: if (controller?.canAct) controller.act("cycle", 1)
    ccDetailHeight: 150
    ccDetailContent: Component {
        UI.DesktopModes {
            objectName: "ccModes"
            controller: root.controller
            contentColor: Theme.surfaceText
        }
    }

    function syncPanel() {
        if (!registered) return;
        const next = interactionActive ? controller : null;
        if (leasedController === next) return;
        if (leasedController) leasedController.expandedPanels--;
        leasedController = next;
        watchingPanel = !!next;
        if (leasedController) leasedController.expandedPanels++;
    }
    onInteractionActiveChanged: syncPanel()
    Component.onCompleted: {
        registered = true;
        syncPanel();
        syncTelemetry();
    }
    Component.onDestruction: {
        registered = false;
        if (leasedController) leasedController.expandedPanels--;
        leasedController = null;
        if (leasedTelemetry) leasedTelemetry.telemetrySubscribers--;
        leasedTelemetry = null;
    }
    UI.FanBar {
        id: fanBar
        host: root
        settingsOverride: root.settingsOverride
        device: root.device === "gpu" ? "gpu" : "cpu"
        active: root.registered && root.device !== "mode"
    }
    // Fan pills only open the panel; right-click does nothing.
    pillRightClickAction: device === "mode" ? null : () => {}
    horizontalBarPill: Component {
        Loader { sourceComponent: root.device === "mode" ? modeHorizontal : fanBar.horizontalPill }
    }
    verticalBarPill: Component {
        Loader { sourceComponent: root.device === "mode" ? modeVertical : fanBar.verticalPill }
    }
    property Component modeHorizontal: Component {
        Row {
            spacing: Theme.spacingXS
            UI.ShapeIcon { objectName: "modeIcon"; visible: root.barDisplay !== "text_only"; mode: root.controller?.displayIdentity?.mode ?? ""; icon: mode ? "" : root.modeGlyph; filled: !!root.controller?.identity; color: root.accent; size: root.iconSize + 4; glyphScale: 0.62; anchors.verticalCenter: parent.verticalCenter }
            StyledText {
                objectName: "modeLabel"
                visible: root.barDisplay !== "icon_only"
                text: root.modeText
                elide: Text.ElideRight
                maximumLineCount: 1
                Accessible.name: text + (root.controller?.stale ? ", last confirmed; status stale" : "")
                font.pixelSize: root.textSize * root.barTextScale
                font.weight: Font.DemiBold
                color: Theme.surfaceText
                Behavior on color { enabled: root.colorAnimOk; DC.DColorAnim {} }
                anchors.verticalCenter: parent.verticalCenter
                StateLayer {
                    acceptedButtons: Qt.NoButton
                    cursorShape: Qt.ArrowCursor
                    stateColor: "transparent"
                    enableRipple: false
                    Accessible.description: root.controller?.error || (root.controller?.stale ? "Last confirmed mode; status stale" : root.controller?.pending ? "Applying thermal control" : "Confirmed thermal mode")
                }
            }
            Item {
                visible: root.showStatusBadge && !!(root.controller?.stale || root.controller?.pending)
                width: Theme.iconSizeSmall
                height: width
                anchors.verticalCenter: parent.verticalCenter
                DIcon {
                    visible: !!root.controller?.stale
                    anchors.centerIn: parent
                    name: "warning"
                    size: parent.width
                    color: Theme.error
                    Accessible.ignored: true
                }
                UI.PendingGlyph {
                    objectName: "pendingGlyph"
                    visible: !root.controller?.stale
                    anchors.centerIn: parent
                    size: parent.width
                    color: Theme.primary
                }
            }
        }
    }
    property Component modeVertical: Component {
        Column {
            spacing: Theme.spacingXS
            UI.ShapeIcon {
                objectName: "modeIcon"
                visible: root.barDisplay !== "text_only"
                mode: root.controller?.displayIdentity?.mode ?? ""
                icon: mode ? "" : root.modeGlyph
                filled: !!root.controller?.identity
                color: root.accent
                size: root.iconSize + 4
                glyphScale: 0.62
                anchors.horizontalCenter: parent.horizontalCenter
            }
            Item {
                visible: root.barDisplay !== "icon_only"
                // Reserve the rotated word's real bounds, keeping normal glyph order.
                implicitWidth: verticalLabel.implicitHeight
                implicitHeight: verticalLabel.implicitWidth
                anchors.horizontalCenter: parent.horizontalCenter
                StyledText {
                    id: verticalLabel
                    objectName: "modeLabel"
                    visible: root.barDisplay !== "icon_only"
                    anchors.centerIn: parent
                    rotation: -90
                    text: root.controller?.displayIdentity?.mode ?? "Reading…"
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    maximumLineCount: 1
                    Accessible.name: text + (root.controller?.stale ? ", last confirmed; status stale" : "")
                    font.pixelSize: root.textSize * root.barTextScale
                    font.weight: Font.DemiBold
                    color: Theme.surfaceText
                    Behavior on color { enabled: root.colorAnimOk; DC.DColorAnim {} }
                    StateLayer {
                        acceptedButtons: Qt.NoButton
                        cursorShape: Qt.ArrowCursor
                        stateColor: "transparent"
                        enableRipple: false
                        Accessible.description: root.controller?.error || (root.controller?.stale ? "Last confirmed mode; status stale" : root.controller?.pending ? "Applying thermal control" : "Confirmed thermal mode")
                    }
                }
            }
            Item {
                objectName: "statusBadge"
                visible: root.showStatusBadge && !!(root.controller?.stale || root.controller?.pending)
                width: Theme.iconSizeSmall
                height: width
                anchors.horizontalCenter: parent.horizontalCenter
                DIcon {
                    objectName: "statusIcon"
                    visible: !!root.controller?.stale
                    anchors.centerIn: parent
                    name: "warning"
                    size: parent.width
                    color: Theme.error
                    Accessible.ignored: true
                }
                UI.PendingGlyph {
                    objectName: "pendingGlyph"
                    visible: !root.controller?.stale
                    anchors.centerIn: parent
                    size: parent.width
                    color: Theme.primary
                }
            }
        }
    }
    onControllerChanged: { syncPanel(); syncTelemetry(); }
    popoutContent: Component {
        Item {
            id: panelHost
            implicitWidth: panelLoader.item?.implicitWidth ?? 0
            implicitHeight: panelLoader.item?.implicitHeight ?? 0
            // Loaded by URL so each installed release directory gets its own panel type.
            Loader {
                id: panelLoader
                anchors.fill: parent
                Component.onCompleted: setSource("ui/AwccPanel.qml", {
                    service: Qt.binding(() => root.controller),
                    panelOpen: Qt.binding(() => root.interactionActive),
                    settings: Qt.binding(() => root.settingsData),
                    pluginService: Qt.binding(() => root.pluginService),
                    screenName: Qt.binding(() => root.parentScreen?.name ?? "")
                })
                onStatusChanged: {
                    if (status === Loader.Error)
                        console.error("awccControls panel load failed: " + source);
                }
                Connections {
                    target: panelLoader.item
                    ignoreUnknownSignals: true
                    function onControlPanelRequested() { root.closePopout(); root.controller?.openControlPanel?.(); }
                    function onSettingsRequested() {
                        root.closePopout();
                        // Works before the settings window was ever built: the tab is kept until it loads.
                        PopoutService.openSettingsWithTab("plugin:awccControls");
                    }
                }
            }
        }
    }
}
