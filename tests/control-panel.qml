import QtQuick
import Quickshell
import qs.Common
import qs.DCommon.Common as DC
import "./Dell" as Dell
import "./Dell/ui" as UI

// The Alienware Control Panel on fixture readings: every page loads, shows its parts, and is captured.
ShellRoot {
    id: root
    property int step: -1
    readonly property var pages: ["overview", "cpu", "gpu", "fans", "power", "health", "about"]
    readonly property var expect: ({overview: ["overviewHero", "overviewGauges", "overviewCharts", "laptopDrawn"],
        cpu: ["cpuModes", "cpuLive", "cpuTuning"], gpu: ["gpuIntegrated", "gpuDiscrete"], fans: ["fansLive", "fansCurve"],
        power: ["powerNow", "powerRules"], health: ["drive", "battery", "system"], about: ["aboutVersion", "aboutDeveloper", "aboutStack", "updateCheck", "rail_settings"]})
    function check(ok, message) { if (!ok) throw new Error(message); }
    function named(item, name) { if (item?.objectName === name) return item; for (var child of item?.children ?? []) { var found = named(child, name); if (found) return found; } return null; }
    function sample() {
        var stamp = Date.now(), history = [];
        for (var i = 0; i < 120; i++) {
            var t = stamp - (120 - i) * 12000;
            history.push({t: t, cpu_temp: 55 + 12 * Math.sin(i / 9), gpu_temp: 48 + 6 * Math.sin(i / 13), cpu_rpm: 1800 + 900 * Math.sin(i / 11), gpu_rpm: i > 80 ? 0 : 2200,
                          cpu_power_w: 14 + 10 * Math.abs(Math.sin(i / 7)), gpu_power_w: i > 80 ? null : 22, igpu_power_w: 1 + Math.abs(Math.sin(i / 5))});
        }
        var limits = {power_min_w: 15, power_max_w: 50, target_min_c: 65, target_max_c: 90};
        Dell.AwccService.snapshot = {mode: "Balanced", turbo_mode: "efficient", sampled_at_ms: stamp, mode_sampled_at_ms: stamp, device_model: "Dell G15 5520",
            tuning: {enabled: true}, tcc_target_c: 85, power_limit_w: 45, power_limit_short_w: 65, platform_power_w: 31.2, turbo_boost: true, cpu_power_w: 18.4, gpu_suspended: false, gpu_power_w: 22, gpu_vram_used_mb: 512,
            gpu_vram_total_mb: 4096, gpu_utilization_pct: 37, gpu_clock_mhz: 1530, dgpu_present: true, cpu_utilization_pct: 18, cpu_avg_mhz: 2100,
            ram_used_gb: 9.4, ram_total_gb: 16, igpu_present: true, igpu_load_pct: 6, igpu_clock_mhz: 950, igpu_power_w: 0.6,
            igpu_info: {name: "Intel Iris Xe Graphics (Alder Lake-P GT2)", driver: "i915", clock_min_mhz: 100, clock_max_mhz: 1300, clock_cap_mhz: 1300, requested_mhz: 917, sleep_pct: 86, throttle: ["Peak power limit"], engines: {"Render": 6, "Video": 0, "Video enhance": 0, "Copy": 1}},
            dgpu_info: {name: "NVIDIA GeForce RTX 3050 Laptop GPU", asleep: false, mem_clock_mhz: 5001, encoder_pct: 12, decoder_pct: 0, clock_max_mhz: 2100, power_limit_w: null, driver: "620.85.02", pstate: "P3"},
            custom_policy: {available: true, managed: false, limits: limits, saved: {power_w: 35, target_c: 80}, active: null},
            sensors: {sampled_at_ms: stamp, valid: {cpu_temp: true, gpu_temp: true, cpu_rpm: true, gpu_rpm: true, cpu_max_rpm: true, gpu_max_rpm: true,
                cpu_vr_temp: true, gpu_vr_temp: true, ambient_temp: true, vram_temp: true, battery_temp: true},
                cpu_temp: 64, gpu_temp: 52, cpu_rpm: 1800, gpu_rpm: 2400, cpu_max_rpm: 4000, gpu_max_rpm: 4300, cpu_vr_temp: 55, gpu_vr_temp: 49, ambient_temp: 42, vram_temp: 47, battery_temp: 29}};
        Dell.AwccService.history = history;
        Dell.AwccService.now = stamp; Dell.AwccService.healthy = true;
    }
    UI.ControlPanel {
        id: panel
        service: Dell.AwccService
        visible: true
        implicitWidth: 1180
        implicitHeight: 900
    }
    function advance() {
        step++;
        if (step >= pages.length) { console.info("DELL_SMOKE_PASS: Control Panel pages load and show their parts"); Qt.quit(); return; }
        panel.page = pages[step];
        sample();
        capture.start();
    }
    Timer {
        id: capture
        interval: 900
        onTriggered: {
            try {
                var page = root.pages[root.step];
                for (var name of root.expect[page]) check(named(panel.contentItem, name)?.visible, page + ": " + name + " is shown");
                check(named(panel.contentItem, "pageTitle").text.toLowerCase() === page, "title follows the rail: " + page);
                var dir = Quickshell.env("DELL_SHOT_DIR");
                if (!dir) { root.advance(); return; }
                check(named(panel.contentItem, "controlPanelRoot").grabToImage(result => {
                    try {
                        check(result.saveToFile(dir + "/cp-" + page + ".png"), "saved " + page);
                        // The whole scrollable page, for checking what sits below the fold.
                        check(named(panel.contentItem, "pageColumn").grabToImage(full => {
                            try { check(full.saveToFile(dir + "/cp-" + page + "-full.png"), "saved full " + page); root.advance(); }
                            catch (e) { console.error("DELL_SMOKE_FAIL: " + e.message); Qt.quit(); }
                        }), "capture full " + page);
                    } catch (e) { console.error("DELL_SMOKE_FAIL: " + e.message); Qt.quit(); }
                }), "capture " + page);
            } catch (e) { console.error("DELL_SMOKE_FAIL: " + e.message); Qt.quit(); }
        }
    }
    Component.onCompleted: {
        DC.Style.theme = Theme; DC.Style.settings = SettingsData;
        Dell.AwccService.executable = Quickshell.env("DELL_TEST_BACKEND"); Dell.AwccService.active = false;
        Qt.callLater(advance);
    }
    Timer { interval: 30000; running: true; onTriggered: { console.error("DELL_SMOKE_FAIL: Control Panel timeout"); Qt.quit(); } }
}
