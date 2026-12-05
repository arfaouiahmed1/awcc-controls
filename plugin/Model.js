// Pure validation shared by the panel and inert tests. No hardware access here.
function fresh(stamp, now, maximumAge) {
    return typeof stamp === "number" && isFinite(stamp) && stamp > 0 && stamp <= now && now - stamp <= maximumAge;
}

function sensor(data, key, now) {
    if (!data || !fresh(data.sampled_at_ms, now, 5000) || !data.valid || data.valid[key] !== true)
        return null;
    var value = data[key];
    if (typeof value !== "number" || !isFinite(value)) return null;
    if (key.indexOf("temp") >= 0) return value >= 1 && value <= 115 ? value : null;
    return value >= 0 ? value : null;
}

function identity(data, now) {
    if (!data || !fresh(data.mode_sampled_at_ms, now, 15000) ||
            ["Battery Saver", "Quiet", "Balanced", "Performance", "G-Mode", "Custom"].indexOf(data.mode) < 0)
        return null;
    return {mode: data.mode, turbo: ["off", "efficient", "full"].indexOf(data.turbo_mode) >= 0 ? data.turbo_mode : null};
}

function metric(data, key, now) {
    if (!data || !fresh(data.sampled_at_ms, now, 5000)) return null;
    var value = data[key];
    if (key === "gpu_utilization_pct" && value > 100) return null;
    return typeof value === "number" && isFinite(value) && value >= 0 ? value : null;
}

// The dGPU is asleep (runtime-suspended) only on a fresh sample that says so; stale or missing data is unknown.
function gpuAsleep(data, now) {
    return !!data && fresh(data.sampled_at_ms, now, 5000) && data.gpu_suspended === true;
}

// Rolling 30-minute history of fan and temperature readings, at most one sample per 10 s.
// Returns the same list when nothing is added, so bindings don't fire on every poll.
var HISTORY_MS = 30 * 60 * 1000, HISTORY_STEP_MS = 10000;
function appendHistory(list, sample, now) {
    var keys = ["cpu_temp", "gpu_temp", "cpu_rpm", "gpu_rpm", "cpu_power_w", "gpu_power_w", "igpu_power_w"];
    if (!sample || !keys.some(function(k) { return typeof sample[k] === "number"; })) return list;
    var last = list.length ? list[list.length - 1] : null;
    if (last && now - last.t < HISTORY_STEP_MS) return list;
    var entry = {t: now};
    for (var k of keys) entry[k] = typeof sample[k] === "number" ? sample[k] : null;
    return list.filter(function(s) { return now - s.t <= HISTORY_MS; }).concat([entry]);
}
// One series from the history, nulls kept (gaps), plus its range; null when it has fewer than 2 readings.
function series(list, key) {
    var values = list.map(function(s) { return s[key]; }), real = values.filter(function(v) { return v !== null; });
    if (real.length < 2) return null;
    return {values: values, times: list.map(function(s) { return s.t; }), min: Math.min.apply(null, real), max: Math.max.apply(null, real)};
}
