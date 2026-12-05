// Appearance only. Hardware validation, freshness and policy belong to Model/Runtime.
function choice(value, allowed, fallback) {
    return allowed.indexOf(value) >= 0 ? value : fallback;
}

function bounded(value, minimum, maximum, fallback) {
    return Math.round(Math.max(minimum, Math.min(maximum,
        typeof value === "number" && isFinite(value) ? value : fallback)));
}

// Every stored preference. Anything else found in a user's settings (older keys) is ignored.
var keys = ["deviceName", "showLogo", "accentRole", "mainReading", "temperatureUnit", "panelWidth", "densityMode", "typeEmphasis", "fanAnimation", "panelGraph",
    "showPowerLine", "showGpuUtilization", "showTccChip", "showBoardTemps", "showCpuDetails", "showIgpu", "fanPillIgpu", "showTurboControls", "showTurboChip", "showEyebrow",
    "barDisplay", "barModeExtra", "barPillTextSize", "showStatusBadge", "osdEnabled",
    "fanPillShowIcon", "fanPillShowLabel", "fanPillShowRpm", "fanPillShowUnit", "fanPillTemperature",
    "fanPillShowUsage", "fanPillTrend", "fanPillIcons", "fanPillTrendMetric", "fanPillMirrorCpu", "fanPillMirrorGpu",
    "fanPillMirrorStyle", "fanPillSeparator", "fanPillAccent", "fanPillAutoHide", "fanPillHideBelow",
    "desktopMainReading", "desktopShowTemperature", "desktopShowTrend", "desktopShowChip", "desktopFanAccent",
    "desktopBackgroundOpacity", "desktopClickAction", "powerProfileSync", "onBatteryMode", "onAcMode"];

// Display name typed by the user: printable characters only, trimmed, at most 32 characters.
function displayName(value) {
    if (typeof value !== "string") return "";
    return value.replace(/[\u0000-\u001f\u007f-\u009f\u200b-\u200f\u2028-\u202e\u2066-\u2069]/g, "").trim().slice(0, 32).trim();
}

// Panel title: the user's name for the machine, else the model the backend read from DMI, else a generic name.
function panelTitle(source, detectedModel) {
    var own = displayName((source || {}).deviceName);
    if (own) return own;
    var detected = typeof detectedModel === "string" ? detectedModel.replace(/[\u0000-\u001f\u007f-\u009f]/g, "").trim().slice(0, 48) : "";
    return detected || "This laptop";
}

function flag(value, fallback) {
    return typeof value === "boolean" ? value : fallback;
}

