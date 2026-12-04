import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.DCommon.Common as DC
import "./Dell" as Dell

ShellRoot {
    id: root
    property var widget: null
    property var view: null
    FloatingWindow {
        visible: false
        Item { id: content; width:728; height:690 }
    }
    Component.onCompleted: {
        // Exercise a warm engine, not Quickshell's automatic full-config reload.
        Quickshell.watchFiles = false;
        DC.Style.theme = Theme;
        Dell.DellService.executable = Quickshell.env("DELL_TEST_BACKEND");
        var old = Qt.createComponent(Qt.resolvedUrl("Dell/DellG15.qml"));
        if (old.status !== Component.Ready) {
            console.error("DELL_SMOKE_FAIL: old module did not warm " + old.errorString());
            Qt.quit();
            return;
        }
        old.createObject(content);
        upgrade.running = true;
    }
    Process {
        id: upgrade
        command: ["python3", Quickshell.env("DELL_UPGRADE_SCRIPT"), Quickshell.env("DELL_UPGRADE_SOURCE"), Quickshell.env("DELL_UPGRADE_DEST")]
        onExited: (code, status) => {
            if (code !== 0) { console.error("DELL_SMOKE_FAIL: fixture upgrade failed"); Qt.quit(); return; }
            var updated = Qt.createComponent(Qt.resolvedUrl("Dell/DellG15.qml?revision=1"));
            if (updated.status !== Component.Ready) {
                console.error("DELL_SMOKE_FAIL: warm module reload " + updated.errorString());
                Qt.quit();
                return;
            }
            root.widget = updated.createObject(content);
            root.view = root.widget.popoutContent.createObject(content,{width:728});
            if (!root.view) { console.error("DELL_SMOKE_FAIL: new popout unavailable"); Qt.quit(); return; }
            console.info("DELL_SMOKE_PASS: new panel loads after warming the old module cache");
            Qt.quit();
        }
    }
    Timer { interval:5000; running:true; onTriggered: { console.error("DELL_SMOKE_FAIL: warm reload timed out"); Qt.quit(); } }
}
