import QtQuick
import qs.Common
import qs.Modules.Plugins
import qs.Services
import "ui" as DellUI

// Shared page for the CPU and GPU fan widgets. Both edit the same Dell G15 settings.
PluginSettings {
    id: root
    pluginId: "dellG15"
    property var controller: PluginService.pluginDaemonInstances.dellG15 ?? null
    property var viewSettings: ({})
    function reloadSettings() {
        var data = Object.assign({}, SettingsData.pluginSettings.dellG15 ?? {});
        viewSettings = data;
    }
    Component.onCompleted: Qt.callLater(reloadSettings)
    Connections {
        target: SettingsData
        function onPluginSettingsChanged() { root.reloadSettings(); }
    }
    Item {
        width: parent.width
        implicitHeight: view.implicitHeight
        height: implicitHeight
        function loadValue() { root.reloadSettings(); }
        DellUI.DellSettingsView {
            id: view
            width: parent.width
            category: "fan"
            fixedCategory: true
            heading: "Bar fans."
            settings: root.viewSettings
            service: root.controller
            editingEnabled: root.pluginService !== null && root.hasPermission
            onSettingEdited: (key, value) => root.saveValue(key, value)
        }
    }
}