function options(source, hostCompact) {
    var s = source && typeof source === "object" ? source : {};
    var density = choice(s.densityMode, ["host", "comfortable", "compact"], "host");
    var accents = ["primary", "secondary", "tertiary"];
    var result = {
        deviceName: displayName(s.deviceName),
        densityMode: density,
        compact: density === "compact" || (density === "host" && !!hostCompact),
        panelWidth: bounded(s.panelWidth, 740, 960, 900),
        mainReading: choice(s.mainReading, ["temperature", "rpm"], "temperature"),
        panelGraph: choice(s.panelGraph, ["temperature", "rpm", "off"], "temperature"),
        typeEmphasis: choice(s.typeEmphasis, ["expressive", "restrained"], "expressive"),
        accentRole: choice(s.accentRole, accents, "primary"),
        temperatureUnit: choice(s.temperatureUnit, ["C", "F"], "C"),
        barDisplay: choice(s.barDisplay, ["icon_and_text", "icon_only", "text_only"], "icon_and_text"),
        barModeExtra: choice(s.barModeExtra, ["none", "watts", "turbo", "both"], "none"),
        barPillTextSize: bounded(s.barPillTextSize, 75, 150, 100),
        fanPillSeparator: choice(s.fanPillSeparator, ["dot", "boxes", "none"], "dot"),
        fanPillTrendMetric: choice(s.fanPillTrendMetric, ["temperature", "rpm"], "temperature"),
        fanPillMirrorStyle: choice(s.fanPillMirrorStyle, ["full", "icons", "order"], "full"),
        fanPillAccent: choice(s.fanPillAccent, accents, "primary"),
        fanPillAutoHide: choice(s.fanPillAutoHide, ["off", "idle", "cool"], "off"),
        fanPillHideBelow: bounded(s.fanPillHideBelow, 30, 80, 55),
        desktopMainReading: choice(s.desktopMainReading, ["rpm", "temperature"], "rpm"),
        desktopFanAccent: choice(s.desktopFanAccent, accents, "primary"),
        desktopBackgroundOpacity: bounded(s.desktopBackgroundOpacity, 0, 100, 80),
        desktopClickAction: choice(s.desktopClickAction, ["panel", "none"], "panel"),
        powerProfileSync: choice(s.powerProfileSync, ["off", "both", "from_profile", "to_profile"], "off"),
        onBatteryMode: choice(s.onBatteryMode, ["off", "battery", "quiet", "balanced"], "off"),
        onAcMode: choice(s.onAcMode, ["off", "quiet", "balanced", "performance"], "off"),
        fanPillMirrorCpu: flag(s.fanPillMirrorCpu, false),
        fanPillMirrorGpu: flag(s.fanPillMirrorGpu, true)
    };
    for (var off of ["fanPillShowUsage", "fanPillTrend", "fanPillIcons", "desktopShowChip"])
        result[off] = flag(s[off], false);
    for (var on of ["showLogo", "fanAnimation", "showPowerLine", "showGpuUtilization", "showTccChip", "showBoardTemps", "showCpuDetails", "showIgpu", "fanPillIgpu", "showTurboControls", "showTurboChip",
                    "showEyebrow", "showStatusBadge", "osdEnabled", "fanPillShowIcon", "fanPillShowLabel", "fanPillShowRpm",
                    "fanPillShowUnit", "fanPillTemperature", "desktopShowTemperature", "desktopShowTrend"])
        result[on] = flag(s[on], true);
    return result;
}

function numberLabel(value, precision) {
    if (typeof value !== "number" || !isFinite(value) || value < 0) return "–";
    return value.toFixed(bounded(precision, 0, 2, 0));
}

// Bar fan chip layout. Groups reverse when mirrored; numbers keep reading order while icons flip when mirrored.
function fanMirrored(source, device) {
    var o = options(source, false);
    return device === "gpu" ? o.fanPillMirrorGpu : o.fanPillMirrorCpu;
}

function fanMirrorOrder(source, device) {
    return fanMirrored(source, device) && options(source, false).fanPillMirrorStyle !== "icons";
}

function fanMirrorIcons(source, device) {
    return fanMirrored(source, device) && options(source, false).fanPillMirrorStyle !== "order";
}

function fanGroups(source, device) {
    var o = options(source, false);
    var mirrored = fanMirrored(source, device);
    var mirrorOrder = fanMirrorOrder(source, device);
    var mirrorIcons = fanMirrorIcons(source, device);
    var leadGroup = null;
    if (o.fanPillShowIcon && o.fanPillShowLabel) leadGroup = mirrored ? ["label", "rotor"] : ["rotor", "label"];
    else if (o.fanPillShowIcon) leadGroup = ["rotor"];
    else if (o.fanPillShowLabel) leadGroup = ["label"];

    var dataGroups = [];
    // With icons unmirrored the symbol leads ("gauge 1433"); mirrored puts the icon on the right ("1433 gauge").
    if (o.fanPillShowRpm) dataGroups.push(!o.fanPillShowUnit ? ["rpm"] : o.fanPillIcons ? (mirrorIcons ? ["rpm", "unit"] : ["unit", "rpm"]) : ["rpm", "unit"]);
    if (o.fanPillTemperature) dataGroups.push(["temp"]);
    if (o.fanPillShowUsage) dataGroups.push(["usage"]);
    if (o.fanPillTrend) dataGroups.push(["trend"]);

    if (mirrorOrder) dataGroups.reverse();
    var groups = mirrored
        ? dataGroups.concat(leadGroup ? [leadGroup] : [])
        : (leadGroup ? [leadGroup] : []).concat(dataGroups);
    if (groups.length === 0) groups.push(["rotor"]);
    return groups;
}

