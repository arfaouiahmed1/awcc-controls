// Pure fan-curve editor math. No hardware or settings access; the backend validates again.
var MIN_T = 30, MAX_T = 100, GAP = 3;
function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)); }
// A copy of the points with one moved, kept between its neighbours (GAP °C apart) and boost never dropping.
function clampDrag(points, index, t, b) {
    var out = points.map(function(p) { return [p[0], p[1]]; });
    var lowT = index > 0 ? out[index - 1][0] + GAP : MIN_T, highT = index < out.length - 1 ? out[index + 1][0] - GAP : MAX_T;
    var lowB = index > 0 ? out[index - 1][1] : 0, highB = index < out.length - 1 ? out[index + 1][1] : 100;
    out[index] = [Math.round(clamp(t, lowT, highT)), Math.round(clamp(b, lowB, highB))];
    return out;
}
// Same line as the backend's curve_boost: straight between points, flat outside, 5 % steps.
function boostAt(points, temp) {
    var value;
    if (temp <= points[0][0]) value = points[0][1];
    else if (temp >= points[points.length - 1][0]) value = points[points.length - 1][1];
    else for (var i = 1; i < points.length; i++) {
        if (temp <= points[i][0]) {
            var a = points[i - 1], b = points[i];
            value = a[1] + (b[1] - a[1]) * (temp - a[0]) / (b[0] - a[0]);
            break;
        }
    }
    return Math.min(100, 5 * Math.floor(value / 5 + 0.5));
}
// A copy of the fan settings with one fan's points, mode or offset replaced.
function change(settings, fan, what, value) {
    var out = JSON.parse(JSON.stringify(settings));
    if (what === "points") out[fan] = value; else out[what][fan] = value;
    return out;
}
function same(a, b) { return JSON.stringify(a) === JSON.stringify(b); }
// Ready-made curves per fan; Default matches the backend's FAN_CURVE_DEFAULTS.
var PRESETS = {
    cpu: [{name: "Silent", points: [[65, 0], [78, 15], [88, 40], [95, 80]]},
          {name: "Default", points: [[55, 0], [70, 20], [82, 50], [92, 100]]},
          {name: "Aggressive", points: [[45, 10], [58, 35], [70, 70], [80, 100]]}],
    gpu: [{name: "Silent", points: [[60, 0], [73, 15], [83, 40], [90, 80]]},
          {name: "Default", points: [[50, 0], [65, 20], [77, 50], [87, 100]]},
          {name: "Aggressive", points: [[40, 10], [53, 35], [65, 70], [75, 100]]}]
};
function presets(fan) { return PRESETS[fan] || []; }
