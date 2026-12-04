import QtQuick
import qs.Common
import qs.DCommon.Widgets
import qs.Modules.Plugins
import qs.Services
import "ui" as DellUI
import "Presentation.js" as Presentation
import "." as Local

PluginSettings {
    id: root
    pluginId: "awccControls"
    property string instanceId: ""
    property var instanceData: null
    property var controller: pluginService?.pluginDaemonInstances?.awccControls ?? PluginService.pluginDaemonInstances.awccControls ?? null
    property var viewSettings: ({})

    function reloadSettings() {
        var data = root.instanceId ? Object.assign({}, SettingsData.pluginSettings.awccControls ?? {}) : {};
        for (var key of Presentation.keys.concat(["sensor"])) {
            var value = root.loadValue(key,null);
            if (value !== null && value !== undefined) data[key] = value;
        }
        viewSettings = data;
    }
    Component.onCompleted: Qt.callLater(reloadSettings)
    onInstanceDataChanged: Qt.callLater(reloadSettings)
    Connections {
        target: SettingsData
        function onPluginSettingsChanged() { root.reloadSettings(); }
    }

    function addFanPair() {
        if (!root.pluginService || !root.hasPermission) return;
        for (var sensor of ["cpu", "gpu"]) {
            var exists = (SettingsData.desktopWidgetInstances || []).some(item => item.widgetType === "awccControls" && (item.config?.sensor ?? "cpu") === sensor);
            if (exists) continue;
            var instance = SettingsData.createDesktopWidgetInstance("awccControls", sensor === "cpu" ? "CPU fan" : "GPU fan", {
                sensor: sensor, syncPositionAcrossScreens: true, displayPreferences: ["all"]
            });
            SessionData.updateDesktopWidgetInstancePosition(instance.id, "_synced", {
                anchorX: sensor === "cpu" ? "start" : "end", anchorY: "end", x: 0.03, y: 0.05, width: 320, height: 144
            });
        }
    }

    function addCombinedWidget() {
        if (!root.pluginService || !root.hasPermission) return;
        var exists = (SettingsData.desktopWidgetInstances || []).some(item => item.widgetType === "awccControls" && (item.config?.sensor ?? "cpu") === "both");
        if (exists) return;
        var instance = SettingsData.createDesktopWidgetInstance("awccControls", "CPU & GPU fans", {
            sensor: "both", syncPositionAcrossScreens: true, displayPreferences: ["all"]
        });
        SessionData.updateDesktopWidgetInstancePosition(instance.id, "_synced", {
            anchorX: "center", anchorY: "end", x: 0.5, y: 0.05, width: 540, height: 156
        });
    }

    Item {
        width: parent.width
        implicitHeight: view.implicitHeight
        height: implicitHeight
        // PluginSettings calls this on service/value refresh. It never writes defaults.
        function loadValue() { root.reloadSettings(); }
        DellUI.AwccSettingsView {
            id: view
            objectName: "settingsView"
            width: parent.width
            settings: root.viewSettings
            service: root.controller
            instanceId: root.instanceId
            editingEnabled: root.pluginService !== null && root.hasPermission
            onSettingEdited: (key,value) => root.saveValue(key,value)
            onAddFanPairRequested: root.addFanPair()
            onAddCombinedWidgetRequested: root.addCombinedWidget()
        }
    }
}
