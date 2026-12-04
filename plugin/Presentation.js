// Appearance only. Hardware validation, freshness and policy belong to Model/Runtime.
function choice(value, allowed, fallback) {
    return allowed.indexOf(value) >= 0 ? value : fallback;
}

function bounded(value, minimum, maximum, fallback) {
    return Math.round(Math.max(minimum, Math.min(maximum,
        typeof value === "number" && isFinite(value) ? value : fallback)));
}

function options(source, hostCompact) {
    var s = source && typeof source === "object" ? source : {};
    var density = choice(s.densityMode, ["host", "comfortable", "compact"],
        choice(s.compactDensity, ["comfortable", "compact"], "host"));
    var result = {
        densityMode: density,
        compact: density === "compact" || (density === "host" && !!hostCompact),
        panelWidth: bounded(s.panelWidth, 740, 960, 900),
        mainReading: choice(s.mainReading, ["temperature", "rpm"], "temperature"),
        typeEmphasis: choice(s.typeEmphasis, ["expressive", "restrained"], "expressive"),
        motionMode: choice(s.motionMode, ["normal", "reduced"], "normal"),
        accentRole: choice(s.accentRole, ["primary", "secondary", "tertiary"], "primary"),
        barDisplay: choice(s.barDisplay, ["icon_and_text", "icon_only", "text_only"], "icon_and_text"),
        barPillTextSize: bounded(s.barPillTextSize, 75, 150, 100),
        fanPillSeparator: choice(s.fanPillSeparator, ["dot", "boxes", "none"], s.fanPillShowSeparator === false ? "none" : "dot"),
        temperatureUnit: choice(s.temperatureUnit, ["C", "F"], "C"),
        fanPillHeatTarget: choice(s.fanPillHeatTarget, ["both", "text", "icon"], "both"),
        fanPillAutoHide: choice(s.fanPillAutoHide, ["off", "idle", "cool"], "off"),
        fanPillHideBelow: bounded(s.fanPillHideBelow, 30, 80, 55),
        fanPillEffect: choice(s.fanPillEffect, ["off", "wind", "lava", "both", "fire", "fire_wind"], "both"),
        ambientMode: choice(s.ambientMode, ["reactive", "subtle"], "reactive"),
        alerts: choice(s.alerts, ["off", "pill", "both"], "both"),
        fanPillTrendMetric: choice(s.fanPillTrendMetric, ["temperature", "rpm"], "temperature"),
        barModeExtra: choice(s.barModeExtra, ["none", "watts", "turbo", "both"], "none"),
        fanPillMirrorCpu: typeof s.fanPillMirrorCpu === "boolean" ? s.fanPillMirrorCpu : false,
        fanPillMirrorGpu: typeof s.fanPillMirrorGpu === "boolean" ? s.fanPillMirrorGpu : true,
        fanPillMirrorStyle: choice(s.fanPillMirrorStyle, ["full", "icons", "order"], "full"),
        fanPillSpinDirection: choice(s.fanPillSpinDirection, ["opposite", "oppositeSwapped", "clockwise", "counterclockwise"], "opposite"),
        fanPillAccent: choice(s.fanPillAccent, ["primary", "secondary", "tertiary"], "primary"),
        desktopFanAccent: choice(s.desktopFanAccent, ["primary", "secondary", "tertiary"], "primary"),
        desktopMainReading: choice(s.desktopMainReading, ["rpm", "temperature"], "rpm"),
        desktopAmbient: choice(s.desktopAmbient, ["follow", "off", "wind", "lava", "both", "fire", "fire_wind"], "follow"),
        desktopClickAction: choice(s.desktopClickAction, ["panel", "none"], "panel"),
        desktopBackgroundOpacity: bounded(s.desktopBackgroundOpacity, 0, 100, 80),
        desktopMotionMode: choice(s.desktopMotionMode, ["follow", "normal", "reduced"], "follow")
    };
    result.fanPillIcons = s.fanPillIcons === true;
    result.fanPillHeat = s.fanPillHeat === true;
    result.fanPillSpeedColor = s.fanPillSpeedColor === true;
    result.fanPillTrend = s.fanPillTrend === true;
    result.fanPillShowUsage = s.fanPillShowUsage === true;
    result.desktopShowChip = s.desktopShowChip === true;
    for (var key of ["showTurboChip", "showTurboControls", "showTccChip", "showGpuUtilization", "showPowerLine",
                     "showEyebrow", "showStatusBadge", "panelAmbient",
                     "desktopShowTemperature", "desktopShowTrend", "desktopThermalTint",
                     "fanPillTemperature", "fanPillShowIcon", "fanPillShowLabel", "fanPillShowRpm", "fanPillShowUnit", "fanPillShowSeparator", "fanPillSpin", "osdEnabled"])
        result[key] = typeof s[key] === "boolean" ? s[key] : true;
    return result;
}

