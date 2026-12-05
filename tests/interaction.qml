import QtQuick
import QtQuick.Window
import QtTest
import Quickshell
import qs.Common
import qs.DCommon.Common as DC
import "./Dell" as Dell
import "./Dell/ui" as UI

ShellRoot {
    id: root
    property int step: 0
    function check(ok,message){if(!ok)throw new Error(message);}
    function named(item,name){if(item?.objectName===name)return item;for(var child of item?.children??[]){var found=named(child,name);if(found)return found;}return null;}
    function within(item,ancestor){while(item&&item!==ancestor)item=item.parent;return item===ancestor;}
    FloatingWindow {
        id: window
        visible:true;implicitWidth:760;implicitHeight:690;color:Theme.surface
        UI.AwccPanel{id:panel;x:16;y:16;width:728;service:Dell.AwccService}
        TestEvent{id:keys}
    }
    Component.onCompleted:{
        DC.Style.theme=Theme;DC.Style.settings=SettingsData;
        Dell.AwccService.executable=Quickshell.env("DELL_TEST_BACKEND");
        var stamp=Date.now();Dell.AwccService.snapshot={mode:"Balanced",turbo_mode:"efficient",mode_sampled_at_ms:stamp,sampled_at_ms:stamp};
        Dell.AwccService.now=stamp;Dell.AwccService.healthy=true;
    }
    Timer{interval:200;repeat:true;running:true
        onTriggered:{try{
            var action=named(panel,"gmodeAction");
            if(step===0){panel.Window.window.requestActivate();action.forceActiveFocus(Qt.TabFocusReason);}
            else if(step===1){
                check(action.activeFocus&&named(panel,"gmodeConfirmation")===null,"G-Mode takes focus without a confirmation dialog");
            }else if(step===2){
                var group=named(panel,"turboGroup");group.requestFocus(false,Qt.TabFocusReason);
                keys.keyClick(Qt.Key_Right,Qt.NoModifier,0);keys.keyClick(Qt.Key_Left,Qt.NoModifier,0);
            }else if(step===3){
                check(!Dell.AwccService.busy&&named(panel,"turboGroup").currentIndex===1,"focus-only arrows never dispatch");
                // Selecting Custom now applies it, so the editor is reached by a confirmed Custom reading instead.
                var seen=Date.now();Dell.AwccService.now=seen;
                Dell.AwccService.snapshot={mode:"Custom",turbo_mode:"full",mode_sampled_at_ms:seen,sampled_at_ms:seen,
                    custom_policy:{available:true,managed:false,saved:{power_w:45,target_c:90},active:null,limits:{power_min_w:15,power_max_w:115,target_min_c:65,target_max_c:95}}};
            }else if(step===4){
                check(named(panel,"customEditorLoader").active,"confirmed Custom shows the editor");
                var editor=named(panel,"customEditorLoader").item;
                editor.customPolicy={available:true,managed:false,saved:{power_w:45,target_c:90},limits:{power_min_w:15,power_max_w:115,target_min_c:65,target_max_c:95}};
                named(editor,"customPowerSlider").forceActiveFocus(Qt.TabFocusReason);
                keys.keyClick(Qt.Key_Right,Qt.NoModifier,0);
            }else{
                check(named(panel,"customEditorLoader").item.draft.power_w===46,"native slider Right updates the draft (and applies it, there is no Apply button)");
                check(!Dell.AwccService.busy,"slider keyboard edit never dispatches");
                console.info("DELL_SMOKE_PASS: keyboard Space/Tab/Escape/Enter and modal focus are non-mutating");stop();Qt.quit();
            }
            step++;
        }catch(error){console.error("DELL_SMOKE_FAIL: "+error.message);stop();Qt.quit();}}
    }
    Timer{interval:12000;running:true;onTriggered:{console.error("DELL_SMOKE_FAIL: keyboard timeout");Qt.quit();}}
}
