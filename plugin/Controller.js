.import "Model.js" as Model

function createState() {
    return {busy: false, pending: false, healthy: false, snapshot: null, error: "", actionError: "", readError: "", kind: ""};
}

function poll(state, expanded) {
    if (state.busy) return null;
    state.busy = true;
    state.kind = "read";
    return [expanded ? "json" : "mode-json"];
}

function begin(state, kind, value, now) {
    var args = Model.actionArgs(kind, value);
    if (state.busy || state.pending || !state.healthy || !Model.identity(state.snapshot, now) || !args)
        return null;
    state.pending = true;
    state.busy = true;
    state.kind = "action";
    state.error = "";
    state.actionError = "";
    state.readError = "";
    return args;
}

function complete(state, code, output, now) {
    if (!state.busy) return null;
    if (state.kind === "action") {
        if (code !== 0) state.actionError = "Action failed; actual hardware state is shown after read-back. " + String(output).trim().slice(0, 240);
        state.error = state.actionError;
        state.kind = "read";
        // Keep ownership until read-back finishes, including after a partial failure.
        return ["json"];
    }
    state.busy = false;
    state.pending = false;
    var data = null;
    try { data = JSON.parse(output); } catch (_) {}
    state.healthy = code === 0 && Model.identity(data, now) !== null;
    if (state.healthy) state.snapshot = data;
    state.readError = state.healthy ? "" : "Dell status unavailable. " + String(output).trim().slice(0, 240);
    state.error = [state.actionError, state.readError].filter(function(message) { return !!message; }).join("\n");
    return null;
}
