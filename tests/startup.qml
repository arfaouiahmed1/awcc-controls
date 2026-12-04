import QtQuick
import Quickshell
import "./Dell" as Dell
ShellRoot {
    Component.onCompleted: {
        // A missing executable stands in for a launcher that cannot start.
        Dell.AwccService.executable = "/nonexistent-dell-startup-fixture/awcc-controls";
        Dell.AwccService.subscribers++;
    }
    Timer {
        interval: 1800
        running: true
        onTriggered: {
            if (Dell.AwccService.busy || Dell.AwccService.healthy || !Dell.AwccService.error)
                console.error("DELL_SMOKE_FAIL: failed launcher left requests wedged");
            else console.info("DELL_SMOKE_PASS: failed launcher releases request ownership");
            Qt.quit();
        }
    }
}
