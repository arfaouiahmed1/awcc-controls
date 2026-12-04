import QtQuick
import Quickshell
import qs.Common
import qs.DCommon.Common as DC
import "./Dell/ui" as UI

// Frames for the README GIF: the real mode pop-up through a few Alt+Q presses, saved as osd-frame-NNN.png.
// Fake controller only. Assemble with ImageMagick (see the --osd-motion note in tests/smoke.py).
ShellRoot {
    id: root
    property var osd: null
    property int frame: 0
    property double started: 0
    // [time in ms, change]: press = a queued target (applying), confirm = the read-back arrives.
    readonly property var script: [
        [300, {queue: ["Performance"]}], [1300, {confirm: "Performance"}],
        [2100, {queue: ["Battery Saver"]}], [3100, {confirm: "Battery Saver"}],
        [3900, {queue: ["Quiet"]}], [4900, {confirm: "Quiet"}],
        [5700, {queue: ["Balanced"]}], [6700, {confirm: "Balanced"}],
        [7900, {end: true}]
    ]
    property int next: 0
    QtObject {
        id: fake
        property var displayIdentity: ({mode: "Balanced", turbo: "efficient"})
        property var queueTargets: []
        property double rejectedAt: 0
    }
    Variants {
        model: Quickshell.screens.slice(0, 1)
        delegate: UI.AwccModeOSD { controller: fake; autoHideInterval: 60000; Component.onCompleted: root.osd = this }
    }
    Component.onCompleted: { DC.Style.theme = Theme; DC.Style.settings = SettingsData; }
    Timer {
        // ~15 frames a second.
        interval: 66; repeat: true; running: root.osd !== null && !SessionData.suppressOSD
        onTriggered: {
            if (root.started === 0) root.started = Date.now();
            var t = Date.now() - root.started;
            while (root.next < root.script.length && root.script[root.next][0] <= t) {
                var step = root.script[root.next++][1];
                if (step.end) { console.info("DELL_SMOKE_PASS: pop-up frames saved: " + root.frame); Qt.quit(); return; }
                if (step.queue) fake.queueTargets = step.queue;
                if (step.confirm) { fake.displayIdentity = {mode: step.confirm, turbo: "efficient"}; fake.queueTargets = []; }  // the runtime's order
            }
            if (!root.osd.shouldBeVisible) return;
            var n = root.frame++;
            root.osd.contentLoader.parent.grabToImage(r => r.saveToFile(Quickshell.env("DELL_SHOT_DIR") + "/osd-frame-" + String(n).padStart(3, "0") + ".png"));
        }
    }
    Timer { interval: 30000; running: true; onTriggered: { console.error("DELL_SMOKE_FAIL: pop-up frames timeout"); Qt.quit(); } }
}
