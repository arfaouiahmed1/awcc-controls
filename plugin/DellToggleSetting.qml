import QtQuick
import qs.Modules.Plugins

ToggleSetting {
    id: root
    // Dux's row has a visible label but does not pass it to its nested switch.
    function labelSwitch(item) {
        if (item.focusTarget && typeof item.handleClick === "function")
            item.Accessible.name = Qt.binding(() => root.label);
        for (var child of item.children ?? []) labelSwitch(child);
    }
    Component.onCompleted: Qt.callLater(() => labelSwitch(root))
}
