import QtQuick
import Quickshell
import qs.Common
import qs.DCommon.Common as DC
import "./Dell/ui" as UI

// Tuning page against a fake service: warning before turning on, edits become verified actions,
// sustained/boost stay ordered, reset and reboot note appear only when they apply.
ShellRoot {
    id: root
    property var acts: []
    property int step: 0
    function check(ok, text) { if (!ok) throw new Error(text); }
    function named(item, name) {
        if (item?.objectName === name) return item;
        for (var child of item?.children ?? []) { var f = named(child, name); if (f) return f; }
        return null;
    }
    function setting(item, key) {
        if (item?.settingKey === key && item.visible) return item;
        for (var child of item?.children ?? []) { var f = setting(child, key); if (f) return f; }
        return null;
    }
    readonly property var defaults: ({"Battery Saver": {pl1: 20, pl2: 25, tcc: 80, turbo: "off", epp: "power"},
        "Quiet": {pl1: 30, pl2: 35, tcc: 85, turbo: "efficient", epp: "balance_power"},
        "Balanced": {pl1: 45, pl2: 65, tcc: 90, turbo: "efficient", epp: "balance_performance"},
        "Performance": {pl1: 55, pl2: 80, tcc: 92, turbo: "full", epp: "balance_performance"},
        "G-Mode": {pl1: 65, pl2: 95, tcc: 92, turbo: "full", epp: "performance"}})
    QtObject {
        id: fake
        property bool canAct: true
        property var tuning: ({enabled: false, modes: root.defaults, defaults: root.defaults, customised: [],
            limits: {power_min_w: 5, power_max_w: 115, tcc_min_c: 65, tcc_max_c: 95}, stock: {saved: false, clean: false}})
        function act(kind, value) { root.acts = root.acts.concat([{kind: kind, value: value}]); return true; }
    }
    FloatingWindow {
        visible: true; implicitWidth: 700; implicitHeight: 700; color: Theme.surface
        UI.AwccTuningView { id: view; width: 660; x: 20; y: 20; service: fake }
    }
    Component.onCompleted: { DC.Style.theme = Theme; DC.Style.settings = SettingsData; }
    Timer {
        interval: 200; repeat: true; running: true
        onTriggered: {
            try {
                if (step === 0) {
                    check(!named(view, "modeTuning").visible, "per-mode editor hidden while tuning is off");
                    check(!named(view, "tuningWarning").visible, "no warning until the switch is flipped");
                    named(view, "tuningToggle").toggled(true);
                } else if (step === 1) {
                    check(named(view, "tuningWarning").visible && root.acts.length === 0, "turning on asks first and writes nothing");
                    named(view, "tuningConfirm").clicked();
                    check(root.acts.length === 1 && root.acts[0].kind === "tuning" && root.acts[0].value === true, "confirm sends tuning on");
                    fake.tuning = Object.assign({}, fake.tuning, {enabled: true, stock: {saved: true, clean: true}});
                } else if (step === 2) {
                    check(named(view, "modeTuning").visible && !named(view, "tuningWarning").visible, "editor shows once on");
                    check(setting(view, "pl1").value === 45 && setting(view, "tcc").value === 90, "Balanced values are shown");
                    var rows = ["pl1", "pl2", "tcc", "turbo", "epp"].map(k => setting(view, k));
                    check(rows.every(r => r.width > 0), "every tuning row spans the page (a zero-width row is never laid out)");
                    check(!named(view, "tuningReset").visible, "no reset for an untouched mode");
                    view.apply("pl1", 70);
                    var a = root.acts[root.acts.length - 1];
                    check(a.kind === "modeTune" && a.value.mode === "balanced" && a.value.pl1 === 70 && a.value.pl2 === 70, "raising sustained past boost raises boost too");
                    view.apply("pl2", 30);
                    a = root.acts[root.acts.length - 1];
                    check(a.value.pl1 === 30 && a.value.pl2 === 30, "lowering boost below sustained lowers sustained too");
                    view.mode = "G-Mode";
                    view.apply("epp", "power");
                    a = root.acts[root.acts.length - 1];
                    check(a.value.mode === "gmode" && a.value.epp === "power" && a.value.pl1 === 65, "edits target the selected mode only");
                    var modes = Object.assign({}, root.defaults); modes["G-Mode"] = Object.assign({}, root.defaults["G-Mode"], {epp: "power"});
                    fake.tuning = Object.assign({}, fake.tuning, {modes: modes, customised: ["G-Mode"]});
                } else if (step === 3) {
                    check(named(view, "tuningReset").visible, "reset appears for a customised mode");
                    var before = root.acts.length;
                    view.reset();
                    var r = root.acts[root.acts.length - 1];
                    check(root.acts.length === before + 1 && r.value.epp === "performance" && r.value.pl2 === 95, "reset sends the defaults");
                    fake.canAct = false;
                    var n = root.acts.length;
                    view.apply("pl1", 50);
                    check(root.acts.length === n && !named(view, "tuningToggle").enabled, "nothing is sent while busy or read-only");
                    fake.canAct = true;
                    named(view, "tuningToggle").toggled(false);
                    check(root.acts[root.acts.length - 1].kind === "tuning" && root.acts[root.acts.length - 1].value === false, "turning off is immediate");
                    fake.tuning = Object.assign({}, fake.tuning, {enabled: false, stock: {saved: true, clean: false}});
                } else if (step === 4) {
                    check(named(view, "tuningRebootNote").visible, "unclean stock values ask for a restart instead of claiming a restore");
                    console.info("DELL_SMOKE_PASS: tuning page asks before enabling, sends ordered verified edits, resets and reports restarts");
                    Qt.quit(); return;
                }
                step++;
            } catch (error) { console.error("DELL_SMOKE_FAIL: " + error.message); Qt.quit(); }
        }
    }
    Timer { interval: 12000; running: true; onTriggered: { console.error("DELL_SMOKE_FAIL: tuning timeout"); Qt.quit(); } }
}
