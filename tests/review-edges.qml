import QtQuick
import Quickshell
import qs.Common
import qs.DCommon.Common as DC
import "./Dell" as Dell
import "./Dell/ui" as UI

ShellRoot {
    id:root
    property real authoritative:80
    property int saves:0
    readonly property string testCase:Quickshell.env("DELL_REVIEW_CASE")
    function check(ok,message){if(!ok)throw new Error(message);}
    function named(item,name){if(item?.objectName===name)return item;for(var child of item?.children??[]){var found=named(child,name);if(found)return found;}return null;}
    QtObject{id:readings;property int telemetrySubscribers:0;function sensorNumber(key){return key.indexOf("rpm")>=0?1200:52;}}
    FloatingWindow{visible:Quickshell.env("DELL_TEST_VISUAL")==="1";implicitWidth:760;implicitHeight:690
        UI.DellSettingRow{id:first;width:300;settingKey:"opacity";label:"Opacity A";kind:"slider";value:root.authoritative;onUserEdited:value=>{root.authoritative=value;root.saves++;}}
        UI.DellSettingRow{id:second;width:300;settingKey:"opacity";label:"Opacity B";kind:"slider";value:root.authoritative;onUserEdited:value=>{root.authoritative=value;root.saves++;}}
        Dell.DesktopFan{id:fan;widgetWidth:180;widgetHeight:100;controller:readings;instanceId:"fan";instanceData:({config:{sensor:"cpu"}})}
        UI.DellSettingsView{id:view;width:500;instanceId:"fan";settings:({motionMode:"reduced",desktopMotionMode:"normal"})}
    }
    Component.onCompleted:{DC.Style.theme=Theme;DC.Style.settings=SettingsData;if(testCase==="miniature"){Theme.fontFamily="Noto Sans";Theme.fontScale=2;}}
    Timer{interval:200;running:true;onTriggered:{try{
        if(testCase==="slider"){
            first.control.commit(40);second.control.commit(80);first.control.commit(40);
            check(authoritative===40&&saves===3,"A40 / B80 / A40 persists every changed authoritative value");
        }else if(testCase==="miniature"){
            var value=named(fan,"instrumentValue"),instrument=named(fan,"desktopInstrument");
            check(value.text==="1200"&&!value.truncated&&value.implicitWidth<=value.width+0.5,"minimum-width fallback RPM is fully readable at 200% text");
            check(fan.height>=instrument.implicitHeight&&fan.minHeight>=instrument.implicitHeight,"minimum geometry accommodates stacked enlarged text without a settings write");
        }else{
            check(view.desktopMotionOk,"instance without override follows desktop normal, not global reduced");
            view.settings={motionMode:"normal",desktopMotionMode:"reduced"};check(!view.desktopMotionOk,"inverse desktop pause reaches instance preview");
            view.instanceMotionMode="normal";check(view.desktopMotionOk,"explicit instance normal wins over desktop pause");
            view.instanceMotionMode="reduced";check(!view.desktopMotionOk,"explicit instance pause wins");
        }
        if(testCase==="miniature"&&Quickshell.env("DELL_TEST_VISUAL")==="1"){
            check(fan.grabToImage(result=>{check(result.saveToFile(Quickshell.env("DELL_SHOT_DIR")+"/minimum-fan-200-fallback.png"),"minimum fan screenshot");console.info("DELL_SMOKE_PASS: review regression miniature rendered");Qt.quit();}),"minimum fan capture");return;
        }
        console.info("DELL_SMOKE_PASS: review regression "+testCase);Qt.quit();
    }catch(error){console.error("DELL_SMOKE_FAIL: "+error.message);Qt.quit();}}}
}
