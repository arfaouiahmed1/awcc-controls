import QtQuick
import Quickshell
import qs.Common
import qs.DCommon.Common as DC
import "./Dell" as Dell
import "./Dell/ui" as UI
import "./CpuFan" as CpuFan
import "./GpuFan" as GpuFan

// Native screenshots only. All readings below are explicitly fixture data.
ShellRoot {
    id: root
    property int scene: -1
    property bool fans: false
    property var cpuBar: null
    property var gpuBar: null
    property var modeBar: null
    readonly property var scenes: [
        {name:"controls-dark"}, {name:"controls-light",light:true},
        {name:"controls-narrow",width:340,scale:1},
        {name:"controls-large",scale:2},
        {name:"controls-classic",classic:true},
        {name:"controls-reduced",reduced:true},
        {name:"fans-dark",fans:true}, {name:"fans-light",fans:true,light:true},
        {name:"fans-large",fans:true,scale:2},
        {name:"gpu-asleep",gpu:true,asleep:true}, {name:"gpu-asleep-light",gpu:true,asleep:true,light:true},
        {name:"fans-asleep",fans:true,asleep:true},
        {name:"custom",mode:"Custom",reduced:true}, {name:"gmode",mode:"G-Mode",light:true},
        {name:"device-name",deviceName:"Study laptop",light:true}
    ]
    function check(ok,message){if(!ok)throw new Error(message);}
    function named(item,name){if(item?.objectName===name)return item;for(var child of item?.children??[]){var found=named(child,name);if(found)return found;}return null;}
    function advance(){
        scene++;
        if(scene>=scenes.length){console.info("DELL_SMOKE_PASS: "+scenes.length+" inert native screenshots captured");Qt.quit();return;}
        var next=scenes[scene];fans=!!next.fans;
        Theme.isLightMode=!!next.light;Theme.fontScale=next.scale??Number(Quickshell.env("DELL_VISUAL_FONT_SCALE")||1.23);
        SettingsData.interfaceStyle=next.classic?"classic":"expressive";SettingsData.reduceMotion=!!next.reduced;
        panel.width=next.width??728;
        named(panel,"panelViewport").contentY=0;
        SettingsData.setPluginSetting("awccControls","deviceName",next.deviceName??"");
        var deck=named(panel,"thermalDeck");if(deck)deck.selectedSensor=next.gpu?"gpu":"cpu";
        // A few minutes of readings, so the panel's graph has a line to draw.
        if(deck)deck.histories={cpu:[52,53,55,58,57,60,62,61,63,64,62,63,64],gpu:[47,48,48,50,51,50,52,53,52,51,52,52,52]};
        canvas.width=fans?(next.scale===2?940:728):panel.width+32;
        canvas.height=fans?(next.scale===2?340:220):panel.height+32;
        refreshSample(next);
        capture.start();
    }
    function refreshSample(next){
        var stamp=Date.now(),opt=next??{},asleep=!!opt.asleep,mode=opt.mode??"Balanced";
        var limits={power_min_w:15,power_max_w:50,target_min_c:65,target_max_c:90};
        var fanCurve={cpu:[[55,0],[70,20],[82,50],[92,100]],gpu:[[50,0],[65,20],[77,50],[87,100]],modes:{cpu:"curve",gpu:"auto"},offsets:{cpu:0,gpu:0}};
        Dell.AwccService.snapshot={mode:mode,turbo_mode:mode==="G-Mode"?"full":"efficient",sampled_at_ms:stamp,mode_sampled_at_ms:stamp,
            tuning:{enabled:true},tcc_target_c:mode==="Custom"?80:85,power_limit_w:mode==="Custom"?35:45,cpu_power_w:12.4,device_model:"Dell G15 5520",
            custom_policy:{available:true,managed:mode==="Custom",limits:limits,saved:{power_w:35,target_c:80},active:mode==="Custom"?{power_w:35,target_c:80}:null,
                fan_curve:{curve:fanCurve,defaults:fanCurve,running:mode==="Custom",temps:{cpu:64,gpu:52},boost:{cpu:5,gpu:0}}},
            gpu_suspended:asleep,gpu_power_w:asleep?null:18,gpu_vram_used_mb:asleep?null:512,gpu_utilization_pct:asleep?null:37,
            gpu_vram_total_mb:4096,gpu_clock_mhz:asleep?null:1530,dgpu_present:true,cpu_utilization_pct:18,cpu_avg_mhz:2100,ram_used_gb:9.4,ram_total_gb:16,
            igpu_present:true,igpu_load_pct:asleep?14:6,igpu_clock_mhz:asleep?450:300,igpu_power_w:asleep?1.2:0.6,
            sensors:{sampled_at_ms:stamp,valid:{cpu_temp:true,gpu_temp:true,cpu_rpm:true,gpu_rpm:true,cpu_max_rpm:true,gpu_max_rpm:true,cpu_vr_temp:true,gpu_vr_temp:true,ambient_temp:true,vram_temp:true,battery_temp:true},
                cpu_temp:64,gpu_temp:asleep?41:52,cpu_rpm:1800,gpu_rpm:asleep?0:2400,cpu_max_rpm:4000,gpu_max_rpm:4300,cpu_vr_temp:55,gpu_vr_temp:asleep?40:49,ambient_temp:42,vram_temp:asleep?39:47,battery_temp:29}};
        Dell.AwccService.now=stamp;Dell.AwccService.healthy=true;
    }
    // Declared before its first use: a PluginComponent completes while a later
    // stub is still under construction, so getPluginVariants is missing then.
    QtObject {
        id:stub
        property var pluginDaemonInstances:({awccControls:Dell.AwccService})
        property var availablePlugins:({awccControls:{permissions:["settings_read","settings_write"],componentPaths:{widget:"./AwccControls.qml",daemon:"./runtime/AwccRuntime.qml"}}})
        signal pluginDataChanged(string pluginId)
        function getPluginVariants(id){return [];}
        function loadPluginData(id,key,fallback){return SettingsData.getPluginSetting(id,key,fallback);}
        function savePluginData(id,key,value){SettingsData.setPluginSetting(id,key,value);pluginDataChanged(id);return true;}
    }
    FloatingWindow {
        id:window
        visible:true;implicitWidth:980;implicitHeight:1100;color:Theme.surface
        Rectangle {
            id:canvas;color:Theme.surface;width:760;height:690
            UI.AwccPanel{id:panel;x:16;y:16;width:728;visible:!root.fans;service:Dell.AwccService;pluginService:stub;settings:SettingsData.pluginSettings.awccControls??{}}
            Item {
                id:fanScene;anchors.fill:parent;visible:root.fans
                Item{id:barRow;x:16;y:16}
                Dell.DesktopFan{id:cpuFan;x:16;y:76;width:(canvas.width-48)/2;height:canvas.height-92;controller:fanReadings;instanceId:"preview-cpu";instanceData:({config:{sensor:"cpu"}})}
                Dell.DesktopFan{id:gpuFan;x:cpuFan.x+cpuFan.width+16;y:76;width:cpuFan.width;height:cpuFan.height;controller:fanReadings;instanceId:"preview-gpu";instanceData:({config:{sensor:"gpu"}})}
            }
        }
    }
    Dell.AwccControls{id:mode;pluginId:"awccControls";pluginService:stub;visible:false}
    CpuFan.DellCpuFan{id:cpu;controller:fanReadings;visible:false}
    GpuFan.DellGpuFan{id:gpu;controller:fanReadings;visible:false}
    QtObject {
        id:fanReadings
        // Visual fixture adapter: retain real Model validation without acquiring a backend lease.
        property int telemetrySubscribers:0
        readonly property bool gpuAsleep: Dell.AwccService.gpuAsleep
        readonly property var snapshot:Dell.AwccService.snapshot
        function sensorNumber(key){return Dell.AwccService.sensorNumber(key);}
        function metricNumber(key){return Dell.AwccService.metricNumber(key);}
    }
    Component.onCompleted:{
        DC.Style.theme=Theme;DC.Style.settings=SettingsData;
        Dell.AwccService.executable=Quickshell.env("DELL_TEST_BACKEND");Dell.AwccService.active=false;
        SettingsData.setPluginSetting("awccControls","panelWidth",740);SettingsData.setPluginSetting("awccControls","densityMode","compact");
        cpuBar=cpu.horizontalBarPill.createObject(barRow);
        modeBar=mode.horizontalBarPill.createObject(barRow,{x:300});
        gpuBar=gpu.horizontalBarPill.createObject(barRow,{x:450});
        Qt.callLater(advance);
    }
    Timer {
        id:capture;interval:700;repeat:true
        onTriggered:{try{
            if(!window.visible)return;
            stop();
            if(!root.fans)canvas.height=panel.height+32;
            if(!root.fans){
                // 1080p minus the bar and margins, as AwccPanel caps itself: every scene must fit without scrolling.
                var content=panel.children.filter(function(c){return c.contentHeight!==undefined;})[0].contentHeight;
                var room=1080-Theme.barHeight-Theme.spacingXL*2-PopoutMetrics.contentPadding*2;
                console.info("DELL_PANEL_CONTENT: "+scenes[scene].name+" "+Math.round(content)+" of "+Math.round(room));
                check(content<=room,scenes[scene].name+" fits a 1080p screen without scrolling ("+Math.round(content)+" > "+Math.round(room)+")");
            }
            check(canvas.grabToImage(result=>{
                try {
                    check(result.saveToFile(Quickshell.env("DELL_SHOT_DIR")+"/"+scenes[scene].name+".png"),"native screenshot saved");
                    console.info("DELL_NATIVE_CAPTURE: "+scenes[scene].name);advance();
                } catch(error) { console.error("DELL_SMOKE_FAIL: "+error.message);Qt.quit(); }
            }),"native capture request");
        }catch(error){console.error("DELL_SMOKE_FAIL: "+error.message);Qt.quit();}}
    }
    Timer{interval:20000;running:true;onTriggered:{console.error("DELL_SMOKE_FAIL: native gallery timeout");Qt.quit();}}
}
