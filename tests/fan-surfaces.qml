import QtQuick
import Quickshell
import qs.Common
import qs.DCommon.Common as DC
import "./Dell/runtime" as Runtime
import "./CpuFan" as CpuFan
import "./GpuFan" as GpuFan

ShellRoot {
    id: root
    property var runtime: null
    property var cpu: null
    property var gpu: null
    property var cpuPill: null
    property var gpuPill: null
    property var desktopCpu: null
    property var desktopGpu: null
    property var desktopCombined: null
    property int step: 0
    property real beforePhase: 0
    readonly property bool visual: Quickshell.env("DELL_TEST_VISUAL") === "1"
    property bool captured: false
    property int openRequests: 0
    property real desktopNumberWidth: 0
    property real barNumberWidth: 0
    property var barLayout: ({})
    function check(ok, message) { if (!ok) throw new Error(message); }
    function named(item, name) {
        if (item?.objectName === name) return item;
        for (var child of item?.children ?? []) {
            var found = named(child,name);
            if (found) return found;
        }
        return null;
    }
    function x(item, name) { return named(item,name).mapToItem(item,0,0).x; }
    function centerX(item,name){var target=named(item,name);return target.mapToItem(item,target.width/2,target.height/2).x;}
    function contrast(a,b) {
        function lum(c){function lin(v){return v<=0.04045?v/12.92:Math.pow((v+0.055)/1.055,2.4);}return 0.2126*lin(c.r)+0.7152*lin(c.g)+0.0722*lin(c.b);}
        var x=lum(a),y=lum(b);return (Math.max(x,y)+0.05)/(Math.min(x,y)+0.05);
    }
    function settle(item) {
        for (var child of item?.children ?? []) settle(child);
        if (typeof item?.forceLayout === "function") item.forceLayout();
    }
    function fresh(rpm, temp, stamp) {
        stamp = stamp ?? Date.now();
        return {sampled_at_ms:stamp,mode_sampled_at_ms:stamp,mode:"Quiet",turbo_mode:"off",
            sensors:{sampled_at_ms:stamp,valid:{cpu_rpm:true,gpu_rpm:true,cpu_temp:true,gpu_temp:true},cpu_rpm:0,gpu_rpm:rpm,cpu_temp:60,gpu_temp:temp}};
    }
    FloatingWindow {
        visible: root.visual; implicitWidth: 680; implicitHeight: 240
        color: Theme.surface
        Item { id: content; anchors.fill: parent }
    }
    Component { id: runtimeComponent; Runtime.AwccRuntime {} }
    Component { id: cpuComponent; CpuFan.DellCpuFan {} }
    Component { id: gpuComponent; GpuFan.DellGpuFan {} }
    QtObject { id: popup; property bool shouldBeVisible: false }
    QtObject {
        id: actionStub
        function ensureWidget(id) { return id === "awccControls"; }
        function getWidgetOnFocusedScreen(id) { return {popoutTarget:popup}; }
        function triggerWidgetPopout(id) { root.openRequests++;popup.shouldBeVisible=true;return true; }
    }
    Component.onCompleted: {
        DC.Style.theme = Theme; DC.Style.settings = SettingsData;
        runtime = runtimeComponent.createObject(root, {executable:Quickshell.env("DELL_TEST_BACKEND")});
        cpu = cpuComponent.createObject(content, {pluginId:"awccControls",controller:runtime,opacity:0});
        gpu = gpuComponent.createObject(content, {pluginId:"awccControls",controller:runtime,opacity:0});
        cpuPill = cpu.horizontalBarPill.createObject(content,{x:20,y:20});
        gpuPill = gpu.horizontalBarPill.createObject(content,{x:360,y:20});
        var component = Qt.createComponent("./Dell/DesktopFan.qml");
        if (component.status !== Component.Ready) {
            console.error("DELL_SMOKE_FAIL: desktop component unavailable: " + component.errorString());
            Qt.quit(); return;
        }
        desktopCpu = component.createObject(content, {controller:runtime,x:20,y:80,width:300,height:140,instanceId:"cpu",instanceData:{config:{sensor:"cpu"}}});
        desktopGpu = component.createObject(content, {controller:runtime,x:360,y:80,width:300,height:140,instanceId:"gpu",instanceData:{config:{sensor:"gpu"}}});
    }
    Timer {
        id: watcher
        interval: 150; repeat: true; running: true
        onTriggered: {
            try {
                if (step === 0) {
                    if (!runtime?.healthy || runtime.busy) return;
                    root.check(cpu.hasPopout && gpu.hasPopout && cpu.pillClickAction===null, "each fan opens its own panel popout under itself");
                    cpu.pillRightClickAction();
                    for (var item of [cpuPill,gpuPill,desktopCpu,desktopGpu]) settle(item);
                    root.check(runtime.telemetrySubscribers === 4, "four visible surfaces share one telemetry lease count");
                    root.check(cpu.fan.rpm === 0 && gpu.fan.rpm === 1200, "bar renders real zero separately from active RPM");
                    root.check(named(desktopCpu,"instrumentValue")!==null,"desktop uses the shared expressive instrument");
                    root.check(named(desktopCpu,"instrumentValue").text === "0" && named(desktopGpu,"instrumentValue").text === "1200", "desktop sensors are independent");
                    root.check(named(desktopCpu,"instrumentDial").showArc && named(desktopCpu,"instrumentDial").progress === 0 && named(desktopGpu,"instrumentDial").progress > 0.15, "desktop tachometer arc follows real RPM");
                    root.check(named(desktopCpu,"instrumentHeading").font.weight>named(desktopCpu,"instrumentValue").font.weight,"desktop heading and number retain expressive contrast");
                    desktopNumberWidth=named(desktopGpu,"instrumentValue").width;
                    barLayout={width:gpuPill.implicitWidth,rpmX:x(gpuPill,"rpmValue"),label:x(gpuPill,"chipLabel"),rotor:centerX(gpuPill,"rotorGlyph")};
                    root.check(x(cpuPill,"rotorGlyph") < x(cpuPill,"chipLabel") && x(cpuPill,"chipLabel") < x(cpuPill,"rpmValue") && x(cpuPill,"rpmValue") < x(cpuPill,"rpmUnit") && x(cpuPill,"rpmUnit") < x(cpuPill,"tempValue"), "CPU complete token order");
                    root.check(x(gpuPill,"rotorGlyph") > x(gpuPill,"chipLabel") && x(gpuPill,"chipLabel") > x(gpuPill,"rpmUnit") && x(gpuPill,"rpmUnit") > x(gpuPill,"rpmValue") && x(gpuPill,"rpmValue") > x(gpuPill,"tempValue"), "GPU mirrors the groups while 1200 RPM still reads number then unit");
                    root.check(x(desktopCpu,"instrumentDial") < x(desktopCpu,"instrumentValue") && x(desktopGpu,"instrumentDial") > x(desktopGpu,"instrumentValue"), "desktop pair mirrors composition without reversing text");
                    root.check(named(gpuPill,"rpmValue").text === "1200" && named(gpuPill,"chipLabel").text === "GPU", "GPU text is readable, not reversed");
                    if (root.visual && !root.captured) {
                        watcher.stop();
                        root.check(content.grabToImage(result=>{
                            root.check(result.saveToFile(Quickshell.env("DELL_SHOT_DIR")+"/dell-fans-dark.png"),"dark fan screenshot");
                            Theme.isLightMode=true;lightCapture.start();
                        }),"fan screenshot request");
                        return;
                    }
                    cpu.visible=false;gpu.visible=false;desktopCpu.visible=false;desktopGpu.visible=false;
                } else if (step === 1) {
                    root.check(runtime.telemetrySubscribers === 0, "hidden surfaces release every telemetry lease");
                    root.check(!runtime.active, "no invisible standalone polling workload");
                    cpu.visible=true;gpu.visible=true;desktopCpu.visible=true;desktopGpu.visible=true;
                } else if (step === 2) {
                    if (runtime.busy) return;
                    root.check(runtime.telemetrySubscribers === 4, "showing reacquires leases");
                    runtime.active=false;
                    runtime.snapshot=fresh(null,"50");runtime.now=Date.now();runtime.healthy=true;
                } else if (step === 3) {
                    root.check(gpu.fan.rpm === -1 && gpu.fan.temperature === -1, "null and string telemetry must not coerce to numbers");
                    root.check(named(desktopGpu,"instrumentValue").text === "–", "desktop unknown is not fake zero");
                    root.check(named(desktopGpu,"instrumentValue").width===desktopNumberWidth,"unavailable readings keep desktop reserved width");
                    settle(gpuPill);
                    root.check(gpuPill.implicitWidth===barLayout.width&&x(gpuPill,"rpmValue")===barLayout.rpmX&&x(gpuPill,"chipLabel")===barLayout.label&&Math.abs(centerX(gpuPill,"rotorGlyph")-barLayout.rotor)<0.01,"whole fan pill and mirrored RPM edge stay anchored when unavailable");
                    runtime.snapshot=fresh(1200,50,Date.now()-10000);runtime.now=Date.now();
                } else if (step === 4) {
                    root.check(gpu.fan.rpm === -1 && named(desktopGpu,"instrumentValue").text === "–", "stale fan values expire on every surface");
                    runtime.snapshot=fresh(1200,50,Date.now()+10000);runtime.now=Date.now();
                } else if (step === 5) {
                    root.check(gpu.fan.rpm === -1, "future samples are invalid");
                    runtime.snapshot=fresh(1200,50);runtime.now=Date.now();runtime.healthy=false;
                } else if (step === 6) {
                    root.check(gpu.fan.rpm === -1, "failed read hides retained telemetry, not confirmed mode");
                    runtime.healthy=true;
                    desktopGpu.instanceData={config:{sensor:"gpu",desktopShowTemperature:false,desktopFanAccent:"tertiary",desktopBackgroundOpacity:40}};
                } else if (step === 7) {
                    root.check(!named(desktopGpu,"instrumentSecondary").visible, "desktop temperature toggle");
                    desktopGpu.instanceData={config:{sensor:"gpu",desktopMainReading:"temperature",desktopShowTemperature:false,desktopFanAccent:"tertiary",desktopBackgroundOpacity:40}};
                    root.check(!named(desktopGpu,"instrumentSecondary").visible, "desktop secondary toggle also hides RPM in temperature-first mode");
                    desktopGpu.instanceData={config:{sensor:"gpu",desktopShowTemperature:false,desktopFanAccent:"tertiary",desktopBackgroundOpacity:40}};
                    root.check(named(desktopGpu,"desktopInstrument").containerColor===Theme.tertiaryContainer && named(desktopGpu,"instrumentBackground").opacity === 0.4, "desktop accent and opacity options");
                    beforePhase=named(desktopGpu,"instrumentDial").phase;
                    desktopCpu.width=180;desktopCpu.height=100;
                } else if (step === 8) {
                    settle(desktopCpu);
                    // In a screenshot run this fixture's own window covers the desktop, which pauses the fans by design.
                    root.check(named(desktopGpu,"instrumentDial").motionEnabled === !desktopGpu.desktopOccluded, "desktop fans spin while the Spinning fans setting is on and nothing covers them");
                    var value=named(desktopCpu,"instrumentValue");var bounds=value.mapToItem(desktopCpu,0,0,value.width,value.height);
                    root.check(bounds.x>=0 && bounds.x+bounds.width<=desktopCpu.width, "minimum desktop size keeps readings inside bounds");
                    // Older motion keys mean nothing now; only Spinning fans decides.
                    desktopGpu.instanceData={config:{sensor:"gpu",motionMode:"reduced",desktopMotionMode:"reduced",desktopAmbient:"both",desktopThermalTint:true}};
                    SettingsData.setPluginSetting("awccControls","fanAnimation",false);
                } else if (step === 9) {
                    root.check(!named(desktopGpu,"instrumentDial").motionEnabled && !named(desktopGpu,"instrumentDial").animating,"turning Spinning fans off pauses the desktop fans");
                    SettingsData.setPluginSetting("awccControls","fanAnimation",true);
                    runtime.snapshot=fresh(9999,50);runtime.now=Date.now();
                } else if (step === 10) {
                    root.check(named(desktopGpu,"instrumentDial").motionEnabled === !desktopGpu.desktopOccluded,"turning it back on lets them spin again");
                    root.check(named(desktopGpu,"instrumentValue").width===desktopNumberWidth,"fan updates keep desktop number width");
                    for(var light of [false,true]) {Theme.isLightMode=light;for(var opacity of [0,40,80,100]){
                        desktopGpu.instanceData={config:{sensor:"gpu",desktopBackgroundOpacity:opacity}};
                        var instrument=named(desktopGpu,"desktopInstrument"),backing=named(desktopGpu,"instrumentLabelBacking");
                        root.check(contrast(instrument.contentColor,instrument.containerColor)>=4.5,"paired desktop text contrast at "+opacity+"% opacity");
                        var bg=instrument.backgroundOpacity;root.check(bg>=0.9?!backing.visible:backing.visible&&1-(1-bg)*(1-backing.opacity)>=0.9-1e-6,"labels always sit on about 90% cover, with no hard box when the card is nearly opaque: "+bg+" -> "+backing.opacity);
                    }}
                    SettingsData.reduceMotion=true;
                } else if (step === 11) {
                    root.check(!named(desktopGpu,"instrumentDial").animating,"desktop dial stays still with system reduced motion");
                    SettingsData.reduceMotion=false;desktopGpu.lockScreen=true;
                    runtime.snapshot=fresh(0,0);runtime.now=Date.now();
                } else if (step === 12) {
                    root.check(runtime.telemetrySubscribers===3&&!named(desktopGpu,"instrumentDial").animating,"locked desktop releases its lease and stops motion");
                    runtime.snapshot=fresh(0,30);runtime.now=Date.now();settle(gpuPill);var unit=named(gpuPill,"rpmUnit");root.check(gpuPill.implicitWidth<barLayout.width&&x(gpuPill,"chipLabel")-(x(gpuPill,"rpmUnit")+unit.width)<=Theme.spacingL,"a stopped fan drops the four-digit reserve, so no gap opens next to the name");
                    SettingsData.setPluginSetting("awccControls","fanPillMirrorCpu",true);SettingsData.setPluginSetting("awccControls","fanPillMirrorGpu",false);
                    root.check(x(desktopCpu,"instrumentDial") > x(desktopCpu,"instrumentValue") && x(desktopGpu,"instrumentDial") < x(desktopGpu,"instrumentValue"), "desktop widgets follow Mirror CPU/GPU settings");
                    SettingsData.setPluginSetting("awccControls","fanPillMirrorCpu",false);SettingsData.setPluginSetting("awccControls","fanPillMirrorGpu",true);
                    desktopCpu.destroy();desktopGpu.destroy();cpu.destroy();gpu.destroy();
                    var dualComp = Qt.createComponent("./Dell/DesktopFan.qml");
                    desktopCombined = dualComp.createObject(content, {controller:runtime,x:20,y:80,width:540,height:156,instanceId:"both",instanceData:{config:{sensor:"both"}}});
                } else if (step === 13) {
                    if (runtime.busy) return;
                    runtime.snapshot=fresh(2400,68);runtime.now=Date.now();
                    root.check(runtime.telemetrySubscribers === 1, "combined CPU+GPU desktop card acquires exactly one telemetry lease");
                    root.check(named(desktopCombined,"combinedDesktopCard").visible, "combined card renders in dual layout");
                    root.check(named(named(desktopCombined,"cpuDesktopInstrument"),"instrumentValue").text === "0"
                        && named(named(desktopCombined,"gpuDesktopInstrument"),"instrumentValue").text === "2400", "combined card shows independent CPU and GPU readings");
                    desktopCombined.lockScreen = true;
                } else if (step === 14) {
                    root.check(runtime.telemetrySubscribers === 0, "locked combined card releases its telemetry lease");
                    desktopCombined.destroy();
                } else {
                    root.check(runtime.telemetrySubscribers === 0, "destruction releases leases");
                    console.info("DELL_SMOKE_PASS: shared fan telemetry, mirrors, freshness, settings and lifecycle");
                    watcher.stop();Qt.quit();
                }
                step++;
            } catch(error) {
                console.error("DELL_SMOKE_FAIL: " + error.message);
                watcher.stop();Qt.quit();
            }
        }
    }
    Timer {
        id: lightCapture
        interval: 400
        onTriggered: content.grabToImage(result=>{
            root.check(result.saveToFile(Quickshell.env("DELL_SHOT_DIR")+"/dell-fans-light.png"),"light fan screenshot");
            Theme.isLightMode=false;root.captured=true;watcher.start();
        })
    }
    Timer { interval:18000;running:true;onTriggered:{console.error("DELL_SMOKE_FAIL: fan surface timeout");Qt.quit();} }
}
