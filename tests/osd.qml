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
    property string centre: ""
    readonly property var modes: ["Quiet", "Balanced", "Performance", "Battery Saver", "Custom", "G-Mode", "Balanced"]
    function check(ok, text) { if (!ok) throw new Error(text); }
    function all(item, name, out) {
        out = out || [];
        if (item?.objectName === name) out.push(item);
        for (var child of item?.children ?? []) all(child, name, out);
        return out;
    }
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
        delegate: UI.AwccModeOSD { controller: fake; Component.onCompleted: root.osd = this }
    }
    Component.onCompleted: { DC.Style.theme = Theme; DC.Style.settings = SettingsData; }
    Timer {
        interval: 450; repeat: true; running: root.osd !== null
        onTriggered: {
            try {
                var stage = root.osd.contentLoader.item;
                if (root.centre) {
                    check(stage.presets[stage.position % 4] === root.centre, "the strip centres " + root.centre + " (position " + stage.position + ", target " + stage.target + ")");
                    root.centre = "";
                }
                if (step === 0) {
                    if (SessionData.suppressOSD) return;
                    check(root.osd.mode === "Balanced" && !root.osd.shouldBeVisible, "the first read only primes the pop-up");
                    fake.queueTargets = ["Performance", "Battery Saver"];
                } else if (step === 1) {
                    check(root.osd.shouldBeVisible, "a queued change opens the pop-up");
                    check(root.osd.shownText === "Performance", "the pop-up shows the target mode while applying");
                    check(named(stage, "modeStrip").visible && stage.position % 4 === 3, "the strip moves to Performance");
                    check(all(stage, "liquid").some(l => l.height < l.parent.height), "the target icon is still filling while applying");
                    check(named(stage, "applyingLine").amplitude > 0, "the line under the target is a moving wave while applying");
                    fake.queueTargets = [];
                } else if (step >= 2 && step < 2 + root.modes.length) {
                    var mode = root.modes[step - 2];
                    fake.displayIdentity = {mode: mode, turbo: "efficient"};
                    check(root.osd.mode === mode && root.osd.shownText === mode, "confirmed " + mode);
                    check(!stage.applying && named(stage, "applyingLine").amplitude < 0.5, "the wave has flattened into a line once confirmed");
                    check(all(stage, "liquid").every(l => l.height === l.parent.height || !l.parent.visible), "every icon is full once confirmed");
                    var special = mode === "Custom" || mode === "G-Mode";
                    check(named(stage, "specialMode").visible === special && named(stage, "modeStrip").visible === !special, "Custom and G-Mode stand apart from the strip: " + mode);
                    // The strip moves at the end of the event loop; checked on the next step.
                    root.centre = special ? "" : mode;
                } else if (step === 2 + root.modes.length) {
                    fake.rejectedAt = Date.now();
                    check(named(stage, "modeSubtitle") === null, "no description text anywhere");
                    SettingsData.reduceMotion = true;
                    fake.queueTargets = ["Quiet"];
                } else if (step === 3 + root.modes.length) {
                    check(stage.position % 4 === 1, "reduced motion: the strip jumps straight to Quiet");
                    fake.queueTargets = []; fake.displayIdentity = {mode: "Quiet", turbo: "efficient"};
                    SettingsData.reduceMotion = false;
                    if (Quickshell.env("DELL_TEST_VISUAL") !== "1") {
                        console.info("DELL_SMOKE_PASS: mode pop-up applies, confirms every mode and reports a full queue");
                        Qt.quit(); return;
                    }
                } else if (step >= 4 + root.modes.length) {
                    // Visual only: alternate "set state" and "capture" ticks.
                    var shots = [["Battery Saver", false], ["Quiet", false], ["Balanced", false], ["Performance", false], ["Performance", true], ["G-Mode", true], ["G-Mode", false], ["Custom", true], ["Custom", false]];
                    var n = step - 4 - root.modes.length, shot = shots[Math.floor(n / 2)];
                    if (!shot) { console.info("DELL_SMOKE_PASS: mode pop-up screenshots saved"); Qt.quit(); return; }
                    if (n % 2 === 0) {
                        if (shot[1]) fake.queueTargets = [shot[0]];
                        else { fake.queueTargets = []; fake.displayIdentity = {mode: shot[0], turbo: "full"}; }
                    } else {
                        var name = "osd-" + shot[0].toLowerCase().replace(" ", "-") + (shot[1] ? "-applying" : "");
                        // The container, not the content: it carries the pop-up's own background.
                        root.osd.contentLoader.parent.grabToImage(r => r.saveToFile(Quickshell.env("DELL_SHOT_DIR") + "/" + name + ".png"));
                    }
                }
                step++;
            } catch (error) { console.error("DELL_SMOKE_FAIL: " + error.message); Qt.quit(); }
        }
    }
    Timer { interval: 30000; running: true; onTriggered: { console.error("DELL_SMOKE_FAIL: osd timeout"); Qt.quit(); } }
}
