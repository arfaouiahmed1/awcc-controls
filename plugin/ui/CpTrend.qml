import QtQuick
import "../Model.js" as Model
import "." as Local

// A graph card over the last five minutes of the service's history, for pages that want a live trend at the bottom.
// specs: [{key, name, color, unit, rpmMax}]; rpmMax names the sensor holding that fan's top speed, so the line shows a share of it.
Local.CpChart {
    id: trend
    property var service: null
    property var specs: []
    readonly property var history: service?.history ?? []
    function values(spec) {
        var s = Model.series(history, spec.key), v = s ? s.values : history.map(() => null);
        if (!spec.rpmMax) return v;
        var max = service?.sensorNumber?.(spec.rpmMax) ?? 0;
        return v.map(x => x === null || !(max > 0) ? null : Math.min(100, x / max * 100));
    }
    times: history.map(h => h.t)
    now: service?.now ?? Date.now()
    series: specs.map(s => ({name: s.name, color: s.color, unit: s.unit, values: values(s)}))
}
