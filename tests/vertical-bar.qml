import QtQuick
import Quickshell
import qs.Common
import qs.DCommon.Common as DC
import "./Dell" as Dell
import "./Dell/Presentation.js" as Presentation

ShellRoot {
    id: root
    property var widget: null
    property var pill: null
    property int step: 0

    // No AwccService import/use: these controllers cannot poll or dispatch commands.
    component FakeController: QtObject {
        property var identity: null
        property var displayIdentity: null
        property bool stale: false
        property bool pending: false
        property string error: ""
        property int expandedPanels: 0
        property int telemetrySubscribers: 0
        function metricNumber(key) { return key === "power_limit_w" ? 42.4 : null; }
    }
    FakeController { id: first }
    FakeController { id: second }
    QtObject {
        id: stub
        property var pluginDaemonInstances: ({awccControls:first})
        property var availablePlugins: ({awccControls:{componentPaths:{daemon:"inert-fixture"}}})
        property int writes: 0
        property int rescans: 0
        signal pluginDataChanged(string pluginId)
        function getPluginVariants(id) { return []; }
        function savePluginData(id, key, value) { writes++; return false; }
        function forceRescanPlugin(id) { rescans++; }
    }
    QtObject { id: expansionHost; property var expansionOwner: null }
    QtObject {
        id: context
        property var host: expansionHost
        function dismissExpansion() { expansionHost.expansionOwner = null; }
    }
    FloatingWindow {
        visible: false
        implicitWidth: 200
        implicitHeight: 600
        Item { id: content; anchors.fill: parent }
    }
    Component { id: widgetComponent; Dell.AwccControls {} }
    function check(ok, reason) { if (!ok) throw new Error(reason); }
    function named(item, name) {
        if (item?.objectName === name) return item;
        for (var child of item?.children ?? []) {
            var found = named(child, name);
            if (found) return found;
        }
        return null;
    }
    function settle(item) {
        for (var child of item?.children ?? []) settle(child);
        if (typeof item?.forceLayout === "function") item.forceLayout();
    }
    function settings(display, scale, accent, badge) {
        widget.pluginData = {barDisplay:display,barPillTextSize:scale,accentRole:accent,showStatusBadge:badge};
        settle(pill);
    }
    function centered(item) {
        check(Math.abs(item.x + item.width / 2 - pill.width / 2) <= 0.5,
            "vertical content must be centered: " + item.objectName);
    }
    Component.onCompleted: {
        DC.Style.theme = Theme;
        widget = widgetComponent.createObject(content, {pluginId:"awccControls",pluginService:stub,surfaceContext:context,axis:{isVertical:true}});
        pill = widget.verticalBarPill.createObject(content);
    }
    Timer {
        interval: 100
        repeat: true
        running: true
        onTriggered: {
            try {
                var label = root.named(root.pill,"modeLabel");
                var icon = root.named(root.pill,"modeIcon");
                var badge = root.named(root.pill,"statusBadge");
                if (root.step === 0) {
                    root.check(label !== null && icon !== null && badge !== null, "vertical pill exposes mode text, icon and status badge");
                    root.check(label.text === "Reading…" && !icon.filled && !badge.visible, "first read is honest and has no fake warning");
                    root.check(first.expandedPanels === 0 && second.expandedPanels === 0, "closed widget owns no expanded-panel lease");
                    first.identity = {mode:"Balanced"};
                    first.displayIdentity = first.identity;
                    root.settings("icon_and_text",100,"primary",true);
                } else if (root.step === 1) {
                    root.check(label.visible && icon.visible && icon.filled && label.text === "Balanced", "vertical mode uses confirmed identity");
                    root.check(icon.color === Presentation.modeTone(icon.mode, Theme), "icon starts in its mode colour");
                    root.centered(icon);
                    var labelBounds = label.mapToItem(root.pill,0,0,label.width,label.height);
                    root.check(Math.abs(labelBounds.x + labelBounds.width / 2 - root.pill.width / 2) <= 0.5, "mode text is visually centered");
                    root.check(label.scale === 1 && label.text.indexOf("decnalaB") < 0, "mode glyphs are not mirrored or reversed");
                    expansionHost.expansionOwner = root.widget;
                    root.check(first.expandedPanels === 1, "opening acquires one lease");
                    root.widget.syncPanel();
                    root.check(first.expandedPanels === 1, "repeated sync does not duplicate lease");
                    root.settings("icon_only",150,"secondary",true);
                    first.pending = true;
                } else if (root.step === 2) {
                    root.check(!label.visible && icon.visible && icon.color === Presentation.modeTone(icon.mode, Theme), "icon-only applies live; the icon keeps its mode colour");
                    root.check(label.font.pixelSize === Math.round(root.widget.textSize * 1.5), "150 percent bar text scale");
                    root.check(badge.visible && root.named(badge,"pendingGlyph").visible && !root.named(badge,"statusIcon").visible, "pending badge is the animated M3 loading shape");
                    root.centered(badge);
                    root.widget.controller = second;
                    root.check(first.expandedPanels === 0 && second.expandedPanels === 1, "open controller replacement transfers the lease");
                    root.widget.controller = null;
                    root.check(second.expandedPanels === 0, "controller disappearance releases the lease");
                    root.widget.controller = first;
                    root.check(first.expandedPanels === 1, "controller reappearance reacquires the lease");
                    first.stale = true;
                    first.error = "Read-back failed";
                    root.settings("text_only",75,"tertiary",true);
                } else if (root.step === 3) {
                    root.check(label.visible && !icon.visible && label.text === "Balanced", "text-only retains last confirmed mode");
                    root.check(label.font.pixelSize === Math.round(root.widget.textSize * 0.75), "75 percent bar text scale");
                    root.check(icon.color === Presentation.modeTone(icon.mode, Theme), "a known mode keeps its colour whatever the accent setting");
                    root.check(label.Accessible.name.indexOf("status stale") >= 0, "stale status remains accessible");
                    root.check(badge.visible && root.named(badge,"statusIcon").name === "warning" && root.named(badge,"statusIcon").color === Theme.error, "stale warning takes priority over pending");
                    expansionHost.expansionOwner = null;
                    root.check(first.expandedPanels === 0, "closing releases the lease");
                    root.widget.controller = second;
                    root.check(second.expandedPanels === 0, "closed controller replacement acquires no lease");
                    root.widget.controller = first;
                    root.settings("text_only",150,"tertiary",false);
                    Theme.isLightMode = true;
                    Theme.fontScale = 2;
                } else if (root.step === 4) {
                    root.check(!badge.visible && label.visible, "badge preference suppresses pending/stale badge without hiding mode");
                    root.check(label.font.pixelSize === Math.round(root.widget.textSize * 1.5), "host large text and pill scale compose");
                    root.settle(root.pill);
                    var bounds = label.mapToItem(root.pill,0,0,label.width,label.height);
                    root.check(bounds.x >= -0.5 && bounds.x + bounds.width <= root.pill.width + 0.5 && bounds.y >= -0.5 && bounds.y + bounds.height <= root.pill.height + 0.5, "large mode text stays inside vertical pill");
                    first.displayIdentity = {mode:"Balanced", turbo:"efficient"};
                    root.check(root.widget.modeText === "Balanced", "no extra by default");
                    root.widget.pluginData = {barModeExtra:"turbo"};
                    root.check(root.widget.modeText === "Balanced  ·  Efficient" && first.telemetrySubscribers === 0, "turbo extra needs no telemetry lease: " + root.widget.modeText);
                    root.widget.pluginData = {barModeExtra:"both"};
                    root.check(root.widget.modeText === "Balanced  ·  Efficient · 42 W" && first.telemetrySubscribers === 1, "watts extra holds one telemetry lease: " + root.widget.modeText + " " + first.telemetrySubscribers);
                    root.widget.pluginData = {barModeExtra:"none"};
                    root.check(root.widget.modeText === "Balanced" && first.telemetrySubscribers === 0, "turning the extra off releases the lease");
                    root.widget.pluginData = {barModeExtra:"watts"};
                    root.check(first.telemetrySubscribers === 1, "watts re-acquires");
                    expansionHost.expansionOwner = root.widget;
                    root.check(first.expandedPanels === 1, "reopening acquires lease");
                    root.pill.destroy();
                    root.widget.destroy();
                } else {
                    root.check(first.expandedPanels === 0 && second.expandedPanels === 0 && first.telemetrySubscribers === 0, "destruction releases every lease");
                    root.check(stub.writes === 0 && stub.rescans === 0, "presentation never saves settings or rescans managed daemon");
                    console.info("DELL_SMOKE_PASS: vertical display, scaling, accents, badges and controller leases; no commands");
                    stop(); Qt.quit();
                }
                root.step++;
            } catch (error) {
                console.error("DELL_SMOKE_FAIL: " + error.message);
                stop(); Qt.quit();
            }
        }
    }
}
