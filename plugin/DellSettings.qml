import QtQuick
import qs.Common
import qs.DCommon.Widgets
import qs.Modules.Plugins
import qs.Services
import "ui" as DellUI
import "." as Local

PluginSettings {
    id: root
    pluginId: "dellG15"
    property string instanceId: ""
    property var instanceData: null
    property var controller: pluginService?.pluginDaemonInstances?.dellG15 ?? PluginService.pluginDaemonInstances.dellG15 ?? null
    property var viewSettings: ({})

    function reloadSettings() {
        var data = root.instanceId ? Object.assign({}, SettingsData.pluginSettings.dellG15 ?? {}) : {};
        for (var key of ["panelWidth","compactDensity","densityMode","mainReading","typeEmphasis","motionMode","desktopMotionMode",
            "showTurboChip","showTurboControls","showTccChip","showGpuUtilization","showPowerLine","showEyebrow","panelAmbient",
            "barDisplay","showStatusBadge","barPillTextSize","accentRole","desktopShowTemperature","desktopFanAccent",
            "desktopMainReading","desktopAmbient","desktopShowTrend","desktopShowChip","desktopThermalTint","desktopClickAction",
            "fanPillAccent","fanPillTemperature","fanPillMirrorCpu","fanPillMirrorGpu","fanPillMirrorStyle","fanPillShowIcon","fanPillShowLabel","fanPillShowRpm","fanPillShowUnit","fanPillShowSeparator","fanPillSeparator","fanPillIcons","temperatureUnit","fanPillHeat","fanPillSpeedColor","fanPillHeatTarget","fanPillAutoHide","fanPillHideBelow","fanPillTrend","fanPillTrendMetric","fanPillShowUsage","fanPillEffect","ambientMode","barModeExtra","fanPillSpin","fanPillSpinDirection","osdEnabled","desktopBackgroundOpacity","sensor"]) {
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
            var exists = (SettingsData.desktopWidgetInstances || []).some(item => item.widgetType === "dellG15" && (item.config?.sensor ?? "cpu") === sensor);
            if (exists) continue;
            var instance = SettingsData.createDesktopWidgetInstance("dellG15", sensor === "cpu" ? "CPU fan" : "GPU fan", {
                sensor: sensor, syncPositionAcrossScreens: true, displayPreferences: ["all"]
            });
            SessionData.updateDesktopWidgetInstancePosition(instance.id, "_synced", {
                anchorX: sensor === "cpu" ? "start" : "end", anchorY: "end", x: 0.03, y: 0.05, width: 320, height: 144
            });
        }
    }

    function addCombinedWidget() {
        if (!root.pluginService || !root.hasPermission) return;
        var exists = (SettingsData.desktopWidgetInstances || []).some(item => item.widgetType === "dellG15" && (item.config?.sensor ?? "cpu") === "both");
        if (exists) return;
        var instance = SettingsData.createDesktopWidgetInstance("dellG15", "CPU & GPU fans", {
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
        DellUI.DellSettingsView {
            id: view
            objectName: "settingsView"
            width: parent.width
            settings: root.viewSettings
            service: root.controller
            instanceId: root.instanceId
            instanceMotionMode: root.instanceData?.config?.motionMode ?? null
            editingEnabled: root.pluginService !== null && root.hasPermission
            onSettingEdited: (key,value) => root.saveValue(key,value)
            onAddFanPairRequested: root.addFanPair()
            onAddCombinedWidgetRequested: root.addCombinedWidget()
        }
    }
}
