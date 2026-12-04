import QtQuick
import Quickshell
import qs.Common
import qs.DCommon.Common as DC
import "./Dell" as Dell
import "./Dell/runtime" as Runtime

ShellRoot {
    id: root
    property var runtime: null
    property var widget: null
    property var pill: null
    property var view: null
    property var stub: null
    property var beforeIdentity: null
    property string testDir: Quickshell.env("DELL_TEST_DIR")
    property int step: 0

    function named(item, name) {
        if (item.objectName === name) return item;
        for (var child of item.children ?? []) {
            var result = named(child, name);
            if (result) return result;
        }
        return null;
    }
    function button(item, label) {
        if (item.Accessible.name === label && typeof item.click === "function") return item;
        for (var child of item.children ?? []) {
            var result = button(child, label);
            if (result) return result;
        }
        return null;
    }
    function textItem(item, text) {
        if (typeof item.text === "string" && item.text === text) return item;
        for (var child of item.children ?? []) {
            var result = textItem(child, text);
            if (result) return result;
        }
        return null;
    }
    function texts(item, out) {
        if (typeof item.text === "string") out.push(item.text);
        for (var child of item.children ?? []) texts(child, out);
        return out;
    }
    function settle(item) {
        for (var child of item.children ?? []) settle(child);
        if (typeof item.forceLayout === "function") item.forceLayout();
    }
    function check(condition, reason) {
        if (!condition) throw new Error(reason);
    }
    function checkNoPlaceholder() {
        check(textItem(pill, "Dell") === null, "bar must never fall back to a placeholder identity");
    }
    function fail(error) {
        console.error("DELL_SMOKE_FAIL: " + error.message);
        capture.stop();
        Qt.quit();
    }

    FloatingWindow {
        id: window
        implicitWidth: 760
        implicitHeight: 740
        visible: false
        color: Theme.surface
        Item { id: content; anchors.fill: parent; anchors.margins: 16 }
    }
    Component { id: runtimeComponent; Runtime.AwccRuntime {} }
    Component {
        id: serviceStub
        QtObject {
            property var pluginDaemonInstances: ({})
            property var availablePlugins: ({awccControls: {componentPaths: {widget: "./AwccControls.qml", daemon: "./runtime/AwccRuntime.qml"}}})
            signal pluginDataChanged(string pluginId)
            function getPluginVariants(id) { return [] }
            function forceRescanPlugin(id) { console.info("DELL_UNEXPECTED_RESCAN"); }
        }
    }
    Component { id: plugin; Dell.AwccControls {} }

    Component.onCompleted: {
        DC.Style.theme = Theme;
        runtime = runtimeComponent.createObject(root, {executable: Quickshell.env("DELL_TEST_BACKEND")});
        stub = serviceStub.createObject(root);
        widget = plugin.createObject(content, {pluginService: stub, pluginId: "awccControls", barThickness: 48});
        pill = widget.horizontalBarPill.createObject(content);
        check(textItem(pill, "Reading…") !== null, "unread bar must say Reading…, not impersonate a mode");
        checkNoPlaceholder();
        stub.pluginDaemonInstances = ({awccControls: runtime});
        check(widget.controller === runtime, "widget must resolve the Dux-managed daemon");
        view = widget.popoutContent.createObject(content, {width: 728});
        runtime.subscribers = 1;
    }

    Timer {
        interval: 100
        repeat: true
        running: true
        onTriggered: {
            try {
                if (step === 0) {
                    if (!runtime.healthy) return;
                    check(runtime.displayIdentity?.mode === "Quiet", "first confirmed read must be shown");
                    check(textItem(pill, "Quiet") !== null, "bar shows the confirmed mode");
                    check(textItem(pill, "Quiet").Accessible.name.indexOf("stale") < 0, "fresh bar is not stale");
                    checkNoPlaceholder();
                    check(named(view, "presetGroup").currentIndex === 1, "panel shares the daemon's confirmed mode");
                    check(button(view, "Efficient").enabled && button(view, "Full").enabled, "confirmed Quiet permits all turbo modes");
                    console.info("DELL_RUNTIME_PASS: first read, no placeholder, shared UI");
                    step = 1;
                } else if (step === 1) {
                    beforeIdentity = runtime.confirmedIdentity;
                    runtime.refresh();
                    check(runtime.busy, "background read is in flight");
                    check(runtime.canAct, "background reads must not revoke action availability");
                    check(button(view, "Efficient").enabled, "background reads must not disable controls");
                    check(button(view, "Refresh status").enabled, "background reads must not disable refresh");
                    console.info("DELL_RUNTIME_PASS: background read keeps controls stable");
                    step = 2;
                } else if (step === 2) {
                    if (runtime.busy) return;
                    check(!runtime.stale, "completed read is fresh");
                    check(runtime.confirmedIdentity === beforeIdentity, "unchanged identity keeps its object");
                    check(textItem(pill, "Quiet") !== null, "bar text did not flash");
                    checkNoPlaceholder();
                    console.info("DELL_RUNTIME_PASS: unchanged identity, no flash");
                    step = 3;
                } else if (step === 3) {
                    Quickshell.execDetached(["touch", testDir + "/fail_reads"]);
                    runtime.refresh();
                    console.info("DELL_RUNTIME_PASS: injected read failure");
                    step = 4;
                } else if (step === 4) {
                    if (runtime.busy) return;
                    check(!runtime.healthy, "failed read is unhealthy");
                    check(runtime.displayIdentity?.mode === "Quiet", "last confirmed identity is retained");
                    check(runtime.stale, "retained identity is marked stale");
                    check(!runtime.canAct, "stale identity must not authorize actions");
                    check(!button(view, "Full").enabled, "stale status disables actions");
                    check(button(view, "Refresh status").enabled, "stale status still allows retry");
                    var stale = textItem(pill, "Quiet");
                    check(stale !== null && stale.Accessible.name.indexOf("stale") >= 0, "bar keeps the confirmed mode and announces staleness");
                    check(named(view, "presetGroup").currentIndex === 1, "panel retains the confirmed selection");
                    check(named(view, "panelStatus").text.indexOf("unavailable") >= 0, "panel reports the failed status");
                    checkNoPlaceholder();
                    console.info("DELL_RUNTIME_PASS: retained confirmed mode survives a failed read");
                    step = 5;
                } else if (step === 5) {
                    Quickshell.execDetached(["rm", "-f", testDir + "/fail_reads"]);
                    runtime.refresh();
                    step = 6;
                } else if (step === 6) {
                    if (runtime.busy) return;
                    check(runtime.healthy && !runtime.stale, "recovery refreshes health");
                    check(textItem(pill, "Quiet") !== null && textItem(pill, "Quiet").Accessible.name.indexOf("stale") < 0, "bar clears staleness");
                    check(runtime.canAct && button(view, "Efficient").enabled && button(view, "Full").enabled, "recovery restores all turbo actions");
                    checkNoPlaceholder();
                    console.info("DELL_SMOKE_PASS: managed daemon, retained identity and stable controls");
                    capture.stop();
                    Qt.quit();
                }
            } catch (error) {
                fail(error);
            }
        }
    }
    Timer { id: capture; interval: 20000; running: true; onTriggered: fail(new Error("timeout")) }
}
