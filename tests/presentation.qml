import QtQuick
import Quickshell
import qs.Common
import qs.DCommon.Common as DC
import "./Dell" as Dell
import "./Dell/ui" as Panel

ShellRoot {
    id: root
    property var view: null
    property int step: 0
    readonly property bool visual: Quickshell.env("DELL_TEST_VISUAL") === "1"
    function named(item, name) {
        if (item.objectName === name) return item;
        for (var child of item.children ?? []) {
            var result = named(child, name);
            if (result) return result;
        }
        return null;
    }
    function button(item, label) {
        if (item.Accessible.name === label && typeof item.click === "function") return item;
        for (var child of item.children ?? []) {
            var result = button(child, label);
            if (result) return result;
        }
        return null;
    }
    function settle(item) {
        for (var child of item.children ?? []) settle(child);
        if (typeof item.forceLayout === "function") item.forceLayout();
    }
    function check(condition, reason) {
        if (!condition) throw new Error(reason);
    }
    function snapshot(mode, turbo) {
        var stamp = Date.now();
        return {mode: mode, turbo_mode: turbo, mode_sampled_at_ms: stamp, sampled_at_ms: stamp,
            tcc_target_c: 85, cpu_power_w: 0, gpu_power_w: 8.5, gpu_vram_used_mb: 512, gpu_utilization_pct: 37,
            sensors: {sampled_at_ms: stamp, valid: {cpu_temp:true,gpu_temp:true,cpu_rpm:true,gpu_rpm:true}, cpu_temp:60,gpu_temp:50,cpu_rpm:0,gpu_rpm:1200}};
    }
    function setState(data, healthy, busy, pending, error) {
        Dell.AwccService.snapshot = data ? Object.assign({tuning: {enabled: true}}, data) : data;
        Dell.AwccService.healthy = healthy;
        Dell.AwccService.busy = busy;
        Dell.AwccService.pending = pending;
        Dell.AwccService.error = error;
        Dell.AwccService.now = Date.now();
        settle(view);
    }
    function contrast(a, b) {
        function luminance(c) {
            function linear(v) { return v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4); }
            return 0.2126 * linear(c.r) + 0.7152 * linear(c.g) + 0.0722 * linear(c.b);
        }
        var x = luminance(a), y = luminance(b);
        return (Math.max(x,y) + 0.05) / (Math.min(x,y) + 0.05);
    }
    function checkContrast() {
        var instrument = named(view,"thermalInstrument");
        check(contrast(instrument.contentColor,instrument.containerColor) >= 4.5,"instrument role-pair contrast: "+instrument.contentColor+" on "+instrument.containerColor+" ratio="+contrast(instrument.contentColor,instrument.containerColor));
        check(contrast(Theme.surfaceVariantText,named(view,"thermalDeck").color) >= 4.5,"metadata text contrast");
        check(contrast(Theme.onPrimary,Theme.primary) >= 4.5, "selected control contrast");
        check(contrast(Theme.onErrorContainer,Theme.errorContainer) >= 4.5, "G-Mode contrast");
    }
    function checkButtonBounds(control) {
        function visit(item) {
            if (!item.visible) return;
            if ("font" in item && typeof item.text === "string" && item.text.length > 0) {
                check(!item.truncated && item.implicitWidth <= item.width+0.5,"button label is fully readable: "+item.text+" implicit="+item.implicitWidth+" width="+item.width+" group="+control.width+" font="+item.font.pixelSize);
                var bounds = item.mapToItem(control,0,0,item.width,item.height);
                check(bounds.x >= -0.5 && bounds.x + bounds.width <= control.width + 0.5,
                    "button content crosses hit target: " + control.Accessible.name + " x=" + bounds.x + " width=" + bounds.width + " target=" + control.width);
            }
            for (var child of item.children ?? []) visit(child);
        }
        for (var child of control.children ?? []) visit(child);
    }
    FloatingWindow {
        id: window
        title: "AWCC Controls panel preview (inert fixture)"
        implicitWidth: 760
        implicitHeight: 710
        visible: root.visual
        color: Theme.surface
        Item {
            anchors.fill: parent
            anchors.margins: 16
            Rectangle {
                id: content
                width: root.view?.width ?? 728
                height: root.view?.height ?? 658
                color: Theme.surface
            }
        }
    }
    Component { id: panel; Panel.AwccPanel {} }
    Component.onCompleted: {
        // Mirror shell.qml's theme injection instead of using DCommon fallbacks.
        DC.Style.theme = Theme;
        Dell.AwccService.executable = Quickshell.env("DELL_TEST_BACKEND");
        view = panel.createObject(content, {width:728,service:Dell.AwccService});
    }
    Timer {
        interval: 160
        repeat: true
        running: true
        onTriggered: {
            try {
                if (step === 0) {
                    setState(null, false, true, false, "");
                    check(!named(view,"panelFooter").visible, "first read shows no status text");
                    check(named(view,"thermalDeck")!==null,"connected thermal deck replaces equal cards");
                    check(named(view,"presetGroup").currentIndex === -1, "first read selects nothing");
                    check(!button(view,"Full").enabled, "first read disables hardware actions");
                    check(!named(view,"turboHeading").visible, "turbo controls stay hidden until the first read says CPU tuning is on, never presented as Full");
                    
                    check(named(view,"instrumentValue").text === "–", "no fake temperature");
                    console.info("DELL_STATE_PASS: first read");
                } else if (step === 1) {
                    setState(snapshot("Balanced","efficient"),true,false,false,"");
                    check(named(view,"presetGroup").currentIndex === 2, "Balanced selection");
                    check(!named(view,"turboReadState").visible, "confirmed Efficient hides the reading hint");
                    check(named(view,"cpuSensor")!==null&&named(view,"gpuSensor")!==null,"both sensors remain available");
                    check(/^0 rpm( · 0%)? \/ processor fan$/.test(named(view,"instrumentSecondary").text), "zero fan reading");
                    check(named(view,"powerValue").text === "Package 0 W", "zero power reading");
                    named(view,"gpuSensor").click();check(named(view,"instrumentValue").text==="50","GPU selector uses measured GPU temperature");
                    named(view,"cpuSensor").click();
                    check(named(view,"gmodeAction").live&&named(view,"gmodeConfirmation")===null,"G-Mode is selectable directly, with no confirmation step");
                    Dell.AwccService.busy = true;
                    check(button(view,"Efficient").enabled, "background reads must not disable permitted controls");
                    check(button(view,"Full").enabled, "background reads keep unlocked Full enabled");
                    Dell.AwccService.busy = false;
                    for (var mode of ["Battery Saver", "Quiet", "Balanced", "Performance", "Custom", "G-Mode"]) {
                        setState(snapshot(mode,"off"),true,false,false,"");
                        check(button(view,"Full").enabled, "Full unlocked and enabled in " + mode);
                    }
                    setState(snapshot("Balanced","efficient"),true,false,false,"");
                    var viewport = named(view,"panelViewport");
                    console.info("DELL_NORMAL_GEOMETRY: viewport=" + viewport.height + " content=" + viewport.contentHeight);
                    check(viewport.contentWidth === view.width && viewport.contentHeight <= viewport.height && !named(view,"customEditorLoader").active, "normal panel fits without vertical scrolling and hides Custom editor outside Custom");
                    check(!named(view,"panelFooter").visible, "live panel shows no status footer");
                    console.info("DELL_STATE_PASS: fresh, zero values and geometry");
                } else if (step === 2) {
                    var stale = snapshot("Quiet","off");
                    stale.sampled_at_ms -= 20000;
                    stale.mode_sampled_at_ms -= 20000;
                    stale.sensors.sampled_at_ms -= 20000;
                    // Mutating the plain JS state object never notifies bindings, so force a healthy flip to flush `stale`.
                    Dell.AwccService.state.lastRead = Date.now() - 60000;
                    setState(stale,true,false,false,"");
                    Dell.AwccService.healthy = false;
                    Dell.AwccService.healthy = true;
                    step = 20; // after the loop's step++ the fixture lands in step 21
                } else if (step === 21) {
                    check(named(view,"presetGroup").currentIndex === -1, "stale identity selects nothing");
                    check(Dell.AwccService.telemetryStale, "stale reading retained across the refresh window");
                    check(named(view,"panelFooter").visible, "stale status visible");
                    check(!button(view,"Full").enabled, "stale status disables actions");
                    var telemetryOnly = snapshot("Quiet","off");
                    telemetryOnly.sampled_at_ms -= 10000;
                    telemetryOnly.sensors.sampled_at_ms -= 10000;
                    Dell.AwccService.state.lastRead = Date.now();
                    setState(telemetryOnly,true,false,false,"");
                    Dell.AwccService.healthy = false; // force stale re-evaluation with the fresh lastRead
                    Dell.AwccService.healthy = true;
                } else if (step === 22) {
                    check(Dell.AwccService.telemetryStale && !Dell.AwccService.stale, "telemetry-only staleness detected");
                    check(!named(view,"panelFooter").visible, "telemetry-only staleness shows no status footer");
                    console.info("DELL_STATE_PASS: stale");
                    step = 2; // after the loop's step++ the fixture lands in step 3
                } else if (step === 3) {
                    var invalid = snapshot("Custom",null);
                    invalid.sensors.valid.cpu_temp = false;
                    invalid.sensors.gpu_temp = "50";
                    invalid.cpu_power_w = -1;
                    setState(invalid,true,false,false,"");
                    check(named(view,"presetGroup").currentIndex === 4 && named(view,"turboGroup").currentIndex === -1, "Custom selects its own mode tile while unknown turbo selects nothing");
                    check(named(view,"instrumentValue").text === "–", "invalid CPU temperature shows unavailable");
                    named(view,"gpuSensor").click();check(named(view,"instrumentValue").text === "–", "invalid GPU temperature shows unavailable");named(view,"cpuSensor").click();
                    check(named(view,"powerValue").text === "Package Unavailable", "invalid power unavailable");
                    check(named(view,"cpuFanGroup") === null && named(view,"gpuFanGroup") === null, "fan boost controls are gone");
                    check(button(view,"Full").enabled, "Full is selectable in Custom");
                    console.info("DELL_STATE_PASS: Custom, invalid and unknown");
                } else if (step === 4) {
                    var future = snapshot("G-Mode","full");
                    future.sensors.sampled_at_ms += 10000;
                    setState(future,true,false,false,"");
                    check(button(view,"G-Mode") !== null && button(view,"G-Mode").selected, "G-Mode cell shows active and is the exit control");
                    check(named(view,"presetGroup").currentIndex === -1, "G-Mode is not a normal preset");
                    check(button(view,"Balanced").live && button(view,"Quiet").live, "presets stay usable in G-Mode, so one click leaves it");
                    check(named(view,"turboGroup").currentIndex === 2, "G-Mode confirmed turbo");
                    check(button(view,"Full").enabled, "confirmed G-Mode permits Full");
                    check(button(view,"Off").enabled && button(view,"Efficient").enabled, "G-Mode retains manual safe policies");
                    check(named(view,"instrumentValue").text === "–", "future sensor sample rejected");
                    console.info("DELL_STATE_PASS: G-Mode and future samples");
                } else if (step === 5) {
                    setState(snapshot("Quiet","off"),true,true,true,"");
                    
                    check(!named(view,"panelFooter").visible, "pending is shown by dimmed controls, not text");
                    check(!button(view,"Full").enabled && !button(view,"Refresh status").enabled, "pending disables actions and refresh");
                    console.info("DELL_STATE_PASS: pending");
                } else if (step === 6) {
                    var message = "Read-back failed. ".repeat(30);
                    setState(null,false,false,false,message);
                    check(named(view,"panelStatus").Accessible.name === message, "full error remains accessible");
                    check(named(view,"panelFooter").visible, "error status visible");
                    check(!button(view,"Full").enabled && button(view,"Refresh status").enabled, "error disables mutations but allows retry");
                    console.info("DELL_STATE_PASS: long error and retry");
                } else if (step === 7) {
                    setState(snapshot("Balanced","efficient"),true,false,false,"");
                    view.width = 340;
                    settle(view);
                    var battery = button(view,"Battery Saver");
                    var performance = button(view,"Performance");
                    var batteryPos = battery.mapToItem(view,0,0);
                    var performancePos = performance.mapToItem(view,0,0);
                    check(performancePos.y > batteryPos.y, "narrow presets must wrap to two rows");
                    check(battery.width >= 130, "narrow presets must keep readable targets");
                    check(view.height + PopoutMetrics.contentPadding * 2 <= 690, "narrow panel stays within the popout bound");
                    console.info("DELL_STATE_PASS: narrow layout");
                } else if (step === 8) {
                    view.width = 728;
                    Theme.fontScale = 1.5;
                    Theme.isLightMode = true;
                    settle(view);
                    check(view.height + PopoutMetrics.contentPadding * 2 <= 690, "large type preserves popout bound");
                    check(named(view,"panelViewport").contentWidth === view.width, "large type scrolls vertically rather than clipping horizontally");
                    console.info("DELL_STATE_PASS: light theme and large type");
                    for (var geometry of [{width:560,scale:1.5},{width:728,scale:2}]) {
                        view.width = geometry.width;
                        Theme.fontScale = geometry.scale;
                        settle(view);
                        for (var label of ["Battery Saver","Quiet","Balanced","Performance"])
                            checkButtonBounds(button(view,label));
                    }
                    console.info("DELL_STATE_PASS: preset descendant bounds at 560/1.5 and 728/2");
                } else if (step === 9) {
                    view.width = 728;
                    Theme.fontScale = 1.23;
                    Theme.isLightMode = false;
                    setState(snapshot("Balanced","efficient"),true,false,false,"");
                    console.info("DELL_CURRENT_GEOMETRY: viewport=" + view.height + " content=" + named(view,"panelViewport").contentHeight + " deck=" + named(view,"thermalDeck").height);
                    check(named(view,"panelViewport").contentWidth === view.width, "current desktop font scale keeps content bounded");
                    check(named(view,"panelViewport").contentHeight <= named(view,"panelViewport").height, "normal Balanced panel at 1.23x scale fits without scrolling");
                    var group = named(view,"turboGroup");
                    check(!group.arrowKeysSelect, "focus navigation must not mutate hardware");
                    group.requestFocus(false, Qt.TabFocusReason);
                    group.focusSegment(2);
                    check(!Dell.AwccService.busy && group.currentIndex === 1, "focus-only navigation preserves confirmed selection");
                    console.info("DELL_STATE_PASS: focus only, no mutation");
                } else if (step === 10 && root.visual) {
                    Theme.fontScale = Number(Quickshell.env("DELL_VISUAL_FONT_SCALE"));
                    view.forceActiveFocus();
                    settle(view);
                } else if (step === 11 && root.visual) {
                    if (!window.visible) {window.visible=true;return;}
                    checkContrast();
                    console.info("DELL_VISUAL_GEOMETRY: scale=" + Theme.fontScale + " viewport=" + view.height + " content=" + named(view,"panelViewport").contentHeight);
                    check(content.grabToImage(function(result) {
                        check(result.saveToFile(Quickshell.env("DELL_TEST_SCREENSHOT")), "screenshot save");
                        Theme.isLightMode = true;
                        root.step = 12;
                        captureTimer.start();
                    }), "screenshot request");
                    stop();
                } else {
                    console.info("DELL_SMOKE_PASS: state, geometry and focus fixture");
                    Qt.quit();
                }
                step++;
            } catch (error) {
                console.error("DELL_SMOKE_FAIL: " + error.message);
                stop();
                Qt.quit();
            }
        }
    }
    Timer {
        id: captureTimer
        interval: 400
        onTriggered: {
            if (!window.visible) {window.visible=true;restart();return;}
            try {
                root.settle(root.view);
                root.checkContrast();
                root.check(content.grabToImage(function(result) {
                        root.check(result.saveToFile(Quickshell.env("DELL_SHOT_DIR")+"/dell-qml-light.png"), "light screenshot save");
                        console.info("DELL_CONTRAST_PASS: dark and light roles, hero tint surfaces");
                        console.info("DELL_SMOKE_PASS: state, geometry, focus and visual fixture");
                        Qt.quit();
                    }), "light screenshot request");
            } catch (error) {
                console.error("DELL_SMOKE_FAIL: " + error.message);
                Qt.quit();
            }
        }
    }
}