function fanTokens(source, device) {
    return [].concat.apply([], fanGroups(source, device));
}

// Groups interleaved with separator dots. A dot sits between two adjacent *data* groups only, so the
// name/icon pair is never cut off from its readings and every reading is separated the same way.
function fanLayout(source, device) {
    var o = options(source, false), groups = fanGroups(source, device), out = [];
    var isData = function(g) { return g.some(function(t) { return t === "rpm" || t === "unit" || t === "temp" || t === "usage" || t === "trend"; }); };
    groups.forEach(function(g, i) {
        if (i > 0 && o.fanPillSeparator === "dot" && isData(groups[i - 1]) && isData(g)) out.push({dot: true});
        out.push({tokens: g});
    });
    return out;
}

// "lead": dot before the temperature (temperature follows the RPM); "trail": after it; "none": no dot.
function fanDot(source, device) {
    var o = options(source, false);
    if (o.fanPillSeparator !== "dot" || !o.fanPillTemperature || !o.fanPillShowRpm) return "none";
    return fanMirrorOrder(source, device) ? "trail" : "lead";
}

// ---- Temperature unit -------------------------------------------------------------------------
function tempConvert(celsius, unit) {
    return unit === "F" ? celsius * 9 / 5 + 32 : celsius;
}

function tempUnitLabel(source) {
    return options(source, false).temperatureUnit === "F" ? "\u00b0F" : "\u00b0C";
}

// Rounded temperature in the chosen unit; withUnit appends the unit, otherwise only the degree sign.
function tempText(celsius, source, withUnit) {
    if (typeof celsius !== "number" || !isFinite(celsius) || celsius < 0) return "\u2013";
    var unit = options(source, false).temperatureUnit;
    return Math.round(tempConvert(celsius, unit)) + (withUnit ? "\u00b0" + unit : "\u00b0");
}

// Caption under the history line: how far back it goes and its range, e.g. "30 min · 52–71°".
function historyCaption(series, metric, now, source) {
    if (!series || !series.times.length) return "";
    var minutes = Math.max(1, Math.min(30, Math.round((now - series.times[0]) / 60000)));
    if (metric === "rpm" && series.max === 0) return minutes + " min \u00b7 stopped";
    var range = metric === "rpm" ? Math.round(series.min) + "\u2013" + Math.round(series.max) + " rpm"
        : tempText(series.min, source, false) + "\u2013" + tempText(series.max, source, false);
    return minutes + " min \u00b7 " + range;
}

// ---- Auto-hide --------------------------------------------------------------------------------
// Decides from real readings only. An unknown reading keeps the current state (a one-poll gap must not
// flap the bar); the pill itself reveals a hidden fan if readings stay unknown for too long.
// "cool" has a 3-degree hysteresis so a temperature hovering at the threshold does not flicker the bar.
function fanReadingKnown(source, rpm, celsius) {
    var o = options(source, false);
    if (o.fanPillAutoHide === "idle") return typeof rpm === "number" && isFinite(rpm) && rpm >= 0;
    if (o.fanPillAutoHide === "cool") return typeof celsius === "number" && isFinite(celsius) && celsius >= 0;
    return true;
}

function fanHidden(wasHidden, source, rpm, celsius) {
    var o = options(source, false);
    if (o.fanPillAutoHide === "off") return false;
    if (!fanReadingKnown(source, rpm, celsius)) return !!wasHidden;
    if (o.fanPillAutoHide === "idle") return rpm === 0;
    return wasHidden ? celsius < o.fanPillHideBelow + 3 : celsius < o.fanPillHideBelow;
}

