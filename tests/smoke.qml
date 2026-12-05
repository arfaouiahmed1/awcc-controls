import QtQuick
import Quickshell
import qs.Common
import qs.DCommon.Common as DC
import "./Dell" as Dell

ShellRoot {
    id: root
    property var widget: null
    property var view: null
    property int step: 0
    property var secondWidget: null
    property bool checkedPresentation: false
    property var buttons: ["Battery Saver", "Quiet", "Balanced", "Performance", "G-Mode", "Full", "G-Mode", "Off", "Efficient", "Refresh status"]
    function find(item, text, fan) {
        if ((item.text === text || item.Accessible.name === text) && typeof item.click === "function") {
            if (!fan) return item;
            for (var p = item.parent; p; p = p.parent) if (p.fan === fan) return item;
        }
        for (var child of item.children ?? []) {
            var match = find(child, text, fan);
            if (match) return match;
        }
        return null;
    }
    function named(item, name) {
        if (item.objectName === name) return item;
        for (var child of item.children ?? []) {
            var match = named(child, name);
            if (match) return match;
        }
        return null;
    }
    function require(condition, message) {
        if (!condition) {
            console.error("DELL_SMOKE_FAIL: " + message);
            Qt.quit();
            return false;
        }
        return true;
    }
    function settleLayouts(item) {
        for (var child of item.children ?? []) settleLayouts(child);
        if (typeof item.forceLayout === "function") item.forceLayout();
    }
    FloatingWindow {
        id: window
        implicitWidth: 760
        implicitHeight: 740
        visible: false
        color: "#202020"
        Item { id: content; anchors.fill: parent; anchors.margins: 16 }
    }
    Component { id: plugin; Dell.AwccControls {} }
    QtObject {
        id: stub
        property var pluginDaemonInstances: ({awccControls: Dell.AwccService})
        property var availablePlugins: ({awccControls: {componentPaths: {widget: "./AwccControls.qml", daemon: "./runtime/AwccRuntime.qml"}}})
        signal pluginDataChanged(string pluginId)
        function getPluginVariants(id) { return [] }
        function forceRescanPlugin(id) { console.info("DELL_UNEXPECTED_RESCAN"); }
    }
    Component.onCompleted: {
        DC.Style.theme = Theme;
        console.info("DELL_SMOKE_START");
        Dell.AwccService.executable = Quickshell.env("DELL_TEST_BACKEND");
        Dell.AwccService.expandedPanels++;
        Dell.AwccService.subscribers = 2;
        widget = plugin.createObject(content, {pluginService: stub, pluginId: "awccControls"});
        secondWidget = plugin.createObject(content, {pluginService: stub, pluginId: "awccControls"});
        if (widget.controller !== Dell.AwccService) {
            console.error("DELL_SMOKE_FAIL: widget did not resolve the managed daemon");
            Qt.quit();
            return;
        }
        view = widget.popoutContent.createObject(content, {width: 728});
    }
    Timer {
        interval: 120
        repeat: true
        running: true
        onTriggered: {
            if (!Dell.AwccService.canAct) return;
            root.settleLayouts(root.view);
            if (!root.checkedPresentation) {
                var deck = root.named(root.view, "thermalDeck");
                if (!root.require(deck && deck.height > 0, "confirmed mode needs the connected thermal deck")) return;
                if (!root.require(root.named(root.view,"cpuSensor")&&root.named(root.view,"gpuSensor"),"both sensor choices remain available")) return;
                if (!root.require(root.named(root.view,"instrumentValue").text === "60", "CPU temperature must use the real fixture reading")) return;
                if (!root.require(root.named(root.view,"instrumentSecondary").text.indexOf("Fan stopped") === 0, "a valid zero fan speed reads as stopped, never unavailable")) return;
                if (!root.require(root.named(root.view,"powerValue").text.indexOf("0") >= 0, "valid zero package power must stay visible")) return;
                if (!root.require(root.named(root.view, "presetGroup").currentIndex === 1, "only confirmed Quiet preset should be selected")) return;
                if (!root.require(root.named(root.view, "turboGroup").currentIndex === 1, "confirmed efficient turbo should be selected")) return;
                if (!root.require(root.named(root.view, "cpuFanGroup") === null && root.named(root.view, "gpuFanGroup") === null, "fan boost controls are gone")) return;
                root.checkedPresentation = true;
                console.info("DELL_PRESENTATION_PASS: truthful hero, metrics and selections");
            }
            if (root.step >= root.buttons.length) {
                console.info("DELL_GEOMETRY: content=" + root.view.height + " popout=" + root.widget.popoutHeight);
                var viewport = root.named(root.view, "panelViewport");
                console.info("DELL_LAYOUT: implicit=" + root.view.implicitHeight + " width=" + root.view.width + " viewportWidth=" + viewport.width + " scrollContent=" + viewport.contentHeight + " deck=" + root.named(root.view, "thermalDeck").height);
                if (!root.require(root.view.height > 300, "panel must have a usable viewport")) return;
                if (root.view.height + 32 > root.widget.popoutHeight) { console.error("DELL_SMOKE_FAIL: panel content exceeds popout height"); Qt.quit(); return; }
                if (Dell.AwccService.subscribers !== 2) { console.error("DELL_SMOKE_FAIL: shared service ownership"); Qt.quit(); return; }
                console.info("DELL_SMOKE_PASS: all listed controls dispatched against the inert backend");
                Qt.quit();
                return;
            }
            var entry = root.buttons[root.step];
            var label = typeof entry === "string" ? entry : entry.text;
            var button = root.find(root.view, label, entry.fan);
            if (!button) { console.error("DELL_SMOKE_FAIL: missing " + label); Qt.quit(); return; }
            console.info("DELL_CLICK: " + label);
            button.click();
            root.step++;
        }
    }
    Timer { interval: 18000; running: true; onTriggered: { console.error("DELL_SMOKE_FAIL: timeout " + Dell.AwccService.error); Qt.quit(); } }
}
