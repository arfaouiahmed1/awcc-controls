import QtQuick
import Quickshell
import qs.Common
import qs.DCommon.Common as DC
import "./Dell/ui" as UI

// Custom mode's fan curve editor against a fake service: drag saves once on release, tabs, reset, status.
ShellRoot {
    id: root
    property int step: 0
    property var actions: []
    readonly property bool visual: Quickshell.env("DELL_TEST_VISUAL") === "1"
    readonly property var defaults: ({cpu:[[55,0],[70,20],[82,50],[92,100]], gpu:[[50,0],[65,20],[77,50],[87,100]],
        modes:{cpu:"auto",gpu:"auto"}, offsets:{cpu:0,gpu:0}})
    function withModes(base, cpu, gpu) { var c=JSON.parse(JSON.stringify(base));c.modes={cpu:cpu,gpu:gpu};return c; }
    function check(ok, message) { if (!ok) throw new Error(message); }
    function named(item, name) {
        if (item.objectName === name) return item;
        for (var child of item.children ?? []) { var result=named(child,name);if(result)return result; }
        return null;
    }
    function policy(curve, running) {
        return {available:true,managed:true,saved:{power_w:45,target_c:90},active:{power_w:45,target_c:90},
            limits:{power_min_w:15,power_max_w:95,target_min_c:65,target_max_c:95},
            fan_curve:{curve:curve,defaults:root.defaults,running:running,
                temps:running?{cpu:74,gpu:null}:null,boost:running?{cpu:35,gpu:0}:null}};
    }
    QtObject {
        id: service
        property var customPolicy: root.policy(root.withModes(root.defaults,"curve","curve"), true)
        property bool canAct: !pending
        property bool pending: false
        function act(kind,value) { root.actions=root.actions.concat([{kind:kind,value:value}]);pending=true;return true; }
    }
    FloatingWindow {
        visible: root.visual
        title: "Fan curve — inert fixture"
        implicitWidth: 560; implicitHeight: 520
        color: Theme.surface
        UI.AwccCustomControl { id: card; x: 16; y: 16; width: 528; service: service }
    }
    Component.onCompleted: DC.Style.theme=Theme
    Timer {
        id: ticker
        interval: 180; repeat: true; running: true
        onTriggered: {
            try {
                var curve=named(card,"fanCurve");
                if(root.step===0) {
                    check(curve&&curve.visible,"the curve shows in active Custom");
                    check(root.actions.length===0,"showing the curve dispatches nothing");
                    check(named(curve,"fanCurveStatus").text==="CPU 74 °C · boost 35 %","live CPU temperature and boost");
                    check(named(curve,"fanCurveNow").visible,"the current point is marked");
                    check(named(curve,"fanCurveGraph").visible&&!named(curve,"fanAutoText").visible,"Curve mode shows the graph");
                    curve.move(1,72,30);
                    check(root.actions.length===0,"dragging alone saves nothing");
                    curve.commit();
                    check(root.actions.length===1&&root.actions[0].kind==="fanCurve","letting go saves once");
                    check(JSON.stringify(root.actions[0].value.cpu[1])==="[72,30]"&&JSON.stringify(root.actions[0].value.gpu)===JSON.stringify(root.defaults.gpu)&&root.actions[0].value.modes.cpu==="curve","only the dragged CPU point changes");
                    check(curve.points[1][0]===72,"the handle stays where it was dropped while saving");
                    check(named(curve,"fanCurveWall").visible&&named(curve,"fanCurveWall").text==="Limit 90°","the CPU graph marks the temperature wall");
                    check(named(curve,"fanCurvePreset-Default").on===false,"a dragged curve matches no preset");
                } else if(root.step===1) {
                    var saved=root.withModes(root.defaults,"curve","curve");saved.cpu=[[55,0],[72,30],[82,50],[92,100]];
                    service.customPolicy=root.policy(saved,true);service.pending=false;
                    check(curve.draft===null&&curve.points[1][1]===30,"the saved curve takes over from the draft");
                    check(named(curve,"resetFanCurve").enabled,"a changed curve can be reset");
                    curve.commit();
                    check(root.actions.length===1,"letting go without a change saves nothing");
                    named(curve,"fanCurveTab-gpu").children[1].clicked(null);
                } else if(root.step===2) {
                    check(curve.fan==="gpu"&&curve.points[0][0]===50,"the GPU tab shows the GPU curve");
                    check(!named(curve,"fanCurveWall").visible,"the GPU graph has no CPU wall");
                    check(named(curve,"fanCurvePreset-Default").on,"the default GPU curve lights Default");
                    named(curve,"fanCurvePreset-Aggressive").children[1].clicked(null);
                    check(root.actions.length===2&&JSON.stringify(root.actions[1].value.gpu)==="[[40,10],[53,35],[65,70],[75,100]]","a preset saves in one click, for this fan only");
                    check(JSON.stringify(root.actions[1].value.cpu)===JSON.stringify([[55,0],[72,30],[82,50],[92,100]]),"the CPU curve is untouched");
                    root.actions=root.actions.slice(0,1);service.pending=false;
                    check(named(curve,"fanCurveStatus").text==="GPU asleep · no extra boost","an asleep GPU says so");
                    curve.move(0,99,100);
                    check(curve.points[0][0]===62&&curve.points[0][1]===20,"a point can't pass its neighbour: "+JSON.stringify(curve.points[0]));
                    curve.draft=null;
                    named(curve,"resetFanCurve").clicked();
                    check(root.actions.length===2&&root.actions[1].kind==="fanCurveReset","Reset sends one reset");
                    service.pending=false;
                    service.customPolicy=root.policy(root.defaults,false);
                } else if(root.step===3) {
                    check(named(curve,"fanCurveStatus").text==="Not running: the fans follow Dell's curve","a stopped curve says so");
                    check(!named(curve,"fanCurveNow").visible,"no current point without a running curve");
                    check(named(curve,"fanAutoText").visible&&!named(curve,"fanCurveGraph").visible,"Auto shows no graph");
                    check(named(curve,"fanMode-auto").checked,"Auto is selected");
                    named(curve,"fanMode-offset").clicked();
                    check(root.actions.length===3&&root.actions[2].value.modes.gpu==="offset"&&root.actions[2].value.modes.cpu==="auto","picking Offset saves at once, for this fan only");
                    check(named(curve,"fanOffsetSlider").parent.visible,"Offset shows its slider while saving");
                    var s3=root.withModes(root.defaults,"auto","offset");service.customPolicy=root.policy(s3,true);service.pending=false;
                    curve.setOffset(40);
                    check(root.actions.length===4&&root.actions[3].value.offsets.gpu===40,"moving the offset saves on release");
                    check(named(curve,"fanOffsetReadout").text==="+40 %","the readout follows");
                    service.pending=false;
                    var s4=root.withModes(root.defaults,"curve","offset");s4.offsets.gpu=40;
                    service.customPolicy=root.policy(s4,true);curve.fan="cpu";
                    if(root.visual) {
                        ticker.stop();
                        check(card.grabToImage(function(result){
                            try {check(result.saveToFile(Quickshell.env("DELL_SHOT_DIR")+"/dell-fan-curve.png"),"capture");root.step=4;ticker.start();}
                            catch(error){console.error("DELL_SMOKE_FAIL: "+error.message);Qt.quit();}
                        }),"capture request");
                        return;
                    }
                } else {
                    console.info("DELL_SMOKE_PASS: fan curve editor saves once on release, clamps points, resets and reports its state");
                    Qt.quit();
                    return;
                }
                root.step++;
            } catch(error) { console.error("DELL_SMOKE_FAIL: "+error.message); Qt.quit(); }
        }
    }
}
