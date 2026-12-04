import QtQuick
import Quickshell
import qs.Common
import qs.DCommon.Common as DC
import "./Old" as Old
import "./Old/runtime" as OldRuntime
import "./Dell" as Dell
import "./Dell/runtime" as Runtime
import "./Dell/ui" as UI
import "./CpuFan" as Cpu
import "./GpuFan" as Gpu

ShellRoot {
    id: root
    property var oldRuntime: null
    property var oldWidget: null
    property var runtime: null
    property var widget: null
    property var cpu: null
    property var gpu: null
    property var panel: null
    property int step: 0
    function check(ok,message) { if(!ok)throw new Error(message); }
    FloatingWindow { visible:false; Item { id:host;width:728;height:690 } }
    QtObject {
        id:stub
        property var pluginDaemonInstances: ({dellG15:root.runtime})
        property var availablePlugins: ({dellG15:{componentPaths:{daemon:"verified-fixture"}}})
        signal pluginDataChanged(string pluginId)
        function getPluginVariants(id) {return [];}
    }
    Component {id:oldRuntimeType;OldRuntime.DellRuntime {}}
    Component {id:oldWidgetType;Old.DellG15 {}}
    Component {id:runtimeType;Runtime.DellRuntime {}}
    Component {id:widgetType;Dell.DellG15 {}}
    Component {id:cpuType;Cpu.DellCpuFan {}}
    Component {id:gpuType;Gpu.DellGpuFan {}}
    Component.onCompleted: {
        Quickshell.watchFiles=false;DC.Style.theme=Theme;
        oldRuntime=oldRuntimeType.createObject(host,{active:false,executable:Quickshell.env("DELL_TEST_BACKEND")});
        oldWidget=oldWidgetType.createObject(host);
    }
    Timer {
        interval:180;repeat:true;running:true
        onTriggered: {
            try {
                if(step===0) {oldWidget.destroy();oldRuntime.destroy();}
                else if(step===1) {
                    runtime=runtimeType.createObject(host,{active:false,executable:Quickshell.env("DELL_TEST_BACKEND")});
                    widget=widgetType.createObject(host,{pluginId:"dellG15",pluginService:stub});
                    cpu=cpuType.createObject(host,{pluginId:"dellCpuFan",pluginService:stub,controller:runtime});
                    gpu=gpuType.createObject(host,{pluginId:"dellGpuFan",pluginService:stub,controller:runtime});
                    for(var entry of [widget,cpu,gpu]) {
                        var content=entry.popoutContent.createObject(host,{width:728});
                        check(content!==null,"package panel closure loads from every entry");
                    }
                    runtime.act("custom",{power_w:35,target_c:80});
                } else if(step===2) {
                    if(runtime.pending)return;
                    check(!runtime.error&&runtime.customPolicy?.managed&&runtime.customPolicy.active.power_w===35,"new runtime verifies Custom after old module warmed: "+runtime.error);
                    runtime.act("mode","balanced");
                } else if(step===3) {
                    if(runtime.pending)return;
                    check(!runtime.error&&runtime.identity?.mode==="Balanced"&&!runtime.customPolicy.managed,"normal preset exits Custom");
                    console.info("DELL_SMOKE_PASS: exact staged runtime and main/fan panels, warm old modules, Custom transaction and preset exit");Qt.quit();
                }
                step++;
            } catch(error){console.error("DELL_SMOKE_FAIL: "+error.message);stop();Qt.quit();}
        }
    }
}
