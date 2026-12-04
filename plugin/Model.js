// Pure validation shared by the panel and inert tests. No hardware access here.
function actionArgs(kind, value) {
    if (kind === "custom" && value && Number.isInteger(value.power_w) && Number.isInteger(value.target_c)
            && value.power_w >= 15 && value.power_w <= 115 && value.target_c >= 65 && value.target_c <= 95)
        return ["custom", String(value.power_w), String(value.target_c)];
    if (kind === "gmode" && value === true) return ["toggle-g"];
    if (kind === "mode" && ["battery", "quiet", "balanced", "performance", "gmode"].indexOf(value) >= 0)
        return ["set", value];
    if (kind === "turbo" && ["off", "efficient", "full"].indexOf(value) >= 0)
        return ["turbo", value];
    if ((kind === "cpuFan" || kind === "gpuFan") && typeof value === "number" && [0, 15, 30, 50].indexOf(value) >= 0)
        return ["fan-boost", kind === "cpuFan" ? "cpu" : "gpu", String(value)];
    return null;
}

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
