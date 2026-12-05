import QtQuick
import Quickshell
import qs.Common
import qs.DCommon.Common as DC
import "./Dell" as Dell

ShellRoot {
    id: root
    property var deck: null
    property int step: 0
    property real reserved: 0
    property real pausedPhase: 0
    property string originalFamily: ""
    property string originalStyle: ""
    readonly property bool visual: Quickshell.env("DELL_TEST_VISUAL") === "1"
    function check(ok, text) { if (!ok) throw new Error(text); }
    function named(item, name) {
        if (item?.objectName === name) return item;
        for (var child of item?.children ?? []) { var found = named(child,name); if (found) return found; }
        return null;
    }
    function sample(cpuTemp, gpuRpm, asleep) {
        var now=Date.now();
        Dell.AwccService.snapshot={sampled_at_ms:now,mode_sampled_at_ms:now,mode:"Balanced",turbo_mode:"efficient",tcc_target_c:85,cpu_power_w:0,
            gpu_power_w:asleep?null:18,dgpu_present:true,igpu_present:true,igpu_load_pct:12,igpu_clock_mhz:933,igpu_power_w:0.4,gpu_clock_mhz:asleep?null:1500,gpu_vram_used_mb:asleep?null:512,gpu_utilization_pct:asleep?null:0,gpu_suspended:!!asleep,
            sensors:{sampled_at_ms:now,valid:{cpu_temp:true,gpu_temp:true,cpu_rpm:true,gpu_rpm:true,gpu_max_rpm:true,gpu_vr_temp:true,vram_temp:true},cpu_temp:cpuTemp,gpu_temp:52,cpu_rpm:0,gpu_rpm:gpuRpm,gpu_max_rpm:4800,gpu_vr_temp:47,vram_temp:45}};
        Dell.AwccService.now=now;Dell.AwccService.healthy=true;
    }
    function settle(item) { for(var child of item?.children ?? [])settle(child);if(typeof item?.forceLayout === "function")item.forceLayout(); }
    FloatingWindow { id: window; visible: root.visual; implicitWidth: 760; implicitHeight: 850; color: Theme.surface
        Item { id: content; anchors.fill: parent; anchors.margins:16 }
    }
    Component.onCompleted: {
        DC.Style.theme=Theme;DC.Style.settings=SettingsData;originalFamily=Theme.fontFamily;originalStyle=SettingsData.interfaceStyle;
        Dell.AwccService.executable=Quickshell.env("DELL_TEST_BACKEND");sample(60,1200);
        var component=Qt.createComponent("./Dell/ui/AwccThermalDeck.qml");
        if(component.status!==Component.Ready){console.error("DELL_SMOKE_FAIL: thermal deck is not implemented: "+component.errorString());Qt.quit();return;}
        deck=component.createObject(content,{width:728,service:Dell.AwccService});
    }
    Timer { interval:150;repeat:true;running:root.deck!==null
        onTriggered: {
            try {
                var value=named(deck,"instrumentValue"),heading=named(deck,"instrumentHeading"),dial=named(deck,"instrumentDial");
                if(step===0){
                    check(value.text==="60","temperature comes from measured CPU data");check(/^0 rpm( · 0%)? \/ processor fan$/.test(named(deck,"instrumentSecondary").text),"real zero RPM reads as 0 rpm: "+named(deck,"instrumentSecondary").text);
                    check(named(deck,"cpuSensor").Accessible.name.indexOf("CPU")>=0&&named(deck,"gpuSensor").Accessible.name.indexOf("GPU")>=0,"both sensor choices named");
                    check(value.font.features.tnum===1,"readout uses tabular digits");check(heading.font.weight>=800&&value.font.weight<=350,"heavy heading contrasts light readout");
                    check(value.width < value.implicitWidth*2,"reserved three-digit field must not leave an oversized unit gap");
                    var originalSettings=deck.settings;deck.settings={temperatureUnit:"F"};
                    check(value.text==="140"&&named(deck,"instrumentUnit").text==="\u00b0F","Fahrenheit converts the big reading: "+value.text);
                    check(named(deck,"cpuSensor").children.some(function(c){return c.text==="140\u00b0";}),"tab summary follows the unit");
                    deck.settings=originalSettings;
                    check(value.text==="60"&&named(deck,"instrumentUnit").text==="\u00b0C","unit returns to Celsius");
                    reserved=value.width;sample(111,1200);
                }else if(step===1){
                    check(value.width>=reserved,"a third digit may grow the field but never shrinks it");
                    named(deck,"gpuSensor").click();
                    check(deck.selectedSensor==="gpu"&&value.text==="52","sensor selection switches measured value");
                    check(named(deck,"sensorSelection").x > 0, "spatial selection pill advances toward GPU");
                    sample(62,2400);
                }else if(step===2){
                    check(deck.selectedSensor==="gpu"&&named(deck,"instrumentSecondary").text.indexOf("2,400 rpm")>=0,"telemetry refresh preserves selected sensor");
                    check(named(deck,"instrumentSecondary").text.indexOf("2,400 rpm · 50%")>=0,"fan share uses the firmware maximum: "+named(deck,"instrumentSecondary").text);
                    check(named(deck,"gpu_vr_temp").visible&&named(deck,"gpu_vr_temp").text==="GPU VRM 47°C"&&named(deck,"vram_temp").text==="VRAM temp 45°C","GPU board temperatures shown");
                    named(deck,"cpuSensor").click();
                    check(!named(deck,"cpu_vr_temp").visible&&named(deck,"ambient_temp")===null&&named(deck,"battery_temp")===null,"a board sensor the laptop lacks has no card; ambient and battery live in the Control Panel, not the CPU tab");
                    named(deck,"gpuSensor").click();
                    deck.settings={mainReading:"rpm",typeEmphasis:"restrained",accentRole:"secondary",fanAnimation:false};
                }else if(step===3){
                    check(value.text==="2400"&&named(deck,"instrumentUnit").text==="rpm","RPM-first preference keeps measured value and unit");
                    check(deck.histories.cpu.length>0,"changing the big reading keeps the temperature graph (the Graph setting decides it)");
                    check(named(deck,"instrumentSecondary").text.indexOf("52")>=0,"RPM-first retains temperature");
                    check(heading.font.weight<800,"restrained emphasis changes type weight");
                    check(!dial.animating,"the Spinning fan toggle stops the panel fan");pausedPhase=dial.phase;
                    sample(62,null);
                }else if(step===4){
                    check(value.text==="–","missing RPM never becomes zero");check(dial.phase===pausedPhase,"paused rotor pose remains stable");
                    deck.settings={};
                    for(var geometry of [{width:320,scale:1},{width:340,scale:2},{width:560,scale:1.5},{width:728,scale:2}]){
                        deck.width=geometry.width;Theme.fontScale=geometry.scale;settle(deck);
                        for(var control of [named(deck,"cpuSensor"),named(deck,"gpuSensor")]){
                            var b=control.mapToItem(deck,0,0,control.width,control.height);
                            check(b.x>=-1&&b.x+b.width<=deck.width+1,"sensor target stays within deck: "+[geometry.width,geometry.scale,b.x,b.width,deck.width]);
                        }
                    }
                    deck.width=728;Theme.fontScale=1;sample(64,2400);
                }else if(step===5){
                    if(heading.font.family.indexOf("Google Sans Flex")>=0){
                        var a=Qt.createQmlObject('import QtQuick; FontMetrics {}',root),b=Qt.createQmlObject('import QtQuick; FontMetrics {}',root);
                        a.font=heading.font;b.font=heading.font;
                        a.font.variableAxes={wght:900,wdth:80};b.font.variableAxes={wght:900,wdth:120};
                        check(b.advanceWidth("CPU")>a.advanceWidth("CPU")+1,"Google Sans Flex width axis reaches actual QML font");a.destroy();b.destroy();
                    }
                    Dell.AwccService.healthy=false;Theme.fontFamily="Noto Sans";SettingsData.interfaceStyle="classic";
                }else if(step===6){
                    check(value.text==="–","failed reads hide untrusted telemetry");
                    check(heading.font.family==="Noto Sans"&&value.implicitWidth>0,"fallback font remains readable");
                    var selection=named(deck,"sensorSelection");check(selection&&selection.topLeftRadius===selection.bottomLeftRadius,"Classic uses one selected-control corner shape");
                    sample(64,2400);SettingsData.reduceMotion=true;check(!dial.animating,"host reduced motion overrides local normal motion");
                    Theme.isLightMode=true;deck.visible=false;
                }else if(step===7){
                    check(!dial.animating,"hidden deck stops fan animation");Theme.fontFamily=originalFamily;SettingsData.interfaceStyle=originalStyle;SettingsData.reduceMotion=false;deck.visible=true;
                    check(value.width < value.implicitWidth*2,"loaded font keeps the reserved field close to the displayed digits");
                    deck.settings={};deck.selectedSensor="gpu";sample(64,2400);window.visible=true;
                }else if(step===8){
                    check(dial.animating,"a visible panel animates the measured rotor");window.visible=false;
                }else if(step===9){
                    check(!dial.animating,"a hidden panel stops the rotor animation");window.visible=root.visual;
                    sample(64,0,true);settle(deck);
                    check(Dell.AwccService.gpuAsleep,"runtime reports the sleeping dGPU");
                    check(named(deck,"instrumentHeading").text==="iGPU"&&named(deck,"instrumentValue").text==="12"&&!named(deck,"instrumentAsleep").visible,"iGPU picked: the big reading is the iGPU's load, not the sleeping dGPU");
                    check(named(deck,"instrumentSecondary").text==="933 MHz · 0.4 W · fan 0 rpm","the iGPU line is clock, power and the board fan: "+named(deck,"instrumentSecondary").text);
                    check(!named(deck,"instrumentAsleepBadge").visible&&!dial.animating,"no moon on the iGPU reading; the stopped fan stays still");
                    for(var r=0;r<3;r++)deck.record("gpu");
                    check(named(deck,"thermalInstrument").trend.length>=3&&named(deck,"instrumentTrend").visible,"iGPU picked: the graph still shows while the dGPU sleeps ("+named(deck,"thermalInstrument").trend.length+" points)");
                    deck.gpuPick="d";
                    check(named(deck,"instrumentAsleep").visible&&named(deck,"instrumentAsleep").text==="dGPU asleep"&&!named(deck,"instrumentValue").visible,"dGPU picked: the headline says dGPU asleep instead of a number");
                    check(named(deck,"instrumentSecondary").text==="Board 52 °C · fan 0 rpm"&&named(deck,"instrumentAsleepBadge").visible,"remaining readings are labelled as board and fan, with the moon: "+named(deck,"instrumentSecondary").text);
                    deck.gpuPick="";
                    check(!named(deck,"usageValue").visible&&!named(deck,"powerValue").visible,"a sleeping dGPU has no load or power cards; the hero says it sleeps");
                    check(named(deck,"gpuSensor").children.some(function(c){return c.text==="Asleep · iGPU 12%";}),"the GPU tab says Asleep, with the iGPU load beside it");
                    check(named(deck,"igpuLoad").visible&&named(deck,"igpuLoad").value==="12%"&&named(deck,"igpuClock").value==="933 MHz"&&named(deck,"igpuPower").value==="0.4 W","iGPU row keeps working while the dGPU sleeps");
                    check(!named(named(deck,"igpuLoad"),"statBadge").visible,"card labels say iGPU, no letter badge");
function shownCards(){return named(deck,"deckCards").children.filter(function(c){return c.visible;});}
                    check(deck.gpuView==="i"&&named(deck,"gpuSwitch").visible&&!named(deck,"turboChip").visible,"asleep: the GPU tab opens on the iGPU, and the switch replaces the turbo chip");
                    check(shownCards().length===3&&!named(deck,"vramValue").visible,"iGPU view shows only the iGPU cards");
                    deck.gpuPick="d";
                    var shown=shownCards(),xs={};shown.forEach(function(c){xs[Math.round(c.x)]=true;});
                    check(shown.length===2&&!named(deck,"igpuLoad").visible&&!named(deck,"vramValue").visible,"sleeping dGPU view: only the two board sensors that still read");
                    check(shown.every(function(c){return Math.abs(c.width-shown[0].width)<0.5;}),"dGPU cards share one column width");
                    deck.gpuPick="";
                    deck.settings={panelGraph:"off"};settle(deck);
                    var hero=named(deck,"thermalInstrument");
                    check(deck.sideBySide&&named(deck,"deckCards").x===0&&hero.x>0&&Math.abs(hero.width-named(deck,"deckCards").width)<1,"graph off on the GPU tab: the reading sits right, under its tab, and as wide as the cards");
                    check(named(deck,"graphSwitch").visible,"graph off: the switch to turn it back on stays visible");
                    deck.selectedSensor="cpu";settle(deck);
                    check(named(deck,"deckCards").x>0&&hero.x===0,"on the CPU tab the reading sits left, under its tab");
                    deck.selectedSensor="gpu";settle(deck);
                    deck.settings={};settle(deck);
                    check(Math.abs(hero.height-hero.implicitHeight)<1,"graph back on: the reading drops back to its own height, not the stretched side-by-side one ("+hero.height+" vs "+hero.implicitHeight+")");
                    deck.selectedSensor="cpu";
                    check(!named(deck,"instrumentAsleep").visible&&named(deck,"instrumentValue").text==="64","the CPU view is unaffected by GPU sleep");
                    deck.selectedSensor="gpu";sample(64,2400);settle(deck);
                    check(!named(deck,"instrumentAsleep").visible&&named(deck,"instrumentValue").visible,"waking restores the GPU reading");
                    deck.settings={panelGraph:"off"};settle(deck);
                    check(deck.histories.cpu.length===0&&!named(deck,"instrumentTrend").visible,"Graph: Off hides the line and keeps no history");
                    deck.settings={panelGraph:"rpm"};deck.selectedSensor="gpu";
                    for(var k=0;k<3;k++)deck.record("gpu");
                    check(deck.histories.gpu.length===3&&deck.histories.gpu[2]===2400&&named(deck,"thermalInstrument").trendMetric==="rpm","Graph: Fan speed records RPM even with temperature as the big reading");
                    deck.settings={};
                    if(visual){
                        console.info("DELL_TYPE_GEOMETRY: "+JSON.stringify({width:value.width,implicit:value.implicitWidth,size:value.font.pixelSize,style:value.font.styleName,axes:value.font.variableAxes}));
                        check(content.grabToImage(result=>{check(result.saveToFile(Quickshell.env("DELL_SHOT_DIR")+"/dell-deck-native-light.png"),"native screenshot save");console.info("DELL_SMOKE_PASS: connected deck, true readings, stable type, motion and geometry");Qt.quit();}),"native screenshot request");stop();return;
                    }
                    console.info("DELL_SMOKE_PASS: connected deck, true readings, stable type, motion and geometry");stop();Qt.quit();
                }
                step++;
            }catch(error){console.error("DELL_SMOKE_FAIL: "+error.message);stop();Qt.quit();}
        }
    }
    Timer {interval:16000;running:true;onTriggered:{console.error("DELL_SMOKE_FAIL: deck timeout");Qt.quit();}}
}
