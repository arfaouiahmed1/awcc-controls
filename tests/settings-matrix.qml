import QtQuick
import Quickshell
import qs.Common
import qs.DCommon.Common as DC
import "./Dell" as Dell
import "./Dell/ui" as UI

ShellRoot {
    id:root
    property var data:({})
    property int saves:0
    property int step:0
    property int settledSaves:0
    readonly property var categories:["panel","desktop","bar","motion"]
    function check(ok,message){if(!ok)throw new Error(message);}
    function setting(item,key){if(item?.settingKey===key)return item;for(var child of item?.children??[]){var found=setting(child,key);if(found)return found;}return null;}
    function button(item,label){if(item?.Accessible.name===label&&typeof item.click==="function")return item;for(var child of item?.children??[]){var found=button(child,label);if(found)return found;}return null;}
    function edited(row,control,value,activate){
        var old=row.value,before=saves;activate();
        check(row.value===value,"native field applies: "+row.settingKey+"="+value);
        check(saves-before<2&&(old===value||saves===before+1),"one explicit activation produces at most one write: "+row.settingKey);
    }
    FloatingWindow {
        visible:false;implicitWidth:760;implicitHeight:690
        UI.DellSettingsView {
            id:view;width:728;settings:root.data;service:Dell.DellService
            onSettingEdited:(key,value)=>{var update={};update[key]=value;root.data=Object.assign({},root.data,update);root.saves++;}
        }
    }
    Component.onCompleted:{DC.Style.theme=Theme;DC.Style.settings=SettingsData;Dell.DellService.executable=Quickshell.env("DELL_TEST_BACKEND");}
    Timer{interval:160;repeat:true;running:true
        onTriggered:{try{
            check(saves===settledSaves,"category construction has zero unsolicited writes");
            for(var field of view.fields){
                var row=setting(view,field.key),control=row.control;
                check(row.description.length>0&&row.label.length>0,"every field has a label and explanation: "+field.key);
                if(field.kind==="select"){
                    for(var i=0;i<field.choices.length;i++)edited(row,control,field.choices[i].value,()=>{control.selectedIndex=i;control.selectCurrent();});
                }else if(field.kind==="slider"){
                    for(var value of [field.minimum,field.maximum])edited(row,control,value,()=>control.commit(value));
                }else edited(row,control,!control.checked,()=>control.handleClick());
                console.info("DELL_SETTING_ACTIVATED: "+field.key);
            }
            settledSaves=saves;
            if(step===categories.length-1){
                var selection=button(view,"Preview selection");check(selection!==null,"motion preview is actionable");selection.click();
                check(selection.checked&&saves===settledSaves,"motion sample changes selection, not settings or hardware");
                console.info("DELL_SMOKE_PASS: every global appearance control and motion preview activated");stop();Qt.quit();return;
            }
            view.category=categories[++step];
        }catch(error){console.error("DELL_SMOKE_FAIL: "+error.message);stop();Qt.quit();}}
    }
    Timer{interval:12000;running:true;onTriggered:{console.error("DELL_SMOKE_FAIL: settings matrix timeout");Qt.quit();}}
}
