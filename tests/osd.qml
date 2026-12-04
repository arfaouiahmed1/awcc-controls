import QtQuick
import Quickshell
import qs.Common
import qs.DCommon.Common as DC
import "./Dell/ui" as UI

// Mode pop-up: applying ring, per-mode confirm animation for every mode, queue-full notice. Fake controller only.
ShellRoot {
    id: root
    property int step: 0
    property var osd: null
    readonly property var modes: ["Quiet", "Balanced", "Performance", "Battery Saver", "Custom", "G-Mode", "Balanced"]
    function check(ok, text) { if (!ok) throw new Error(text); }
    function named(item, name) {
        if (item?.objectName === name) return item;
        for (var child of item?.children ?? []) { var found = named(child, name); if (found) return found; }
        return null;
    }
    QtObject {
        id: fake
        property var displayIdentity: ({mode: "Balanced", turbo: "efficient"})
        property var queueTargets: []
        property double rejectedAt: 0
    }
    Variants {
        model: Quickshell.screens.slice(0, 1)
        delegate: UI.DellModeOSD { controller: fake; Component.onCompleted: root.osd = this }
    }
    Component.onCompleted: { DC.Style.theme = Theme; DC.Style.settings = SettingsData; }
    Timer {
        interval: 450; repeat: true; running: root.osd !== null
        onTriggered: {
            try {
                var stage = root.osd.contentLoader.item;
                if (step === 0) {
                    if (SessionData.suppressOSD) return;
                    check(root.osd.mode === "Balanced" && !root.osd.shouldBeVisible, "the first read only primes the pop-up");
                    fake.queueTargets = ["Performance", "Battery Saver"];
                } else if (step === 1) {
                    check(root.osd.shouldBeVisible, "a queued change opens the pop-up");
                    check(root.osd.shownText === "Performance" && root.osd.shownSubtitle === "Applying · then Battery Saver", "applying text: " + root.osd.shownSubtitle);
                    check(named(stage, "modeStrip").visible && stage.position % 4 === 3, "the strip moves to Performance");
                    check(named(stage, "applyingLine").width < named(stage, "applyingLine").full, "the line under the target fills while applying");
                    fake.queueTargets = [];
                } else if (step >= 2 && step < 2 + root.modes.length) {
                    var mode = root.modes[step - 2];
                    fake.displayIdentity = {mode: mode, turbo: "efficient"};
                    check(root.osd.mode === mode && root.osd.shownText === mode, "confirmed " + mode);
                    check(!stage.applying && named(stage, "applyingLine").width === named(stage, "applyingLine").full, "a confirmed mode has a full line");
                    var special = mode === "Custom" || mode === "G-Mode";
                    check(named(stage, "specialMode").visible === special && named(stage, "modeStrip").visible === !special, "Custom and G-Mode stand apart from the strip: " + mode);
                    if (!special) check(stage.presets[stage.position % 4] === mode, "the strip centres " + mode + " (position " + stage.position + ", target " + stage.target + ", shown " + root.osd.shownMode + ")");
                } else if (step === 2 + root.modes.length) {
                    fake.rejectedAt = Date.now();
                    check(root.osd.shownSubtitle.indexOf("Queue full") === 0, "a refused press says the queue is full");
                    SettingsData.reduceMotion = true;
                    fake.queueTargets = ["Quiet"];
                } else if (step === 3 + root.modes.length) {
                    check(named(stage, "applyingLine").width === named(stage, "applyingLine").full && stage.position % 4 === 1, "reduced motion: no fill animation, the strip jumps straight to Quiet");
                    fake.queueTargets = []; fake.displayIdentity = {mode: "Quiet", turbo: "efficient"};
                    SettingsData.reduceMotion = false;
                    console.info("DELL_SMOKE_PASS: mode pop-up applies, confirms every mode and reports a full queue");
                    Qt.quit(); return;
                }
                step++;
            } catch (error) { console.error("DELL_SMOKE_FAIL: " + error.message); Qt.quit(); }
        }
    }
    Timer { interval: 15000; running: true; onTriggered: { console.error("DELL_SMOKE_FAIL: osd timeout"); Qt.quit(); } }
}
