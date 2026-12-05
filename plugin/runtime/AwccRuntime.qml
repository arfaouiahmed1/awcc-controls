import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import qs.Common
import "State.js" as State
import "PowerSync.js" as PowerSync
import "../ui" as DellUI
import "../Model.js" as Model
import "../CustomPolicy.js" as CustomPolicy

Item {
    id: root
    property string pluginId: "awccControls"
    property var pluginService: null
    // The bar widget variants this plugin offers. Missing ones are added; existing ones (and renames) are kept.
    readonly property var barVariants: [
        {id: "mode", name: "Thermal mode", icon: "mode_fan", description: "Confirmed thermal mode; click for the panel."},
        {id: "cpu", name: "CPU fan", icon: "mode_fan", description: "CPU fan speed and temperature."},
        {id: "gpu", name: "GPU fan", icon: "mode_fan", description: "GPU fan speed and temperature, or Asleep."}
    ]
    function seedVariants() {
        if (!pluginService || typeof SettingsData.getPluginSetting !== "function") return;
        var current = SettingsData.getPluginSetting(pluginId, "variants", []) || [];
        var missing = barVariants.filter(want => !current.some(have => have?.id === want.id));
        if (missing.length === 0) return;
        SettingsData.setPluginSetting(pluginId, "variants", current.concat(missing));
        if (typeof pluginService.pluginDataChanged === "function") pluginService.pluginDataChanged(pluginId);
    }
    onPluginServiceChanged: seedVariants()
    Component.onCompleted: seedVariants()

    property string executable: Quickshell.env("HOME") + "/.local/bin/awcc-controls"
    property int subscribers: 0
    property int expandedPanels: 0
    property int telemetrySubscribers: 0
    property double now: Date.now()
    property var state: State.create()
    readonly property var customPolicy: CustomPolicy.presentation(snapshot?.custom_policy, healthy && !stale)
    readonly property var startupPolicy: snapshot?.startup_policy ?? null
    property var snapshot: null
    property var confirmedIdentity: null
    property bool busy: false
    property bool pending: false
    // [applying, ...upcoming] preset names for the OSD; rejectedAt marks a press refused by a full queue.
    property var queueTargets: []
    property double rejectedAt: 0
    property bool healthy: false
    property string error: ""
    property bool active: pluginService !== null || subscribers > 0 || telemetrySubscribers > 0
    readonly property bool stale: !healthy || (state.lastRead > 0 && now-state.lastRead > 45000)
    readonly property bool telemetryStale: !healthy || !snapshot?.sampled_at_ms || now-snapshot.sampled_at_ms > 5000
    readonly property var identity: stale ? null : confirmedIdentity || Model.identity(snapshot, now)
    readonly property var displayIdentity: confirmedIdentity || identity
    // The NVIDIA dGPU is runtime-suspended (fresh sample only). Its fan/board readings still come from the EC.
    readonly property bool gpuAsleep: healthy && Model.gpuAsleep(snapshot, now)
    // CPU tuning state from the backend. Off (stock) unless the user turned it on.
    readonly property var tuning: snapshot?.tuning ?? null
    readonly property bool tuningOn: tuning?.enabled === true
    readonly property bool canAct: identity !== null && !pending
    property int requestId: 0
    property int completedId: 0
    property string output: ""
    property string errors: ""
    function publish() {
        snapshot = state.telemetry ? Object.assign({}, state.telemetry, state.snapshot) : state.snapshot;
        confirmedIdentity = state.display;
        busy=state.busy; pending=state.pending; queueTargets=State.project(state); healthy=state.healthy; error=state.error; now=Date.now();
    }
    // Every firmware mode write freezes the whole machine for 40-125 ms. When the mode pop-up shows, the write
    // waits until the pop-up reports its slide has finished (osdStill), so the freeze doesn't land mid-slide.
    // The cap covers a pop-up that never gets on screen.
    readonly property int osdHoldCapMs: 700
    property var heldArgs: null
    Timer {id:settle;interval:root.osdHoldCapMs;onTriggered:root.osdStill()}
    function osdStill() {if(!heldArgs)return;settle.stop();var args=heldArgs;heldArgs=null;start(args);}
    function launch(args) {
        if(!args)return;
        if(state.kind==="action" && ["set","toggle-g","custom"].indexOf(args[0])>=0
                && (SettingsData.pluginSettings.awccControls?.osdEnabled ?? true)) {
            heldArgs=args; settle.restart(); publish(); return;
        }
        start(args);
    }
    function start(args) {
        output=""; errors=""; requestId++;
        worker.command=["/usr/bin/timeout","--signal=TERM","--kill-after=2s",state.kind==="action"?"60s":"12s",executable].concat(args);
        worker.running=true; startupWatch.restart();publish();
    }
    function finish(id,code,text) {
        if(id!==requestId || completedId===id)return;
        completedId=id;startupWatch.stop();
        var next=State.finish(state,code,text,Date.now());publish();if(next)launch(next);
    }
    // Every poll reads the sensors (about 60 ms, and it never wakes an asleep dGPU), so history builds up in the background.
    function refresh() {launch(State.poll(state,true));}
    // The last 30 minutes of temperatures and fan speeds, one sample per 10 s or more.
    property var history: []
    onSnapshotChanged: history=Model.appendHistory(history,{cpu_temp:sensorNumber("cpu_temp"),gpu_temp:sensorNumber("gpu_temp"),
        cpu_rpm:sensorNumber("cpu_rpm"),gpu_rpm:sensorNumber("gpu_rpm")},Date.now())
    function act(kind,value) {var next=State.request(state,kind,value,Date.now());if(state.rejected)rejectedAt=Date.now();publish();launch(next);return !state.rejected;}
    function sensorNumber(key) {
        var data=snapshot?.sensors;
        return healthy && data ? Model.sensor(data,key,now) : null;
    }
    function metricNumber(key) {return healthy && snapshot ? Model.metric(snapshot,key,now) : null;}
    function sensorValue(key,unit) {var value=sensorNumber(key);return value===null?"Unavailable":String(value)+unit;}
    function metricValue(key,unit) {var value=metricNumber(key);return value===null?"Unavailable":String(value)+unit;}
    Timer {interval:(root.expandedPanels>0 || root.telemetrySubscribers>0 || root.pending)?1000:5000;repeat:true;running:root.active;onTriggered:root.now=Date.now()}
    Timer {id:startupWatch;interval:1000;onTriggered:{if(root.state.busy&&!worker.running)root.finish(root.requestId,127,"Command launcher failed to start");}}
    Timer {interval:root.telemetrySubscribers>0?2000:root.expandedPanels>0?3000:30000;repeat:true;running:root.active;triggeredOnStart:true;onTriggered:root.refresh()}
    onExpandedPanelsChanged: {if(expandedPanels>0)refresh();}
    onTelemetrySubscribersChanged: {if(telemetrySubscribers>0)refresh();}
    Process {
        id:worker
        stdout:StdioCollector {onStreamFinished:root.output=text}
        stderr:StdioCollector {onStreamFinished:root.errors=text}
        onExited:(code,status)=>{var id=root.requestId;Qt.callLater(function(){root.finish(id,code,root.state.kind==="read"&&code===0?root.output:root.errors+root.output);});}
    }
    // Optional sync with power-profiles-daemon, the DMS power-saver / balanced / performance buttons. Off by default.
    function syncSetting() {return PowerSync.setting(SettingsData.getPluginSetting(pluginId,"powerProfileSync","off"));}
    function profileSlug() {return PowerProfiles.profile===PowerProfile.PowerSaver?"power-saver":PowerProfiles.profile===PowerProfile.Balanced?"balanced":PowerProfiles.profile===PowerProfile.Performance?"performance":"";}
    property string syncedMode: ""
    property bool settingProfile: false
    onConfirmedIdentityChanged: {
        var mode=confirmedIdentity?.mode??"";
        if(!mode||mode===syncedMode)return;
        syncedMode=mode;
        var want=PowerSync.profileFor(syncSetting(),mode,profileSlug());
        var target=want==="power-saver"?PowerProfile.PowerSaver:want==="balanced"?PowerProfile.Balanced:want==="performance"&&PowerProfiles.hasPerformanceProfile?PowerProfile.Performance:-1;
        if(target<0)return;
        settingProfile=true;PowerProfiles.profile=target;settingProfile=false;
    }
    Connections {
        target: PowerProfiles
        function onProfileChanged() {
            if(root.settingProfile)return;  // our own write, following the mode
            // The confirmed mode, not displayIdentity: that binding can still hold the previous mode here.
            var key=PowerSync.modeFor(root.syncSetting(),root.confirmedIdentity?.mode??root.displayIdentity?.mode??null,root.profileSlug());
            if(key)root.act("mode",key);
        }
    }
    // Optional switch on plugging in or unplugging (Settings → Bar). Off by default; acts on the change only.
    Connections {
        target: UPower
        function onOnBatteryChanged() {
            var key=PowerSync.sourceMode(UPower.onBattery,SettingsData.getPluginSetting(root.pluginId,"onBatteryMode","off"),
                SettingsData.getPluginSetting(root.pluginId,"onAcMode","off"),root.confirmedIdentity?.mode??root.displayIdentity?.mode??null);
            if(key)root.act("mode",key);
        }
    }
    Variants {
        model: SettingsData.getFilteredScreens("osd")
        delegate: DellUI.AwccModeOSD { controller: root }
    }
    IpcHandler {
        target: "awcc-controls"
        function set(mode:string):string {
            if(["battery","quiet","balanced","performance"].indexOf(mode)<0)return "ERROR: invalid preset";
            return root.act("mode",mode)?"ACCEPTED: "+mode:"REJECTED: queue full";
        }
        function custom(powerW:int,targetC:int):string {
            var value={power_w:powerW,target_c:targetC};
            if (!State.args("custom",value)) return "ERROR: invalid Custom limits";
            return root.act("custom",value)?"ACCEPTED: custom":"REJECTED: queue full";
        }
        function cycle(direction:string):string {
            if(direction!=="next"&&direction!=="previous")return "ERROR: invalid direction";
            return root.act("cycle",direction==="next"?1:-1)?"ACCEPTED: "+direction:"REJECTED: queue full";
        }
        function status():string {return JSON.stringify({mode:root.displayIdentity?.mode??null,stale:root.stale,busy:root.busy,pending:root.pending,queued:root.state.queue.length,error:root.error,revision:"stable-refresh-1"});}
    }
}
