// One owner for reads, writes and bounded user intent. No hardware access.
var modes = ["Battery Saver", "Quiet", "Balanced", "Performance"];
var keys = ["battery", "quiet", "balanced", "performance"];
// Strict FIFO: each accepted press is its own verified step. Four cycle steps would be a full lap.
var QUEUE_MAX = 3;
function customLimits(limits) {
    return limits && ["power_min_w","power_max_w","target_min_c","target_max_c"].every(function(key) { return Number.isInteger(limits[key]); })
        && limits.power_min_w >= 15 && limits.power_max_w <= 115 && limits.power_min_w <= limits.power_max_w
        && limits.target_min_c >= 65 && limits.target_max_c <= 95 && limits.target_min_c <= limits.target_max_c;
}
var tuneModes = {battery:"Battery Saver", quiet:"Quiet", balanced:"Balanced", performance:"Performance", gmode:"G-Mode"};
var eppChoices = ["power","balance_power","balance_performance","performance"];
function validTune(v) {
    return !!v && tuneModes[v.mode] !== undefined && [v.pl1,v.pl2,v.tcc].every(Number.isInteger)
        && v.pl1 >= 5 && v.pl1 <= v.pl2 && v.pl2 <= 115 && v.tcc >= 65 && v.tcc <= 95
        && ["off","efficient","full"].indexOf(v.turbo) >= 0 && eppChoices.indexOf(v.epp) >= 0;
}
// After a tuning action, the read-back must show exactly what was asked for.
function tuningMatches(data, check) {
    var t = data && data.tuning;
    if (!t) return false;
    if (check.kind === "tuning") return t.enabled === check.value;
    var m = t.modes && t.modes[tuneModes[check.value.mode]];
    return !!m && ["pl1","pl2","tcc","turbo","epp"].every(function(k) { return m[k] === check.value[k]; });
}
// Custom fan curve: 4 [temperature, boost] points per fan, temperatures rising, boost never dropping.
function validCurve(c) {
    return !!c && ["cpu","gpu"].every(function(fan) {
        var points=c[fan];
        return ["auto","offset","curve"].indexOf(c.modes?.[fan])>=0 && Number.isInteger(c.offsets?.[fan])
            && c.offsets[fan]>=0 && c.offsets[fan]<=100 && Array.isArray(points) && points.length===4 && points.every(function(p,i) {
            return Array.isArray(p) && p.length===2 && Number.isInteger(p[0]) && Number.isInteger(p[1])
                && p[0]>=30 && p[0]<=100 && p[1]>=0 && p[1]<=100 && (i===0 || (p[0]>points[i-1][0] && p[1]>=points[i-1][1]));
        });
    });
}
function curveOnly(c) { return {cpu:c.cpu,gpu:c.gpu,modes:{cpu:c.modes?.cpu,gpu:c.modes?.gpu},offsets:{cpu:c.offsets?.cpu,gpu:c.offsets?.gpu}}; }
function create() { return {busy:false,pending:false,healthy:false,kind:"",snapshot:null,telemetry:null,display:null,queue:[],rejected:false,activeTuning:null,activeTarget:null,activeCustom:null,activeCurve:null,customStartedAt:0,actionError:"",error:"",lastRead:0}; }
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
    if(kind==="tuning" && typeof value==="boolean")return ["tuning",value?"on":"off"];
    if(kind==="fanCurve" && validCurve(value))return ["fan-curve","set",JSON.stringify(curveOnly(value))];
    if(kind==="fanCurveReset" && value===true)return ["fan-curve","reset"];
    if(kind==="modeTune" && validTune(value))
        return ["tuning","set",value.mode,String(value.pl1),String(value.pl2),String(value.tcc),value.turbo,value.epp];
    return null;
}
function request(s,kind,value,now) {
    s.rejected=false;
    if(kind==="cycle" ? (value!==1 && value!==-1) : !args(kind,value))return null;
    var last=s.queue[s.queue.length-1];
    if(kind!=="cycle" && last && last.kind===kind && JSON.stringify(last.value)===JSON.stringify(value))return null;
    if(s.queue.length>=QUEUE_MAX){s.rejected=true;return null;}
    if(!s.pending){s.actionError="";s.error="";}
    s.queue.push(kind==="cycle"?{kind:"cycle",steps:value}:{kind:kind,value:value});
    s.pending=true;
    if(!s.busy)return poll(s,false);
    return null;
}
// Cycle target from a confirmed mode: normal presets step and wrap; Custom/G-Mode restore the previous preset.
// Presets the laptop lacks (AWCC's device list, `supported` from the backend) are stepped over.
function cycleTarget(mode,prev,step,supported) {
    var allowed=modes.filter(function(m){return !Array.isArray(supported)||supported.indexOf(m)>=0||m===mode;});
    var index=allowed.indexOf(mode);
    if(index>=0)return keys[modes.indexOf(allowed[(index+step+allowed.length)%allowed.length])];
    index=modes.indexOf(prev);
    return index>=0?keys[index]:null;
}
// Display-only forecast for the OSD: [applying, ...upcoming] mode names. Never used to dispatch.
function project(s) {
    var mode=s.activeTarget||s.display?.mode||null, prev=s.snapshot?.prev_mode, out=s.activeTarget?[s.activeTarget]:[];
    for(var item of s.queue) {
        var key=item.kind==="cycle"?cycleTarget(mode,prev,item.steps,s.snapshot?.supported_modes):item.kind==="mode"?item.value:null;
        if(!key)continue;
        if(modes.indexOf(mode)>=0)prev=mode;
        mode=modes[keys.indexOf(key)];out.push(mode);
    }
    return out;
}
function fail(s,message) {s.queue=[];s.activeTarget=null;s.activeCustom=null;s.activeCurve=null;s.activeTuning=null;s.pending=false;s.busy=false;s.error=message;return null;}
function finish(s,code,output,now) {
    if(!s.busy)return null;
    if(s.kind==="action") {
        if(code!==0)s.actionError="Action failed; checking actual state. "+String(output).trim().slice(0,240);
        s.kind="read";return ["json"];
    }
    var data=null;try{data=JSON.parse(output);}catch(_){}
    // timeout exits 127 when the program isn't there: the plugin was installed without its backend.
    if(code===127 && /No such file|not found/.test(String(output))) {s.healthy=false;s.actionError="";return fail(s,"The awcc-controls backend isn't installed. Install it with the one-line command in the README at github.com/arfaouiahmed1/awcc-controls.");}
    if(code!==0 || !valid(data,now)) {s.healthy=false;return fail(s,(s.actionError?s.actionError+"\n":"")+"Status unavailable. "+String(output).trim().slice(0,240));}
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
    if (s.activeCurve) {
        var fc = data.custom_policy?.fan_curve, want = s.activeCurve === true ? fc?.defaults : s.activeCurve;
        if (!fc || !want || JSON.stringify(curveOnly(fc.curve)) !== JSON.stringify(curveOnly(want)))
            return fail(s,"Fan curve read-back mismatch; check the saved curve.");
        s.activeCurve=null;
    }
    if (s.activeTuning) {
        if (!tuningMatches(data, s.activeTuning)) return fail(s,"Tuning read-back mismatch; check the CPU tuning settings.");
        s.activeTuning=null;
    }
    s.activeTarget=null;
    var intent=s.queue.shift();
    if(intent) {
        if (intent.kind === "custom") {
            var cap = data.custom_policy;
            var limits = cap?.limits;
            if (!cap?.available || !customLimits(limits) || intent.value.power_w < limits.power_min_w || intent.value.power_w > limits.power_max_w
                    || intent.value.target_c < limits.target_min_c || intent.value.target_c > limits.target_max_c)
                return fail(s,"Custom CPU controls unavailable or outside hardware limits.");
        }
        if(intent.kind==="cycle") {
            var key=cycleTarget(data.mode,data.prev_mode,intent.steps,data.supported_modes);
            if(!key)return fail(s,"Previous normal preset unavailable; select a preset directly.");
            intent={kind:"mode",value:key};
        }
        var command=args(intent.kind,intent.value);
        if(command){s.customStartedAt=now;s.activeCustom=intent.kind==="custom"?intent.value:null;
            s.activeTuning=intent.kind==="tuning"||intent.kind==="modeTune"?{kind:intent.kind,value:intent.value}:null;
            s.activeCurve=intent.kind==="fanCurve"||intent.kind==="fanCurveReset"?intent.value:null;s.kind="action";s.activeTarget=intent.kind==="mode"?modes[keys.indexOf(intent.value)]:null;s.error="";return command;}
    }
    s.busy=false;s.pending=false;s.error="";return null;
}
