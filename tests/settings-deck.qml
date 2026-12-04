import QtQuick
import Quickshell
import qs.Common
import qs.DCommon.Common as DC
import "./Dell" as Dell

ShellRoot {
    id: root
    property var page: null
    property var widget: null
    property var host: null
    property var instancePage: null
    property var fan: null
    property string fanId: ""
    property int step: 0
    property int saves: 0
    function check(ok,message){if(!ok)throw new Error(message);}
    function named(item,name){if(item?.objectName===name)return item;for(var child of item?.children??[]){var found=named(child,name);if(found)return found;}return null;}
    function setting(item,key){if(item?.settingKey===key)return item;for(var child of item?.children??[]){var found=setting(child,key);if(found)return found;}return null;}
    function categoryLabels(item){if(item?.visible&&["Panel","Desktop","Bar","Motion"].indexOf(item.text)>=0)check(!item.truncated,"category labels stay readable at large text: "+item.text);for(var child of item?.children??[])categoryLabels(child);}
    function visibleText(item,text){if(item?.visible&&item.text===text)return true;return (item?.children??[]).some(child=>visibleText(child,text));}
    FloatingWindow {visible:false;implicitWidth:1000;implicitHeight:800;Item{id:content;anchors.fill:parent}}
    QtObject {
        id: stub
        property var pluginDaemonInstances: ({dellG15:Dell.DellService})
        property var availablePlugins: ({dellG15:{permissions:["settings_read","settings_write"],componentPaths:{widget:"./DellG15.qml",daemon:"./runtime/DellRuntime.qml"}}})
        signal pluginDataChanged(string pluginId)
        function getPluginVariants(id){return [];}
        function loadPluginData(id,key,fallback){return SettingsData.getPluginSetting(id,key,fallback);}
        function savePluginData(id,key,value){root.saves++;SettingsData.setPluginSetting(id,key,value);pluginDataChanged(id);return true;}
    }
    QtObject {
        id: instanceStub
        readonly property var availablePlugins: stub.availablePlugins
        signal pluginDataChanged(string pluginId)
        function getPluginVariants(id){return [];}
        function loadPluginData(id,key,fallback){var cfg=SettingsData.getDesktopWidgetInstance(root.fanId)?.config??{};return key in cfg?cfg[key]:SettingsData.getPluginSetting(id,key,fallback);}
        function savePluginData(id,key,value){root.saves++;var cfg={};cfg[key]=value;SettingsData.updateDesktopWidgetInstanceConfig(root.fanId,cfg);pluginDataChanged(id);return true;}
    }
    Component{id:settingsComponent;Dell.DellSettings{}}
    Component{id:widgetComponent;Dell.DellG15{}}
    Component.onCompleted:{
        DC.Style.theme=Theme;DC.Style.settings=SettingsData;Dell.DellService.executable=Quickshell.env("DELL_TEST_BACKEND");
        Dell.DellService.active=false;
        var stamp=Date.now();Dell.DellService.snapshot={sampled_at_ms:stamp,mode_sampled_at_ms:stamp,mode:"Balanced",turbo_mode:"efficient",tcc_target_c:85,gpu_utilization_pct:37,cpu_power_w:0,gpu_power_w:18,gpu_vram_used_mb:512,
            sensors:{sampled_at_ms:stamp,valid:{cpu_temp:true,gpu_temp:true,cpu_rpm:true,gpu_rpm:true},cpu_temp:64,gpu_temp:52,cpu_rpm:0,gpu_rpm:2400}};
        Dell.DellService.now=stamp;Dell.DellService.healthy=true;
        page=settingsComponent.createObject(content,{width:720,pluginService:stub});
        widget=widgetComponent.createObject(content,{pluginId:"dellG15",pluginService:stub});
        host=widget.popoutContent.createObject(content,{width:728,height:640});
    }
    Timer{interval:160;repeat:true;running:true
        onTriggered:{try{
            var view=named(page,"settingsView");
            if(step===0){
                check(view!==null,"native grouped settings view exists");check(saves===0,"opening settings never saves defaults");
                for(var category of ["desktop","bar","motion","panel"]){view.category=category;}
                check(saves===0,"category navigation does not write settings");
                check(setting(page,"mainReading")&&setting(page,"typeEmphasis")===null,"panel fields are real and scoped to the active category");
                check(visibleText(setting(page,"accentRole").control,"Primary"),"dropdown trigger displays its current selection");
                check(visibleText(setting(page,"mainReading").control,"Temperature"),"selector displays its current value, not only an arrow");
                var toggle=setting(page,"showGpuUtilization");check(toggle.control.Accessible.name===toggle.label,"native toggle has its visible name");toggle.control.handleClick();
            }else if(step===1){
                check(saves===1&&!setting(page,"showGpuUtilization").control.checked,"explicit toggle writes once and reloads");
                check(!named(host,"usageValue").visible,"edit reaches already-open native panel");
                var choice=setting(page,"mainReading").control;choice.selectedIndex=1;choice.selectCurrent();
            }else if(step===2){
                check(named(host,"thermalInstrument").mainReading==="rpm","saved readout choice reaches open instrument");
                check(named(view,"settingsInstrument").mainReading==="rpm","miniature uses the same saved preference");
                check(named(view,"settingsInstrument").rpm===0,"miniature shows measured zero, never HTML samples");
                var width=setting(page,"panelWidth").control;width.commit(780);
            }else if(step===3){
                check(widget.popoutWidth===780,"native slider updates live panel width");
                var slider=setting(page,"panelWidth").control;
                var dragBefore=saves;slider.isDragging=true;slider.commit(900);
                check(saves===dragBefore,"a drag step does not write settings");
                slider.sliderDragFinished(900);
                check(saves===dragBefore+1,"the finished drag writes exactly once");
                var before=saves;view.category="motion";check(saves===before,"loading motion fields does not save defaults");
                var emphasis=setting(page,"typeEmphasis").control;emphasis.selectedIndex=1;emphasis.selectCurrent();
            }else if(step===4){
                check(named(host,"thermalInstrument").typeEmphasis==="restrained","type emphasis reaches real panel");
                view.category="desktop";named(view,"addFanPair").click();named(view,"addFanPair").click();
                var fans=SettingsData.desktopWidgetInstances.filter(item=>item.widgetType==="dellG15");check(fans.length===2,"settings add-pair remains explicit and idempotent");
                var opacity=setting(page,"desktopBackgroundOpacity").control;opacity.commit(0);
            }else if(step===5){
                check(setting(page,"desktopBackgroundOpacity").value===0,"zero background opacity is preserved");
                var before=saves;view.category="bar";check(saves===before,"bar preview construction makes no writes");
                var bar=setting(page,"barDisplay").control;bar.selectedIndex=1;bar.selectCurrent();
            }else if(step===6){
                check(!named(view,"previewBarText").visible,"icon-only bar preview hides text");
                var before=saves;stub.pluginDataChanged("dellG15");check(saves===before,"external value refresh does not persist defaults");
                view.category="panel";view.width=320;Theme.fontScale=2;
            }else if(step===7){
                check(setting(page,"mainReading").width<=view.width,"large-text settings rows remain bounded");
                categoryLabels(view);
                view.width=720;Theme.fontScale=1;
                var fans=SettingsData.desktopWidgetInstances.filter(item=>item.widgetType==="dellG15");fanId=fans[1].id;
                instancePage=settingsComponent.createObject(content,{width:500,instanceId:fanId,instanceData:fans[1],pluginService:instanceStub});
                instancePage.instanceData=Qt.binding(()=>SettingsData.getDesktopWidgetInstance(root.fanId));
                fan=Qt.createComponent("./Dell/DesktopFan.qml").createObject(content,{width:300,height:140,controller:null,instanceId:fanId,lockScreen:true});
                fan.controller=Dell.DellService;
                fan.instanceData=Qt.binding(()=>SettingsData.getDesktopWidgetInstance(root.fanId));
            }else if(step===8){
                check(named(instancePage,"settingsView").settings.sensor==="gpu","instance settings keep the real scoped sensor");
                setting(instancePage,"desktopShowTemperature").control.handleClick();
                var before=saves;SettingsData.updateDesktopWidgetInstanceConfig(fanId,{sensor:"cpu"});
                check(saves===before,"external instance refresh never saves defaults");
            }else if(step===9){
                check(!named(fan,"instrumentSecondary").visible,"instance edit changes only the selected desktop fan");
                check(named(instancePage,"settingsView").settings.sensor==="cpu","externally supplied instance data refreshes its preview");
                stub.savePluginData("dellG15","desktopFanAccent","secondary");
            }else if(step===10){
                check(named(fan,"desktopInstrument").containerColor===Theme.secondaryContainer,"global defaults reach existing instance fans");
                check(named(instancePage,"settingsView").options.desktopFanAccent==="secondary","global defaults reach already-open instance settings");
                view.category="desktop";stub.savePluginData("dellG15","motionMode","reduced");stub.savePluginData("dellG15","desktopMotionMode","normal");
            }else if(step===11){
                view.category="fan";
                check(visibleText(view,"Layout")&&visibleText(view,"What to show")&&visibleText(view,"Colour and motion")&&visibleText(view,"Alerts and visibility"),"the fan page is grouped into four sections");
                check(setting(view,"fanPillAutoHide")!==null&&setting(view,"fanPillHideBelow")===null,"the cool threshold is hidden until auto-hide is on 'while cool'");
                check(visibleText(view,"Fan icon")&&visibleText(view,"Temperature")&&visibleText(view,"Trend line"),"what-to-show options are chips in one row");
                view.edited("fanPillRotation","cw","");
                check(SettingsData.getPluginSetting("dellG15","fanPillSpin",null)===true&&SettingsData.getPluginSetting("dellG15","fanPillSpinDirection",null)==="clockwise","one rotation choice writes both stored keys");
                view.edited("fanPillRotation","swapped","");
                check(SettingsData.getPluginSetting("dellG15","fanPillSpinDirection",null)==="oppositeSwapped","swapped direction maps correctly");
                view.edited("fanPillRotation","off","");
                check(SettingsData.getPluginSetting("dellG15","fanPillSpin",null)===false,"Still switches rotation off");
                view.edited("fanPillShowIcon",false,"");view.edited("fanPillAutoHide","cool","");view.edited("fanPillShowRpm",false,"");
            }else if(step===12){
                var viewNow=named(page,"settingsView");
                check(setting(viewNow,"fanPillHideBelow")!==null,"the threshold appears once auto-hide is 'while cool'");
                check(setting(viewNow,"fanPillRotation")===null&&setting(viewNow,"fanPillAccent")===null,"rotation and accent vanish when the icon is off");
                check(!visibleText(viewNow,"RPM unit"),"the unit chip vanishes when speed is off");
                viewNow.edited("fanPillShowIcon",true,"");viewNow.edited("fanPillShowRpm",true,"");viewNow.edited("fanPillAutoHide","off","");viewNow.edited("fanPillSpin",true,"");viewNow.category="desktop";
            }else if(step===13){
                var miniature=named(view,"instrumentDial");check(miniature.motionEnabled,"desktop preview honors explicit independent normal motion");
                var before=saves;stub.availablePlugins={dellG15:{permissions:["settings_read"],componentPaths:{widget:"./DellG15.qml",daemon:"./runtime/DellRuntime.qml"}}};
                page.saveValue("mainReading","temperature");check(saves===before,"read-only settings service refuses edits");
                SettingsData.desktopWidgetInstances=[];page.addFanPair();check(SettingsData.desktopWidgetInstances.length===0,"read-only settings cannot add desktop instances");
            }else{
                console.info("DELL_SMOKE_PASS: explained settings, measured previews, explicit-only persistence and live updates");stop();Qt.quit();
            }
            step++;
        }catch(error){console.error("DELL_SMOKE_FAIL: "+error.message);stop();Qt.quit();}}
    }
    Timer{interval:18000;running:true;onTriggered:{console.error("DELL_SMOKE_FAIL: settings timeout");Qt.quit();}}
}
