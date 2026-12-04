// One owner for reads, writes and bounded user intent. No hardware access.
var modes = ["Battery Saver", "Quiet", "Balanced", "Performance"];
var keys = ["battery", "quiet", "balanced", "performance"];
function customLimits(limits) {
    return limits && ["power_min_w","power_max_w","target_min_c","target_max_c"].every(function(key) { return Number.isInteger(limits[key]); })
        && limits.power_min_w >= 15 && limits.power_max_w <= 115 && limits.power_min_w <= limits.power_max_w
        && limits.target_min_c >= 65 && limits.target_max_c <= 95 && limits.target_min_c <= limits.target_max_c;
}
function create() { return {busy:false,pending:false,healthy:false,kind:"",snapshot:null,telemetry:null,display:null,queued:null,activeTarget:null,activeCustom:null,customStartedAt:0,actionError:"",error:"",lastRead:0,requestedAt:0,refreshedForFull:false}; }
function valid(data, now) {
    return data && modes.concat(["Custom","G-Mode"]).indexOf(data.mode)>=0 && typeof data.mode_sampled_at_ms === "number" && data.mode_sampled_at_ms>0 && data.mode_sampled_at_ms<=now && now-data.mode_sampled_at_ms<=15000;
}
function stale(s, now) { return !s.healthy || !s.lastRead || now-s.lastRead>45000; }
function poll(s, expanded) { if(s.busy)return null; s.busy=true;s.kind="read";return [expanded?"json":"mode-json"]; }
function args(kind,value) {
    if (kind === "custom" && value && Number.isInteger(value.power_w) && Number.isInteger(value.target_c)
            && value.power_w >= 15 && value.power_w <= 115 && value.target_c >= 65 && value.target_c <= 95)
        return ["custom", String(value.power_w), String(value.target_c)];
    if(kind==="mode" && keys.indexOf(value)>=0)return ["set",value];
    if(kind==="turbo" && ["off","efficient","full"].indexOf(value)>=0)return ["turbo",value];
    if(kind==="gmode" && value===true)return ["toggle-g"];
    if((kind==="cpuFan" || kind==="gpuFan") && [0,15,30,50].indexOf(value)>=0)return ["fan-boost",kind==="cpuFan"?"cpu":"gpu",String(value)];
    return null;
}
function request(s,kind,value,now) {
    if(kind!=="cycle" && !args(kind,value))return null;
    if(kind==="cycle" && value!==1 && value!==-1)return null;
    if(!s.pending){s.actionError="";s.error="";}
    s.requestedAt=0;
    s.refreshedForFull=false;
    if(kind==="cycle") {
        if(value!==1 && value!==-1)return null;
        if(s.queued?.kind==="mode") {
            s.queued.value=keys[(keys.indexOf(s.queued.value)+value+4)%4];
        } else if(s.queued?.kind==="cycle") s.queued.steps=(s.queued.steps+value)%4;
        else if(s.activeTarget && modes.indexOf(s.activeTarget)>=0) s.queued={kind:"mode",value:keys[(modes.indexOf(s.activeTarget)+value+4)%4]};
        else s.queued={kind:"cycle",steps:value};
    } else {
        if(!args(kind,value))return null;
        s.queued={kind:kind,value:value};
    }
    s.pending=true;
    if(!s.busy){s.actionError="";s.error="";return poll(s,false);}
    return null;
}
function fail(s,message) {s.queued=null;s.activeTarget=null;s.activeCustom=null;s.pending=false;s.busy=false;s.error=message;return null;}
function finish(s,code,output,now) {
    if(!s.busy)return null;
    if(s.kind==="action") {
        if(code!==0)s.actionError="Action failed; checking actual state. "+String(output).trim().slice(0,240);
        s.kind="read";return ["json"];
    }
    var data=null;try{data=JSON.parse(output);}catch(_){}
    if(code!==0 || !valid(data,now)) {s.healthy=false;return fail(s,(s.actionError?s.actionError+"\n":"")+"Dell status unavailable. "+String(output).trim().slice(0,240));}
    s.healthy=true;s.lastRead=now;s.snapshot=data;
    var display={mode:data.mode,turbo:["off","efficient","full"].indexOf(data.turbo_mode)>=0?data.turbo_mode:null};
    if(JSON.stringify(display)!==JSON.stringify(s.display))s.display=display;
    if(data.sensors && typeof data.sampled_at_ms==="number")s.telemetry=data;
    if(s.actionError)return fail(s,s.actionError);
    if(s.activeTarget && data.mode!==s.activeTarget)return fail(s,"Mode read-back mismatch; no further changes issued.");
    if (s.activeCustom) {
        var c = data.custom_policy;
        if (data.mode !== "Custom" || ["off", "efficient", "full"].indexOf(data.turbo_mode) < 0 || !c?.managed
                || c.active?.power_w !== s.activeCustom.power_w || c.active?.target_c !== s.activeCustom.target_c
                || !Number.isFinite(data.power_limit_w) || data.power_limit_w <= 0 || data.power_limit_w > s.activeCustom.power_w
                || data.tcc_target_c !== s.activeCustom.target_c || data.mode_sampled_at_ms < s.customStartedAt)
            return fail(s,"Custom read-back mismatch; check actual CPU policy.");
        s.activeCustom=null;
    }
    s.activeTarget=null;
    var intent=s.queued;s.queued=null;
    if(intent) {
        if (intent.kind === "custom") {
            var cap = data.custom_policy;
            var limits = cap?.limits;
            if (!cap?.available || !customLimits(limits) || intent.value.power_w < limits.power_min_w || intent.value.power_w > limits.power_max_w
                    || intent.value.target_c < limits.target_min_c || intent.value.target_c > limits.target_max_c)
                return fail(s,"Custom CPU controls unavailable or outside hardware limits.");
        }
        var command;
        if(intent.kind==="cycle") {
            if(intent.steps===0){s.busy=false;s.pending=false;s.error="";return null;}
            var index=modes.indexOf(data.mode);
            if(index<0){
                index=modes.indexOf(data.prev_mode);
                if(index<0)return fail(s,"Previous normal preset unavailable; select a preset directly.");
                index+=intent.steps>0?intent.steps-1:intent.steps+1;
            } else index+=intent.steps;
            index=(index+4)%4;
            intent={kind:"mode",value:keys[index]};
        }
        command=args(intent.kind,intent.value);
        if(command){s.customStartedAt=now;s.activeCustom=intent.kind==="custom"?intent.value:null;s.kind="action";s.activeTarget=intent.kind==="mode"?modes[keys.indexOf(intent.value)]:null;s.error="";return command;}
    }
    s.busy=false;s.pending=false;s.error="";return null;
}
