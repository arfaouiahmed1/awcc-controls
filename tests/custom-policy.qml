import QtQuick
import Quickshell
import qs.Common
import qs.Services
import qs.DCommon.Common as DC
import "./Dell/ui" as UI

ShellRoot {
    id: root
    property int step: 0
    property var actions: []
    property real withEditor: 0
    property real editorHeight: 0
    readonly property bool visual: Quickshell.env("DELL_TEST_VISUAL") === "1"
    function check(ok, message) { if (!ok) throw new Error(message); }
    function named(item, name) {
        if (item.objectName === name) return item;
        for (var child of item.children ?? []) { var result=named(child,name);if(result)return result; }
        return null;
    }
    function settle(item) {for(var child of item.children??[])settle(child);if(typeof item.forceLayout==="function")item.forceLayout();}
    function policy(saved, managed) {
        return {available:true,managed:managed,saved:saved,active:managed?saved:null,
            limits:{power_min_w:15,power_max_w:115,target_min_c:65,target_max_c:95}};
    }
    QtObject {
        id: service
        property var customPolicy: root.policy({power_w:45,target_c:90},false)
        property var startupPolicy: ({state:"verified"})
        property var displayIdentity: ({mode:"Balanced",turbo:"full"})
        property var identity: displayIdentity
        property bool canAct: !pending
        property bool tuningOn: true
        property bool pending: false
        property bool busy: false
        property bool stale: false
        property bool telemetryStale: false
        property string error: ""
        property var snapshot: null
        property bool accepting: true
        function act(kind,value) { root.actions=root.actions.concat([{kind:kind,value:value}]);if(accepting)pending=true; }
        function metricNumber(key) { return key==="tcc_target_c"?90:key==="power_limit_w"?45:null; }
        function metricValue(key,unit) { var n=metricNumber(key);return n===null?"Unavailable":n+unit; }
        function sensor(key) { return null; }
        function sensorNumber(key) { return key.indexOf("temp")>=0 ? 61 : key.indexOf("rpm")>=0 ? 1850 : null; }
        function sensorValue(key,unit) { var n=sensorNumber(key);return n===null?"Unavailable":n+unit; }
    }
    FloatingWindow {
        id: window
        visible: root.visual
        title: "Custom CPU controls — inert fixture"
        implicitWidth: 760
        implicitHeight: 710
        color: Theme.surface
        Item { id: host; anchors.fill: parent; anchors.margins:16
            UI.AwccPanel { id: panel; width:parent.width;service:service }
        }
    }
    Component.onCompleted: { DC.Style.theme=Theme; }
    Timer {
        id: ticker
        interval:180;repeat:true;running:true
        onTriggered: {
            try {
                var loader=named(panel,"customEditorLoader"),viewport=named(panel,"panelViewport");
                if(root.step===0) {
                    check(root.actions.length===0&&!loader.active&&!loader.visible,"construction is read-only and shows no editor outside Custom");
                    check(named(panel,"presetGroup").model.length===5&&named(panel,"presetGroup").model[4].text==="Custom","Custom is the fifth peer thermal mode");
                    var customGlyph=named(panel,"customModeGlyph");
                    check(customGlyph!==null&&customGlyph.paths["Custom"]!==undefined,"Custom has its own vector rotary-knob glyph");
                    settle(panel);var custom=named(panel,"openCustom"),group=named(panel,"presetGroup"),gmode=named(panel,"gmodeAction");
                    var edge=gmode.mapToItem(group,gmode.width,0).x;
                    check(Math.abs(edge-group.width)<1,"3x2 mode grid fills available width cleanly: edge="+edge+" group="+group.width);
                    check(named(panel,"turboGroup").currentIndex===2,"Balanced Full stays Full");
                    check(custom.live,"Custom tile is live when the policy is available");
                    custom.click();
                    check(root.actions.length===1&&JSON.stringify(root.actions[0])===JSON.stringify({kind:"custom",value:{power_w:45,target_c:90}}),"Custom tile applies the saved values in one action");
                    service.pending=false;
                } else if(root.step===1) {
                    check(!loader.active,"editor waits for the confirmed mode");
                    service.customPolicy=policy({power_w:45,target_c:90},true);
                    service.displayIdentity={mode:"Custom",turbo:"full"};
                } else if(root.step===2) {
                    check(loader.active&&loader.visible&&root.actions.length===1,"confirmed Custom shows the editor");
                    named(panel,"openCustom").click();
                    check(root.actions.length===1,"selecting the active Custom tile again dispatches nothing");
                    var editor=loader.item;
                    var cleanHeight=editor.height;
                    check(!named(editor,"applyCustom")&&!named(editor,"resetCustom"),"no Apply or Reset buttons: edits apply on their own");
                    named(editor,"customPowerSlider").forceActiveFocus(Qt.TabFocusReason);
                    named(editor,"customPowerSlider").stepBy(-1);
                    editor.editTarget(85);
                    check(editor.height===cleanHeight,"editing sliders causes zero vertical height jump");
                    check(root.actions.length===2&&JSON.stringify(root.actions[1].value)===JSON.stringify({power_w:44,target_c:90}),"a key press on a slider applies at once, without an Apply button");
                    check(editor.dirty&&editor.draft.target_c===85,"an edit made while applying stays in the draft");
                    root.actions=root.actions.slice(0,1);service.pending=false;
                    service.customPolicy=policy({power_w:45,target_c:90},true);
                    check(editor.draft.power_w===44&&root.actions.length===1,"poll keeps dirty draft");
                    editor.discard();
                    check(editor.draft.power_w===45&&editor.draft.target_c===90&&!editor.dirty,"discard restores saved values without hardware writes");
                    named(editor,"presetEco").apply();
                    check(root.actions.length===2&&JSON.stringify(root.actions[1])===JSON.stringify({kind:"custom",value:{power_w:25,target_c:75}}),"a preset applies in one click");
                    named(editor,"presetEco").apply();
                    check(root.actions.length===2,"a preset is not sent twice while pending");
                    root.actions=root.actions.slice(0,1);service.pending=false;
                    named(editor,"presetMax").apply();
                    check(JSON.stringify(root.actions[1].value)===JSON.stringify({power_w:115,target_c:95}),"Max stops at the machine's power limit");
                    root.actions=root.actions.slice(0,1);service.pending=false;
                    editor.editPower(115);
                    check(named(editor,"customPowerReadout").text==="Auto (115 W)","115 W displays as Auto (115 W)");
                    panel.panelOpen=false;
                    check(editor.draft.power_w===45&&!editor.dirty,"closing the popup discards the draft");
                    panel.panelOpen=true;
                } else if(root.step===3) {
                    var editor=loader.item;
                    editor.editPower(35);editor.editTarget(80);
                    editor.commit();
                    check(root.actions.length===2&&JSON.stringify(root.actions[1])===JSON.stringify({kind:"custom",value:{power_w:35,target_c:80}}),"one explicit Custom payload");
                    editor.commit();
                    check(root.actions.length===2,"pending: the same edit is not sent twice");
                    service.pending=false;service.error="Injected verification failure";
                    service.customPolicy=policy({power_w:45,target_c:90},true);
                    check(editor.draft.power_w===35&&editor.dirty&&editor.needsApply&&root.actions.length===2,"failure keeps the draft and does not retry on its own");
                } else if(root.step===4) {
                    service.error="";service.customPolicy=policy({power_w:35,target_c:80},true);
                    check(named(panel,"presetGroup").currentIndex===4,"verified Custom selects its peer mode tile");
                    check(!loader.item.dirty&&!loader.item.needsApply,"verified saved values settle the draft");
                    service.customPolicy=policy({power_w:35,target_c:80},false);
                    check(loader.item.needsApply&&named(loader.item,"customStatus").text.indexOf("Unmanaged")===0,"unmanaged firmware Custom asks for a preset or slider to establish a verified policy");
                    panel.width=340;Theme.fontScale=2;SettingsData.reduceMotion=true;
                } else if(root.step===5) {
                    var editor=loader.item;settle(editor);
                    check(editor.width===340,"narrow editor width");
                    for(var key of ["customPowerSlider","customTargetSlider"]) {
                        var item=named(editor,key);var p=item.mapToItem(editor,0,0);
                        check(item.width<=340&&p.x+item.width<=340.5,"bounded controls at 200%: "+key+" x="+p.x+" w="+item.width+" editor="+editor.width);
                        check(item.height>=44,"accessible control target: "+key+" h="+item.height);
                    }
                    check(named(editor,"customTargetSlider").y>=0,"temperature control remains reachable");
                    if(root.visual) {
                        ticker.stop();
                        check(editor.grabToImage(function(result){
                            try {check(result.saveToFile(Quickshell.env("DELL_SHOT_DIR")+"/dell-custom-narrow.png"),"narrow capture");root.step=6;ticker.start();}
                            catch(error){console.error("DELL_SMOKE_FAIL: "+error.message);Qt.quit();}
                        }),"capture request");
                        return;
                    }
                } else if(root.step===6) {
                    Theme.fontScale=1.23;panel.width=728;SettingsData.reduceMotion=false;
                } else if(root.step===7) {
                    settle(panel);
                    console.info("DELL_CUSTOM_GEOMETRY: scale=" + Theme.fontScale + " viewport=" + viewport.height + " content=" + viewport.contentHeight + " editor=" + loader.item.height);
                    check(viewport.contentHeight <= viewport.height, "Custom mode at 1.23x scale must fit without scrolling: content=" + viewport.contentHeight + " viewport=" + viewport.height);
                    if(root.visual) {
                        ticker.stop();
                        check(panel.grabToImage(function(result){
                            try {check(result.saveToFile(Quickshell.env("DELL_SHOT_DIR")+"/dell-custom-editor.png"),"editor capture");root.step=8;ticker.start();}
                            catch(error){console.error("DELL_SMOKE_FAIL: "+error.message);Qt.quit();}
                        }),"editor capture request");
                        return;
                    }
                } else if(root.step===8) {
                    settle(panel);
                    root.withEditor=viewport.contentHeight;root.editorHeight=loader.item.height;
                    check(root.editorHeight>0,"editor has a measured height");
                    check(!named(panel,"turboSection").visible,"Custom hides the turbo row: it always runs Full");
                    service.displayIdentity={mode:"Balanced",turbo:"full"};
                } else if(root.step===9) {
                    settle(panel);
                    // Regression: a closed Loader used to keep its last height as an empty slot below the profiles.
                    check(!loader.active&&!loader.visible,"leaving Custom unloads the editor");
                    var turboRow=named(panel,"turboSection");
                    check(turboRow.visible,"leaving Custom brings the turbo row back");
                    check(viewport.contentHeight<=root.withEditor-root.editorHeight+turboRow.height+Theme.spacingM+1,"leaving Custom gives back the whole editor slot: before="+root.withEditor+" editor="+root.editorHeight+" after="+viewport.contentHeight);
                    check(root.actions.length===2,"navigation and polling cause no extra actions: "+JSON.stringify(root.actions));
                    service.customPolicy={available:false,managed:false,saved:null,active:null,limits:null};
                } else if(root.step===10) {
                    var tile=named(panel,"openCustom");
                    check(!tile.live,"Custom tile is disabled when CPU controls are unavailable");
                    tile.click();
                    check(root.actions.length===2,"disabled Custom tile dispatches nothing");
                    service.customPolicy=policy({power_w:45,target_c:90},false);
                    service.displayIdentity={mode:"G-Mode",turbo:"full"};
                } else if(root.step===11) {
                    check(!named(panel,"openCustom").live,"Custom tile is disabled in G-Mode");
                    service.displayIdentity={mode:"Custom",turbo:"full"};
                    service.customPolicy={available:false,managed:false,saved:null,active:null,limits:null};
                } else if(root.step===12) {
                    check(loader.active&&!loader.item.canApply,"missing capabilities: edits cannot apply");
                    Theme.customThemeData=Object.assign({},Theme.currentThemeData,{primaryContainer:"#22509b",onPrimaryContainer:"#d9e3ff"});
                    Theme.currentTheme="custom";
                    Theme.onPrimaryContainer="#111111";
                } else if(root.step===13) {
                    check(named(panel,"gmodeAction").live,"G-Mode is reachable from Custom");
                    service.pending=false;panel.requestGMode();
                    check(root.actions.length===3&&JSON.stringify(root.actions[2])===JSON.stringify({kind:"mode",value:"balanced"}),"G-Mode from Custom first returns to Balanced");
                } else if(root.step===14) {
                    check(root.actions.length===3,"G-Mode waits for Balanced to be confirmed");
                    service.displayIdentity={mode:"Balanced",turbo:"full"};service.pending=false;
                } else if(root.step===15) {
                    check(root.actions.length===4&&JSON.stringify(root.actions[3])===JSON.stringify({kind:"gmode",value:true}),"G-Mode follows once Balanced is confirmed, with no dialog");
                    service.pending=false;
                } else if(root.step===16) {
                    service.displayIdentity={mode:"Custom",turbo:"full"};
                    service.accepting=false;panel.requestGMode();service.accepting=true;
                    check(root.actions.length===5&&root.actions[4].kind==="mode","rejected Balanced step is still the only action");
                    service.displayIdentity={mode:"Balanced",turbo:"full"};service.pending=true;service.pending=false;
                } else if(root.step===17) {
                    check(root.actions.length===5,"a later Balanced never triggers an unrequested G-Mode");
                } else if(root.step===18) {
                    check(named(panel,"thermalInstrument").contentColor.toString()==="#d9e3ff","raw theme container keeps its matching raw foreground");
                    console.info("DELL_SMOKE_PASS: Custom zero-scroll, inline Reset/Apply, unlocked Full, narrow controls and raw theme contrast");
                    Qt.quit();
                }
                root.step++;
            } catch(error) { console.error("DELL_SMOKE_FAIL: "+error.message);stop();Qt.quit(); }
        }
    }
}
