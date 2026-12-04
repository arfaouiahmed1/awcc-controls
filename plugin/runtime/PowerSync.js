// Thermal mode <-> power-profiles-daemon profile (the DMS power-saver / balanced / performance buttons).
// Custom has no profile of its own, so it never drives one.
var profileOf = {"Battery Saver": "power-saver", "Quiet": "balanced", "Balanced": "balanced", "Performance": "performance", "G-Mode": "performance"};
var modeOf = {"power-saver": "battery", "balanced": "balanced", "performance": "performance"};
var settings = ["off", "both", "from_profile", "to_profile"];

function setting(value) { return settings.indexOf(value) >= 0 ? value : "off"; }

// Profile to switch to after a confirmed mode, or null.
function profileFor(sync, mode, profile) {
    if (sync !== "both" && sync !== "to_profile") return null;
    var want = profileOf[mode];
    return want && want !== profile ? want : null;
}

// Mode to request after the profile changed, or null. A mode that already maps to the profile stays
// (Quiet stays Quiet on balanced), which is also what stops the two directions from bouncing.
function modeFor(sync, mode, profile) {
    if (sync !== "both" && sync !== "from_profile") return null;
    var want = modeOf[profile];
    if (!want || !mode || profileOf[mode] === profile) return null;
    return want;
}

// Mode to switch to when the laptop is plugged in or unplugged, or null ("off", or already there).
var modeNames = {battery: "Battery Saver", quiet: "Quiet", balanced: "Balanced", performance: "Performance"};
function sourceMode(onBattery, batteryChoice, acChoice, mode) {
    var key = onBattery ? batteryChoice : acChoice;
    if (!modeNames[key] || modeNames[key] === mode) return null;
    return key;
}
