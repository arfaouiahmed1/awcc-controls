import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import "State.js" as State
import "../ui" as DellUI
import "../Model.js" as Model
import "../CustomPolicy.js" as CustomPolicy
import "../Presentation.js" as Presentation

Item {
    id: root
    property string pluginId: "dellG15"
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

    property string executable: Quickshell.env("HOME") + "/.local/bin/dell-g15-mode"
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
    readonly property bool canAct: identity !== null && !pending
    // Debounced thermal events (hot, at the limit, cooled, fan maxed). Pills and the pop-up listen.
    signal thermalAlert(var info)
    property var eventState: null
    property real lastEventSample: 0
    function detectEvents() {
        var stamp = snapshot?.sampled_at_ms ?? 0;
        if (!healthy || !stamp || stamp === lastEventSample) return;
        lastEventSample = stamp;
        var settings = SettingsData.pluginSettings.dellG15 ?? {};
        if (Presentation.options(settings, false).alerts === "off") return;
        var wall = metricNumber("tcc_target_c") ?? 85;
        var result = Presentation.thermalEvents(eventState, {
            cpu: {temp: sensorNumber("cpu_temp"), rpm: sensorNumber("cpu_rpm")},
            gpu: {temp: sensorNumber("gpu_temp"), rpm: sensorNumber("gpu_rpm")}
        }, wall);
        eventState = result.state;
        for (var event of result.events)
            thermalAlert(Object.assign({}, event, {text: Presentation.eventText(event, settings), stamp: Date.now()}));
    }
    property int requestId: 0
    property int completedId: 0
    property string output: ""
    property string errors: ""
    function publish() {
        snapshot = state.telemetry ? Object.assign({}, state.telemetry, state.snapshot) : state.snapshot;
        confirmedIdentity = state.display;
        busy=state.busy; pending=state.pending; queueTargets=State.project(state); healthy=state.healthy; error=state.error; now=Date.now();
    }
    function launch(args) {
        if(!args)return;
        output=""; errors=""; requestId++;
        worker.command=["/usr/bin/timeout","--signal=TERM","--kill-after=2s",state.kind==="action"?"60s":"12s",executable].concat(args);
        worker.running=true; startupWatch.restart();publish();
    }
    function finish(id,code,text) {
        if(id!==requestId || completedId===id)return;
        completedId=id;startupWatch.stop();
        var next=State.finish(state,code,text,Date.now());publish();detectEvents();if(next)launch(next);
    }
    function refresh() {launch(State.poll(state,expandedPanels>0 || telemetrySubscribers>0));}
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
    Variants {
        model: SettingsData.getFilteredScreens("osd")
        delegate: DellUI.DellModeOSD { controller: root }
    }
    IpcHandler {
        target: "dell-g15"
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
