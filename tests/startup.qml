import QtQuick
import Quickshell
import "./Dell" as Dell
ShellRoot {
    Component.onCompleted: {
        // A missing executable stands in for a launcher that cannot start.
        Dell.DellService.executable = "/nonexistent-dell-startup-fixture/dell-g15-mode";
        Dell.DellService.subscribers++;
    }
    Timer {
        interval: 1800
        running: true
        onTriggered: {
            if (Dell.DellService.busy || Dell.DellService.healthy || !Dell.DellService.error)
                console.error("DELL_SMOKE_FAIL: failed launcher left requests wedged");
            else console.info("DELL_SMOKE_PASS: failed launcher releases request ownership");
            Qt.quit();
        }
    }
}