function numberLabel(value, precision) {
    if (typeof value !== "number" || !isFinite(value) || value < 0) return "–";
    return value.toFixed(bounded(precision, 0, 2, 0));
}

function desktopMotion(source, instanceOverride) {
    var p = options(source,false);
    return choice(instanceOverride,["normal","reduced"],
        p.desktopMotionMode === "follow" ? p.motionMode : p.desktopMotionMode);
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

// Rotation sign of a bar fan's rotor (positive is clockwise). "opposite" keeps CPU and GPU counter-rotating.
function fanSpinSign(source, device) {
    var o = options(source, false);
    if (!o.fanPillSpin) return 0;
    if (o.fanPillSpinDirection === "clockwise") return 1;
    if (o.fanPillSpinDirection === "counterclockwise") return -1;
    var split = device === "gpu" ? 1 : -1;
    return o.fanPillSpinDirection === "oppositeSwapped" ? -split : split;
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

// ---- Heat colour ------------------------------------------------------------------------------
// 0 normal, 1 warm (within 8 degrees of the wall), 2 hot (within 3). Unknown readings are never alarming.
function heatLevel(celsius, wallCelsius) {
    if (typeof celsius !== "number" || !isFinite(celsius) || celsius < 0) return 0;
    var wall = typeof wallCelsius === "number" && isFinite(wallCelsius) && wallCelsius > 0 ? wallCelsius : 85;
    if (celsius >= wall - 3) return 2;
    if (celsius >= wall - 8) return 1;
    return 0;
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
function sparkPoints(values, width, height, padTop, padBottom, minimumSpan) {
    var raw = values || [], n = raw.length, v = [];
    for (var i = 0; i < n; i++) {
        var sum = 0, count = 0;
        for (var j = Math.max(0, i - 3); j <= Math.min(n - 1, i + 3); j++) { sum += raw[j]; count++; }
        v.push(sum / count);
    }
    if (n === 0) return [];
    var lo = Math.min.apply(null, v), hi = Math.max.apply(null, v);
    var span = Math.max(hi - lo, minimumSpan || 8), base = (hi + lo) / 2 - span / 2;
    var top = padTop, bottom = height - padBottom, pts = [];
    for (var k = 0; k < n; k++) pts.push([k / Math.max(1, n - 1) * width, bottom - (v[k] - base) / span * (bottom - top)]);
    return pts;
}

// Catmull-Rom curve through the points as an SVG path.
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

// ---- Continuous colour factors (0 calm .. 1 alarming) ---------------------------------------------
function clamp01(x) { return x < 0 ? 0 : x > 1 ? 1 : x; }

function heatFactor(celsius, wallCelsius) {
    if (typeof celsius !== "number" || !isFinite(celsius) || celsius < 0) return 0;
    var wall = typeof wallCelsius === "number" && isFinite(wallCelsius) && wallCelsius > 0 ? wallCelsius : 85;
    return clamp01((celsius - (wall - 20)) / 17);
}

function speedFactor(rpm) {
    if (typeof rpm !== "number" || !isFinite(rpm) || rpm < 0) return 0;
    return clamp01((rpm - 2500) / 3000);
}

// Which factor drives a pill's colour: the larger of the enabled ones, so either warning can show.
function colorFactor(source, celsius, wallCelsius, rpm) {
    var o = options(source, false);
    var f = 0;
    if (o.fanPillHeat) f = Math.max(f, heatFactor(celsius, wallCelsius));
    if (o.fanPillSpeedColor) f = Math.max(f, speedFactor(rpm));
    return f;
}

// Strongest alarm signal regardless of which colour toggles are on; drives the lava and wind strength.
function signalFactor(celsius, wallCelsius, rpm) {
    return Math.max(heatFactor(celsius, wallCelsius), speedFactor(rpm));
}

function usageText(percent) {
    if (typeof percent !== "number" || !isFinite(percent) || percent < 0) return "\u2013";
    return Math.round(Math.min(100, percent)) + "%";
}

// ---- Thermal events ---------------------------------------------------------------------------------
// Turns a stream of readings into discrete, debounced events. Unknown readings never change state.
//   hot    within 3 degrees of the wall      (clears 10 below it, emitting "cooled")
//   limit  within 1 degree of the wall       (clears 4 below it)
//   fan    fan at 5200+ RPM                  (clears below 4200)
function newEventState() {
    var one = function() { return {hotN: 0, hot: false, limitN: 0, limit: false, fanN: 0, fan: false}; };
    return {cpu: one(), gpu: one()};
}

function thermalEvents(prev, readings, wallCelsius) {
    var wall = typeof wallCelsius === "number" && isFinite(wallCelsius) && wallCelsius > 0 ? wallCelsius : 85;
    var state = prev || newEventState(), events = [], next = {};
    ["cpu", "gpu"].forEach(function(device) {
        var d = Object.assign({}, state[device] || newEventState().cpu), r = (readings && readings[device]) || {};
        var temp = r.temp, rpm = r.rpm;
        var tempOk = typeof temp === "number" && isFinite(temp) && temp >= 0;
        var rpmOk = typeof rpm === "number" && isFinite(rpm) && rpm >= 0;
        if (tempOk) {
            d.hotN = temp >= wall - 3 ? d.hotN + 1 : 0;
            if (!d.hot && d.hotN >= 2) { d.hot = true; events.push({kind: "hot", device: device, temp: temp}); }
            d.limitN = temp >= wall - 1 ? d.limitN + 1 : 0;
            if (!d.limit && d.limitN >= 2) { d.limit = true; events.push({kind: "limit", device: device, temp: temp}); }
            if (d.limit && temp <= wall - 4) d.limit = false;
            if (d.hot && temp <= wall - 10) { d.hot = false; events.push({kind: "cooled", device: device, temp: temp}); }
        }
        if (rpmOk) {
            d.fanN = rpm >= 5200 ? d.fanN + 1 : 0;
            if (!d.fan && d.fanN >= 2) { d.fan = true; events.push({kind: "fan", device: device, rpm: rpm}); }
            if (d.fan && rpm < 4200) d.fan = false;
        }
        next[device] = d;
    });
    return {state: next, events: events};
}

function eventText(event, source) {
    var name = event.device === "gpu" ? "GPU" : "CPU";
    switch (event.kind) {
    case "hot": return name + " hot \u00b7 " + tempText(event.temp, source, true);
    case "limit": return name + " at its limit";
    case "cooled": return name + " cooled down";
    case "fan": return name + " fan maxed";
    }
    return "";
}

function eventGlyph(kind) { return kind === "cooled" ? "check" : kind === "fan" ? "gauge" : "flame"; }

// ---- Ambient effect use cases ------------------------------------------------------------------------
// Wind is for a fan that is really working (3500 RPM and up, full strength by 6000).
// Lava is for a chip nearing its wall (starts 12 degrees below it, full 3 below). Calm machines stay calm.
function windLevel(rpm) {
    if (typeof rpm !== "number" || !isFinite(rpm) || rpm < 0) return 0;
    return clamp01((rpm - 3500) / 2500);
}

function lavaLevel(celsius, wallCelsius) {
    if (typeof celsius !== "number" || !isFinite(celsius) || celsius < 0) return 0;
    var wall = typeof wallCelsius === "number" && isFinite(wallCelsius) && wallCelsius > 0 ? wallCelsius : 85;
    return clamp01((celsius - (wall - 12)) / 9);
}

// Optional "subtle" mode adds a gentle ambient presence during everyday spinning/warmth
// while ramping smoothly into full reactive strength under real load.
function effectiveWindLevel(source, rpm) {
    if (typeof rpm !== "number" || !isFinite(rpm) || rpm <= 0) return 0;
    var o = options(source, false);
    var reactive = windLevel(rpm);
    if (o.ambientMode !== "subtle") return reactive;
    if (rpm < 800) return 0;
    return Math.max(clamp01((rpm - 800) / 2700) * 0.34, reactive);
}

function effectiveLavaLevel(source, celsius, wallCelsius) {
    if (typeof celsius !== "number" || !isFinite(celsius) || celsius < 0) return 0;
    var o = options(source, false);
    var reactive = lavaLevel(celsius, wallCelsius);
    if (o.ambientMode !== "subtle") return reactive;
    var wall = typeof wallCelsius === "number" && isFinite(wallCelsius) && wallCelsius > 0 ? wallCelsius : 85;
    var gentle = clamp01((celsius - 48) / Math.max(12, wall - 56)) * 0.30;
    return Math.max(gentle, reactive);
}

function rpmProgress(rpm) {
    if (typeof rpm !== "number" || !isFinite(rpm) || rpm <= 0) return 0;
    return clamp01(rpm / 6000);
}

function resolvedDesktopEffect(source) {
    var o = options(source, false);
    return o.desktopAmbient === "follow" ? o.fanPillEffect : o.desktopAmbient;
}

function effectHasWind(effect) {
    return effect === "wind" || effect === "both" || effect === "fire_wind";
}

function effectHasLava(effect) {
    return effect === "lava" || effect === "both";
}

function effectHasFire(effect) {
    return effect === "fire" || effect === "fire_wind";
}