// ---- Mode chip extras ---------------------------------------------------------------------------
function modeExtra(source, watts, turbo) {
    var o = options(source, false), parts = [];
    var turboName = {off: "Turbo off", efficient: "Efficient", full: "Full"}[turbo];
    if ((o.barModeExtra === "turbo" || o.barModeExtra === "both") && turboName) parts.push(turboName);
    if ((o.barModeExtra === "watts" || o.barModeExtra === "both") && typeof watts === "number" && isFinite(watts) && watts > 0)
        parts.push(Math.round(watts) + " W");
    return parts.join(" \u00b7 ");
}

// ---- Trend lines ----------------------------------------------------------------------------------
// Averages neighbours, scales to the box and returns [x, y] points; flat data sits mid-box.
// How many neighbours on each side a point is averaged with: none for a short history (a few points would
// average flat while the caption shows the real range), up to 3 once there are 18 or more.
function smoothRadius(n) {
    return Math.min(3, Math.floor(n / 6));
}

// The panel graph's fixed scale. Fan speed: 0 to the fan's top speed (0%–100%), so a stopped fan lies on the floor.
// Temperature: 30° to the temp wall, stretched to fit a reading outside that.
function graphScale(metric, values, maxRpm, wallC, source) {
    var real = (values || []).filter(function(v) { return typeof v === "number" && isFinite(v); });
    if (metric === "rpm") {
        var known = typeof maxRpm === "number" && maxRpm > 0;
        var top = known ? maxRpm : Math.max(6000, Math.max.apply(null, real.concat([0])));
        return {lo: 0, hi: top, loLabel: known ? "0%" : "0", hiLabel: known ? "100%" : String(Math.round(top))};
    }
    var wall = typeof wallC === "number" && wallC > 0 ? wallC : 90;
    var lo = Math.min(30, Math.floor(Math.min.apply(null, real.concat([30])))), hi = Math.max(wall, Math.ceil(Math.max.apply(null, real.concat([0]))));
    return {lo: lo, hi: hi, loLabel: tempText(lo, source, false), hiLabel: tempText(hi, source, false)};
}

// Panel header: what the laptop is doing right now. Unknown parts drop out instead of showing a placeholder.
function headerStatus(mode, cpuW, gpuW, battery) {
    var parts = [];
    if (mode) parts.push(mode);
    if (typeof cpuW === "number" && isFinite(cpuW)) parts.push(Math.round(cpuW + (typeof gpuW === "number" && isFinite(gpuW) ? gpuW : 0)) + " W");
    if (battery && battery.available) {
        var pct = battery.level > 0 ? Math.round(battery.level) + "%" : "";
        parts.push(battery.pluggedIn ? (battery.charging && pct ? "Charging " + pct : "Plugged in") : pct ? "Battery " + pct : "On battery");
    }
    return parts.join(" \u00b7 ");
}

// Without lo and hi the line fits its own range (at least minimumSpan tall); with them it uses that fixed scale.
function sparkPoints(values, width, height, padTop, padBottom, minimumSpan, lo, hi) {
    var raw = values || [], n = raw.length, v = [], r = smoothRadius(n);
    for (var i = 0; i < n; i++) {
        var sum = 0, count = 0;
        for (var j = Math.max(0, i - r); j <= Math.min(n - 1, i + r); j++) { sum += raw[j]; count++; }
        v.push(sum / count);
    }
    if (n === 0) return [];
    var fixed = typeof lo === "number" && typeof hi === "number" && hi > lo;
    var vlo = Math.min.apply(null, v), vhi = Math.max.apply(null, v);
    var span = fixed ? hi - lo : Math.max(vhi - vlo, minimumSpan || 8), base = fixed ? lo : (vhi + vlo) / 2 - span / 2;
    var top = padTop, bottom = height - padBottom, pts = [];
    for (var k = 0; k < n; k++)
        pts.push([k / Math.max(1, n - 1) * width, Math.max(top, Math.min(bottom, bottom - (v[k] - base) / span * (bottom - top)))]);
    return pts;
}

