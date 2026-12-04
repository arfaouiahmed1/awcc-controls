import QtQuick
import Quickshell
import qs.Common
import qs.DCommon.Common as DC
import "./Dell/ui" as UI
import "./Dell/ui" as FanUI
import "./Dell" as Dell
import "./CpuFan" as Cpu
import "./GpuFan" as Gpu

ShellRoot {
    id: root
    property var entries: []
    property var retained: []
    property int step: 0
    function check(ok,message) {if(!ok)throw new Error(message);}
    function named(item,name) {if(item.objectName===name)return item;for(var child of item.children??[]){var result=named(child,name);if(result)return result;}return null;}
    function popup(item) {if('shouldBeVisible' in item&&'pluginContent' in item)return item;for(var child of item.children??[]){var result=popup(child);if(result)return result;}return null;}
    FloatingWindow {visible:false;Item{id:host;width:728;height:690}}
    QtObject {
        id:service
        property var snapshot:null
        property int telemetrySubscribers:0
        property int expandedPanels:0
        property var customPolicy: ({available:true,managed:false,saved:{power_w:40,target_c:85},limits:{power_min_w:15,power_max_w:115,target_min_c:65,target_max_c:95}})
        property var startupPolicy: ({state:"verified"})
        property var displayIdentity: ({mode:"Custom",turbo:"efficient"})
        property var identity:displayIdentity
        property bool healthy:true
        property bool pending:false
        property bool busy:false
        property bool stale:false
        property bool canAct:true
        property bool tuningOn:true
        property string error:""
        function metricNumber(key){return null;}
        function metricValue(key,unit){return "Unavailable";}
        function sensorNumber(key){return null;}
        function act(kind,value){throw new Error("lifecycle must not dispatch");}
    }
    Component {id:mainType;Dell.AwccControls {}}
    Component {id:cpuType;Cpu.DellCpuFan {}}
    Component {id:gpuType;Gpu.DellGpuFan {}}
    Component.onCompleted: {
        DC.Style.theme=Theme;
        for(var type of [mainType,cpuType,gpuType]) {
            var entry=type.createObject(host,{controller:service});
            var content=entry.popoutContent.createObject(host,{width:728,height:658});
            check(content!==null,"retained popout content created");
            entries.push(entry);retained.push(content);
        }
    }
    Timer {interval:180;repeat:true;running:true
        onTriggered: {try {
            for(var i=0;i<entries.length;i++) {
                var pop=popup(entries[i]);check(pop!==null,"real Dux popout lifecycle available");
                var content=retained[i],loader=named(content,"customEditorLoader");
                if(step===0) {
                    pop.shouldBeVisible=true;
                } else if(step===1) {
                    check(loader.active,"Custom editor is shown for the confirmed Custom mode");loader.item.editPower(25);
                    check(loader.item.dirty,"draft changed");pop.shouldBeVisible=false;
                } else if(step===2) {
                    check(loader.item.draft.power_w===40&&!loader.item.dirty,"ordinary popout close discards the draft while content is retained");
                    check(retained[i]===content,"same warm content instance survives");
                    pop.shouldBeVisible=true;
                } else if(step===3) {
                    check(loader.item.draft.power_w===40&&!loader.item.dirty,"reopen starts from saved values");pop.shouldBeVisible=false;
                }
            }
            if(step===3){console.info("DELL_SMOKE_PASS: retained main and fan popouts discard drafts on actual close lifecycle");stop();Qt.quit();}
            step++;
        } catch(error){console.error("DELL_SMOKE_FAIL: "+error.message);stop();Qt.quit();}}
    }
}
