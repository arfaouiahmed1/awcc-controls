import QtQuick
import QtQuick.Controls
import QtQuick.Window
import qs.Common
import qs.Services
import qs.DCommon.Common as DC
import qs.DCommon.Widgets
import "../Presentation.js" as Presentation
import "../CustomPolicy.js" as Policy
import "." as Local

FocusScope {
    id:root
    required property var service
    property var pluginService:null
    property var settings:({})
    property string screenName:""
    property bool paused:false
    property bool panelOpen:true
    signal settingsRequested()
    signal controlPanelRequested()
    // The tuning controls belong to the confirmed Custom mode; there is no separate open/closed state to go stale.
    readonly property bool customActive:identity?.mode==="Custom"
    onPanelOpenChanged: if (!panelOpen) { gmodeAfterCustom=false; editorLoader.item?.discard(); deck.resetHeight(); }
    onCustomActiveChanged: if (!customActive) { revealAnimation.stop(); Qt.callLater(viewport.returnToBounds); }
    readonly property var options:Presentation.options(settings,DC.Style.densityLevel<0)
    readonly property var identity:service?.displayIdentity??null
    readonly property string statusText:service?.error ? service.error : (service?.stale&&!service?.busy&&!service?.pending ? "Dell controller isn't responding" : "")
    // As tall as the screen allows, the way DMS's own popouts size themselves, so the panel never scrolls on a normal screen.
    readonly property int maxHeight:Math.max(480,(root.Window.window?.screen?.height??Screen.height)-Theme.barHeight-Theme.spacingXL*2)
    implicitHeight:Math.min(body.implicitHeight,maxHeight-PopoutMetrics.contentPadding*2)
    // The fan curve shrinks (130 to 90 px) before the panel scrolls; set imperatively, since it feeds body's height.
    property real curveHeight:130
    function fitCurve(){var room=maxHeight-PopoutMetrics.contentPadding*2,natural=body.implicitHeight-curveHeight+130;curveHeight=Math.max(90,Math.min(130,130-(natural-room)));}
    height:implicitHeight
    Accessible.role:Accessible.Pane
    Accessible.name:"AWCC Controls"

    function revealFocus(){
        var item=root.Window.window?.activeFocusItem;if(!item)return;
        var ancestor=item;while(ancestor&&ancestor!==body)ancestor=ancestor.parent;
        if(!ancestor)return;
        var bounds=item.mapToItem(body,0,0,item.width,item.height);
        if(bounds.y<viewport.contentY)viewport.contentY=bounds.y;
        else if(bounds.y+bounds.height>viewport.contentY+viewport.height)viewport.contentY=Math.min(viewport.contentHeight-viewport.height,bounds.y+bounds.height-viewport.height);
    }
    // Entering Custom grows the content below the profile grid: bring it into view only when the layout scrolls.
    function revealEditor(){
        var item=editorLoader.item;if(!item||!root.customActive)return;
        var headingTop=thermalHeading.mapToItem(body,0,0).y;
        var editorBottom=editorLoader.mapToItem(body,0,0).y+editorLoader.height+Theme.spacingS;
        var maxY=Math.max(0,viewport.contentHeight-viewport.height);
        var target=Math.max(0,Math.min(maxY,Math.min(headingTop,editorBottom-viewport.height)));
        if(editorBottom<=viewport.contentY+viewport.height&&headingTop>=viewport.contentY)return;
        if(DC.Style.reduceMotion){viewport.contentY=Math.max(viewport.contentY,target);return;}
        revealAnimation.stop();revealAnimation.to=Math.max(viewport.contentY,target);revealAnimation.restart();
    }
    NumberAnimation{id:revealAnimation;target:viewport;property:"contentY";duration:260;easing.type:Easing.OutCubic}
    // G-Mode is reachable from Custom through the verified path Custom -> Balanced -> G-Mode:
    // the backend only engages G-Mode from a normal profile, and leaving G-Mode returns to Balanced.
    property bool gmodeAfterCustom:false
    function requestGMode(){
        if(!(service?.canAct??false))return;
        if(service.identity?.mode==="G-Mode"){service.act("gmode",true);return;}
        if(identity?.mode==="Custom"){service.act("mode","balanced");gmodeAfterCustom=!!service.pending;return;}
        service.act("gmode",true);
    }
    function continueGMode(){
        if(!gmodeAfterCustom||(service?.pending??false))return;
        gmodeAfterCustom=false;
        if((service?.canAct??false)&&!service.error&&service.identity?.mode==="Balanced")service.act("gmode",true);
    }
    readonly property bool motionOk: panelOpen && (root.Window?.window?.visible !== false) && !paused
        && !DC.Style.reduceMotion && DC.Style.currentAnimationSpeed !== DC.Style.AnimationSpeed.None
    Keys.onPressed: event => {
        if (event.key === Qt.Key_R && event.modifiers === Qt.NoModifier && !(service?.pending ?? true)) {
            service.refresh();
            event.accepted = true;
        }
    }
    Connections{target:root.service;function onPendingChanged(){root.continueGMode();}}
    Connections{target:root.Window.window;function onActiveFocusItemChanged(){root.revealFocus();}}
    Flickable {
        id:viewport
        objectName:"panelViewport"
        anchors.fill:parent
        clip:true
        contentWidth:width
        contentHeight:body.implicitHeight
        boundsBehavior:Flickable.StopAtBounds
        // Flickable keeps its scroll offset when the content gets shorter (CPU tab to GPU tab), which shifts everything up and leaves a gap below.
        function clampScroll(){contentY=Math.max(0,Math.min(contentY,contentHeight-height));}
        onContentHeightChanged:clampScroll()
        onHeightChanged:clampScroll()
        flickableDirection:Flickable.VerticalFlick
        ScrollBar.vertical:ScrollBar{policy:ScrollBar.AsNeeded}
        Column {
            id:body
            width:viewport.width
            onImplicitHeightChanged:Qt.callLater(root.fitCurve)
            spacing:root.options.compact?Theme.spacingXS:Theme.spacingS
            // Title over a quiet status line on the left, two round icon buttons on the right; room below before the tabs.
            Item {
                id:header
                width:parent.width
                height:Math.max(titles.implicitHeight, 40) + Theme.spacingXS
                Local.AlienwareLogo {
                    id:brandLogo
                    objectName:"brandLogo"
                    visible:root.options.showLogo
                    anchors.left:parent.left
                    anchors.verticalCenter:titles.verticalCenter
                    size:Math.round(titles.implicitHeight*0.8)
                    color:Theme.surfaceText
                }
                Column {
                    id:titles
                    anchors.left:brandLogo.visible ? brandLogo.right : parent.left
                    anchors.leftMargin:brandLogo.visible ? Theme.spacingS : 0
                    anchors.right:headerActions.left
                    anchors.rightMargin:Theme.spacingS
                    y:0
                    StyledText {
                        id:brandTitle
                        objectName:"brandTitle"
                        width:parent.width
                        text:Presentation.panelTitle(root.settings, root.service?.snapshot?.device_model)
                        font.pixelSize:Theme.fontSizeLarge
                        font.weight:Font.Black
                        font.variableAxes:({wght:850,wdth:90})
                        elide:Text.ElideRight
                        wrapMode:Text.NoWrap
                    }
                    StyledText {
                        id:eyebrowText
                        objectName:"modelEyebrow"
                        width:parent.width
                        visible:root.options.showEyebrow
                        text:Presentation.headerStatus(root.identity?.mode??"",root.service?.metricNumber?.("cpu_power_w")??null,root.service?.metricNumber?.("gpu_power_w")??null,
                            {available:BatteryService.batteryAvailable,level:BatteryService.batteryLevel,pluggedIn:BatteryService.isPluggedIn,charging:BatteryService.isCharging})
                        font.features:({tnum:1})
                        font.pixelSize:Theme.fontSizeSmall
                        font.weight:Font.Medium
                        color:Theme.surfaceVariantText
                        elide:Text.ElideRight
                        wrapMode:Text.NoWrap
                    }
                }
                Row {
                    id:headerActions
                    anchors.right:parent.right
                    anchors.verticalCenter:titles.verticalCenter
                    spacing:Theme.spacingXS
                    DButton {objectName:"openControlPanel";anchors.verticalCenter:parent.verticalCenter;text:"Control Panel";variant:"tonal";buttonHeight:34;Accessible.name:"Open the Alienware Control Panel";onClicked:root.controlPanelRequested()}
                    DActionButton {objectName:"openSettings";iconName:"settings";buttonSize:38;iconSize:20;Accessible.name:"Settings";onClicked:root.settingsRequested()}
                }
            }
            Column {
                width:parent.width
                spacing:root.options.compact?Theme.spacingXS:Theme.spacingS
                Local.AwccThermalDeck {id:deck;objectName:"thermalDeck";width:parent.width;service:root.service;settings:root.settings;paused:root.paused
                    onGraphPicked: value => root.pluginService?.savePluginData?.("awccControls", "panelGraph", value)}
                Column {
                    width:parent.width
                    spacing:Theme.spacingXS
                    StyledText {id:thermalHeading;objectName:"thermalHeading";width:parent.width;text:"Thermal profile";font.pixelSize:Theme.fontSizeMedium;font.weight:Font.Bold}
                    Local.AwccProfileGroup {
                        id:presets
                        objectName:"presetGroup"
                        width:parent.width
                        readonly property var order:["Battery Saver","Quiet","Balanced","Performance","Custom"]
                        currentIndex:order.indexOf(root.identity?.mode)
                        model:[{text:"Battery Saver",mode:"Battery Saver",value:"battery"},{text:"Quiet",mode:"Quiet",value:"quiet"},{text:"Balanced",mode:"Balanced",value:"balanced"},{text:"Performance",mode:"Performance",value:"performance"},{text:"Custom",mode:"Custom",value:"custom"}]
                        // Custom needs CPU tuning; hiding the tile (not rebuilding the list) keeps the other tiles alive.
                        customShown:root.service?.tuningOn ?? false
                        // Presets stay usable in G-Mode: one click leaves it for that preset.
                        controlsEnabled:root.service?.canAct??false
                        customSelected:root.customActive
                        customEnabled:(root.service?.canAct??false)&&root.identity?.mode!=="G-Mode"&&!!root.service?.customPolicy?.available
                        gmodeSelected:root.identity?.mode==="G-Mode"
                        gmodeEnabled:root.service?.canAct??false
                        supportedModes:root.service?.snapshot?.supported_modes??null
                        onActivated:index=>{
                            if(model[index].value!=="custom")root.service.act("mode",model[index].value);
                            else if(!root.customActive)root.service.act("custom",Policy.draft(root.service.customPolicy.saved,root.service.customPolicy.limits));
                        }
                        onGmodeActivated:root.requestGMode()
                    }
                }
                Loader {
                    id:editorLoader
                    objectName:"customEditorLoader"
                    width:parent.width;active:root.customActive
                    // A Loader keeps its last item's height after unloading; hiding it drops the empty slot from the Column.
                    visible:active
                    opacity: active ? 1 : 0
                    Behavior on opacity { enabled: root.motionOk; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                    transform: Translate {
                        y: editorLoader.active ? 0 : -6
                        Behavior on y { enabled: root.motionOk; NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                    }
                    onLoaded:Qt.callLater(root.revealEditor)
                    sourceComponent:Component {
                        Local.AwccCustomControl {
                            service:root.service
                            curveHeight:root.curveHeight
                            collapsible:true
                            expanded:root.settings?.customExpanded === true
                            onExpandToggled:value=>root.pluginService?.savePluginData?.("awccControls","customExpanded",value)
                            onApplyRequested:policy=>root.service.act("custom",policy)
                        }
                    }
                }
                Column {
                    objectName:"startupWarning"
                    width:parent.width;spacing:Theme.spacingS
                    visible:!!root.service?.startupPolicy && ["verified","off"].indexOf(root.service.startupPolicy.state)<0
                    StyledText {width:parent.width;wrapMode:Text.WordWrap;color:Theme.error;text:"Startup CPU policy isn't verified."}
                    DButton {text:"Restore Balanced";variant:"tonal";enabled:root.service?.canAct??false;onClicked:root.service.act("mode","balanced")}
                }
                Column {
                    objectName:"turboSection"
                    width:parent.width
                    spacing:Theme.spacingXS
                    visible:root.options.showTurboControls && (root.service?.tuningOn ?? false) && !root.customActive  // Custom always runs turbo Full
                    Row {
                        width: parent.width
                        spacing: Theme.spacingS
                        StyledText {objectName:"turboHeading";width:Math.max(0,parent.width-turboState.implicitWidth-parent.spacing);text:"CPU turbo";font.pixelSize:Theme.fontSizeMedium;font.weight:Font.Bold}
                        StyledText {
                            id: turboState
                            objectName: "turboReadState"
                            visible: turbo.currentIndex < 0
                            text: visible ? (root.service?.busy ? "Reading…" : "Unknown policy") : ""
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.surfaceVariantText
                            anchors.verticalCenter: parent.verticalCenter
                            Accessible.name: "CPU turbo: " + text
                        }
                    }
                    Local.AwccTurboControl {
                        id:turbo
                        objectName:"turboGroup"
                        width:parent.width
                        service:root.service
                    }
                }
            }
            Item {
                objectName:"pendingBar"
                width:parent.width;height:visible?4:0
                visible:(root.service?.pending??false)
                opacity: visible ? 1 : 0
                Behavior on opacity { enabled: root.motionOk; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                clip:true
                Rectangle {
                    id:pendingFill
                    width:parent.width*0.28;height:4;radius:2;color:Theme.primary
                    SequentialAnimation on x {
                        running:parent.visible&&root.motionOk;loops:Animation.Infinite
                        NumberAnimation{from:-pendingFill.width;to:pendingFill.parent.width;duration:880;easing.type:Easing.InOutCubic}
                    }
                }
            }
            Row {
                objectName:"panelFooter"
                visible:root.statusText!==""
                width:parent.width;spacing:Theme.spacingS
                StyledText {
                    objectName:"panelStatus"
                    width:Math.max(0,parent.width-refresh.width-parent.spacing)
                    text:root.statusText
                    color:root.service?.error?Theme.error:Theme.surfaceVariantText
                    font.pixelSize:Theme.fontSizeSmall
                    wrapMode:Text.Wrap;maximumLineCount:3;elide:Text.ElideRight
                    Accessible.name:text
                    StateLayer{acceptedButtons:Qt.NoButton;cursorShape:Qt.ArrowCursor;stateColor:"transparent";enableRipple:false;Accessible.description:root.statusText}
                }
                DIconButton {id:refresh;objectName:"refreshStatus";iconName:"refresh";Accessible.name:"Refresh status";buttonSize:Math.max(44,Theme.buttonHeightXS);width:buttonSize;enabled:!(root.service?.pending??true);onClicked:root.service.refresh()}
            }
        }
    }
}
