// Pure editor state. No hardware or persistent settings access.
function supported(limits) {
    if (!limits) return false;
    var names = ["power_min_w", "power_max_w", "target_min_c", "target_max_c"];
    return names.every(function(key) { return Number.isInteger(limits[key]); })
        && limits.power_min_w >= 15 && limits.power_max_w <= 115 && limits.power_min_w <= limits.power_max_w
        && limits.target_min_c >= 65 && limits.target_max_c <= 95 && limits.target_min_c <= limits.target_max_c;
}
function valid(value, limits) {
    return !!value && supported(limits) && Number.isInteger(value.power_w) && Number.isInteger(value.target_c)
        && value.power_w >= limits.power_min_w && value.power_w <= limits.power_max_w
        && value.target_c >= limits.target_min_c && value.target_c <= limits.target_max_c;
}
function draft(saved, limits) {
    if (valid(saved, limits)) return {power_w:saved.power_w, target_c:saved.target_c};
    return supported(limits) ? {power_w:Math.max(limits.power_min_w,Math.min(45,limits.power_max_w)),
        target_c:Math.max(limits.target_min_c,Math.min(90,limits.target_max_c))} : {power_w:45,target_c:90};
}
function dirty(value, saved) {
    return !saved || value.power_w !== saved.power_w || value.target_c !== saved.target_c;
}
function powerText(watts) {
    if (typeof watts !== "number" || !isFinite(watts)) return "\u2013";
    var rounded = Math.round(watts);
    return rounded >= 115 ? "Auto (115 W)" : rounded + " W";
}
// Preserve saved values while withholding claims about unavailable current state.
function presentation(policy, fresh) {
  if (!policy || typeof policy !== "object") return null;
  var limits = supported(policy.limits) ? policy.limits : null;
  var saved = valid(policy.saved, limits) ? draft(policy.saved, limits) : null;
  var managed = !!fresh && policy.managed === true && valid(policy.active, limits);
  return {available:!!fresh && policy.available === true && !!limits,
    managed:managed, saved:saved, active:managed ? draft(policy.active, limits) : null,
    limits:limits, stale:!fresh, fan_offsets:policy.fan_offsets ?? null,
    fan_curve:policy.fan_curve && typeof policy.fan_curve === "object" ? policy.fan_curve : null};
}
