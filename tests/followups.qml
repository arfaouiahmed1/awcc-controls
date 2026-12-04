import QtQuick
import Quickshell
import qs.Common
import qs.DCommon.Common as DC
import "./Dell" as Dell
import "./Dell/Presentation.js" as Presentation

ShellRoot {
    id: root
    property var widget: null
    property var page: null
    property var host: null
    property var pill: null
    property int step: 0
    property real reducedPhase: 0
    function check(ok, message) { if (!ok) throw new Error(message); }
    function named(item, name) {
        if (item?.objectName === name) return item;
        for (var child of item?.children ?? []) {
            var found = named(child, name);
            if (found) return found;
        }
        return null;
    }
    function setting(item, key) {
        if (item?.settingKey === key) return item;
        for (var child of item?.children ?? []) {
            var found = setting(child,key);
            if (found) return found;
        }
        return null;
    }
    function toggle(item) {
        if (typeof item?.handleClick === "function" && item.focusTarget) return item.focusTarget;
        for (var child of item?.children ?? []) {
            var found = toggle(child);
            if (found) return found;
        }
        return null;
    }
    FloatingWindow {
        visible: false
        implicitWidth: 960
        implicitHeight: 740
        Item { id: content; anchors.fill: parent }
    }
    QtObject {
        id: stub
        property var pluginDaemonInstances: ({awccControls:Dell.AwccService})
        property var availablePlugins: ({awccControls: {permissions:["settings_read","settings_write"], componentPaths:{daemon:"./runtime/AwccRuntime.qml"}}})
        signal pluginDataChanged(string pluginId)
        function getPluginVariants(id) { return []; }
        function loadPluginData(id, key, fallback) { return SettingsData.getPluginSetting(id, key, fallback); }
        function savePluginData(id, key, value) {
            SettingsData.setPluginSetting(id, key, value);
            pluginDataChanged(id);
            return true;
        }
    }
    Component { id: widgetComponent; Dell.AwccControls {} }
    Component { id: settingsComponent; Dell.AwccSettings {} }
    Component.onCompleted: {
        DC.Style.theme = Theme;
        Dell.AwccService.executable = Quickshell.env("DELL_TEST_BACKEND");
        var stamp = Date.now();
        Dell.AwccService.snapshot = {mode:"Balanced",turbo_mode:"efficient",mode_sampled_at_ms:stamp,sampled_at_ms:stamp,
            tcc_target_c:85,gpu_utilization_pct:37,cpu_power_w:8,gpu_power_w:10,gpu_vram_used_mb:512,
            sensors:{sampled_at_ms:stamp,valid:{cpu_temp:true,gpu_temp:true,cpu_rpm:true,gpu_rpm:true},cpu_temp:60,gpu_temp:50,cpu_rpm:0,gpu_rpm:1200}};
        Dell.AwccService.healthy = true;
        Dell.AwccService.now = stamp;
        widget = widgetComponent.createObject(content, {pluginId:"awccControls",pluginService:stub});
        pill = widget.horizontalBarPill.createObject(content);
        page = settingsComponent.createObject(content, {pluginService:stub,width:720,visible:false});
        host = widget.popoutContent.createObject(content, {width:880,height:640});
    }
    Timer {
        interval: 120; repeat: true; running: true
        onTriggered: {
            try {
                if (step === 0) {
                    root.check(root.page && root.host, "settings and panel load");
                    root.check(root.named(root.host,"usageValue").text.indexOf("37%") >= 0, "GPU utilization line uses telemetry");
                    for (var key of ["showTurboChip","showTccChip","showPowerLine","showGpuUtilization","showEyebrow"]) {
                        var field=root.setting(root.page,key);
                        var control=root.toggle(field);
                        root.check(control.Accessible.name === field.label, "toggle must announce its visible label: " + key);
                        control.click();
                    }
                    root.page.saveValue("fanAnimation",false);
                    root.page.saveValue("accentRole","secondary");
                    root.page.saveValue("densityMode","compact");
                    root.page.saveValue("panelWidth",780);
                    root.page.saveValue("barDisplay","icon_only");
                    root.page.saveValue("barPillTextSize",125);
                } else if (step === 1) {
                    root.check(root.widget.popoutWidth === 780, "panel width applies immediately");
                    root.check(!root.named(root.host,"powerValue").visible, "power setting reaches an already-open card");
                    root.check(!root.named(root.host,"usageValue").visible, "utilization toggle reaches the already-open deck");
                    root.check(!root.named(root.host,"turboChip").visible && !root.named(root.host,"tccChip").visible, "hero chips hide immediately");
                    root.check(!root.named(root.host,"modelEyebrow").visible, "eyebrow hides immediately");
                    root.check(!root.named(root.host,"thermalInstrument").motionEnabled, "turning the fan animation off stops rotor updates");
                    root.reducedPhase = root.named(root.host,"thermalInstrument").phase;
                    root.check(root.named(root.host,"thermalInstrument").containerColor === Theme.secondaryContainer && root.named(root.pill,"modeIcon").color === Presentation.modeTone(root.named(root.pill,"modeIcon").mode, Theme), "instrument follows the accent setting; the bar icon keeps its mode colour");
                    root.check(!root.named(root.pill,"modeLabel").visible, "icon-only bar hides mode label");
                    root.check(root.named(root.pill,"modeLabel").font.pixelSize === Math.round(root.widget.textSize*1.25), "bar text scale applies");
                    root.check(root.named(root.host,"thermalHeading").visible, "compact density preserves control labels");
                    root.page.saveValue("barDisplay","text_only");
                    root.page.saveValue("panelWidth",99999);
                    SessionData.wallpaperPath = Quickshell.env("DELL_TEST_WALLPAPER");
                } else if (step === 2) {
                    root.check(root.named(root.host,"thermalInstrument").phase === root.reducedPhase, "a still rotor holds its pose");
                    root.check(root.widget.popoutWidth <= 960, "invalid persisted panel width is bounded");
                    root.check(!root.named(root.pill,"modeIcon").visible && root.named(root.pill,"modeLabel").visible, "text-only bar preserves readable text");
                    var instrument=root.named(root.host,"thermalInstrument"),deck=root.named(root.host,"thermalDeck");
                    var bounds=instrument.mapToItem(deck,0,0,instrument.width,instrument.height);
                    root.check(bounds.x>=0&&bounds.y>=0&&bounds.x+bounds.width<=deck.width,"connected instrument stays within its tonal surface");
                    root.page.saveValue("showPowerLine",true);
                    root.page.saveValue("showGpuUtilization",true);
                    root.page.saveValue("showTurboChip",true);
                    root.page.saveValue("showTccChip",true);
                } else if (step === 3) {
                    root.check(root.named(root.host,"powerValue").visible && root.named(root.host,"usageValue").visible, "settings restore content without reopening");
                    root.named(root.page,"settingsView").category="desktop";
                    var addPair=root.named(root.page,"addFanPair");
                    root.check(addPair !== null, "desktop pair has an actionable add button");
                    addPair.click();addPair.click();
                } else {
                    var fans=SettingsData.desktopWidgetInstances.filter(item=>item.widgetType==="awccControls");
                    root.check(fans.length===2 && fans.some(item=>item.config.sensor==="cpu") && fans.some(item=>item.config.sensor==="gpu"), "add pair is idempotent and creates independent sensors");
                    console.info("DELL_SMOKE_PASS: live settings, bounded geometry, wallpaper and motion");
                    stop(); Qt.quit();
                }
                root.step++;
            } catch(error) {
                console.error("DELL_SMOKE_FAIL: " + error.message);
                stop(); Qt.quit();
            }
        }
    }
}
