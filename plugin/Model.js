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