// Catmull-Rom curve through the points as an SVG path.
// History line on a shared scale: readings smoothed like sparkPoints (±3 samples), gaps dropped, x from time.
function historyPoints(series, width, height, lo, hi, t0, t1) {
    if (!series) return [];
    var pts = [], n = series.values.length;
    for (var i = 0; i < n; i++) {
        if (series.values[i] === null) continue;
        var sum = 0, count = 0, r = smoothRadius(n);
        for (var j = Math.max(0, i - r); j <= Math.min(n - 1, i + r); j++)
            if (series.values[j] !== null) { sum += series.values[j]; count++; }
        pts.push([(series.times[i] - t0) / Math.max(1, t1 - t0) * width, height - (sum / count - lo) / Math.max(1e-6, hi - lo) * height]);
    }
    return pts;
}

function sparkPath(points) {
    if (!points || points.length < 2) return "";
    var d = "M" + points[0][0].toFixed(1) + " " + points[0][1].toFixed(1);
    for (var i = 0; i < points.length - 1; i++) {
        var a = points[Math.max(0, i - 1)], b = points[i], c = points[i + 1], e = points[Math.min(points.length - 1, i + 2)];
        d += " C" + (b[0] + (c[0] - a[0]) / 6).toFixed(1) + " " + (b[1] + (c[1] - a[1]) / 6).toFixed(1)
            + " " + (c[0] - (e[0] - b[0]) / 6).toFixed(1) + " " + (c[1] - (e[1] - b[1]) / 6).toFixed(1)
            + " " + c[0].toFixed(1) + " " + c[1].toFixed(1);
    }
    return d;
}

function usageText(percent) {
    if (typeof percent !== "number" || !isFinite(percent) || percent < 0) return "\u2013";
    return Math.round(Math.min(100, percent)) + "%";
}


// A fan's speed as a share of its firmware maximum, 0–100; null when either reading is missing.
function fanPercent(rpm, maxRpm) {
    if (typeof rpm !== "number" || !isFinite(rpm) || rpm < 0 || typeof maxRpm !== "number" || !(maxRpm > 0)) return null;
    return Math.min(100, Math.round(rpm * 100 / maxRpm));
}

// Without the fan's firmware maximum, 6000 RPM stands in as the scale.
function rpmProgress(rpm, maxRpm) {
    if (typeof rpm !== "number" || !isFinite(rpm) || rpm <= 0) return 0;
    return Math.min(1, rpm / (typeof maxRpm === "number" && maxRpm > 0 ? maxRpm : 6000));
}

// ---- M3 Expressive shapes ------------------------------------------------------------------------
// Each mode and device sits on its own shape from the M3 Expressive set (DMaterialShape names).
var shapes = {
    "Battery Saver": "clover4", "Quiet": "puffy", "Balanced": "cookie6", "Performance": "softBurst",
    "Custom": "cookie9", "G-Mode": "burst",
    chip: "square", card: "pill", fan: "cookie12", thermo: "pill", bolt: "gem", vram: "slanted",
    gauge: "cookie4", asleep: "puffy"
};
function shapeFor(name) { return shapes[name] || "circle"; }

// Each thermal mode has its own colour: green, secondary, primary, orange, red. Many themes make
// primary and tertiary near twins, so the presets avoid tertiary (Custom has its own glyph).
// `theme` is the shell Theme, passed in so this stays plain JS.
var modeRoles = {"Battery Saver": "success", "Quiet": "secondary", "Balanced": "primary",
    "Performance": "warning", "Custom": "tertiary", "G-Mode": "error"};
function modeTone(mode, theme) { return theme[modeRoles[mode] || "primary"] || theme.primary; }  // older themes may lack success/warning
