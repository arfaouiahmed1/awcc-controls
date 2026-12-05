import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.DCommon.Widgets

// Keyboard shortcuts for the plugin, set through DMS's own keybind manager (`dms keybinds`), so they live with the rest of your binds.
Column {
    id: root
    spacing: Theme.spacingS
    property bool editingEnabled: true
    // Set to name the compositor yourself; empty detects it from the session.
    property string providerOverride: ""
    readonly property string provider: providerOverride ? providerOverride : Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") ? "hyprland" : Quickshell.env("NIRI_SOCKET") ? "niri"
        : Quickshell.env("SWAYSOCK") ? "sway" : ""
    readonly property var actions: [
        {id: "next", label: "Next thermal mode", command: "cycle next", suggested: "ALT+Q"},
        {id: "previous", label: "Previous thermal mode", command: "cycle previous", suggested: "ALT+SHIFT+Q"},
        {id: "window", label: "Open the Control Panel", command: "window", suggested: "ALT+SHIFT+A"}
    ]
    property var bound: ({})          // action id -> key, read back from dms
    property string recording: ""     // action id waiting for a key press
    property string error: ""

    function refresh() { if (provider && !show.running) show.running = true; }
    function apply(argv) { error = ""; change.command = ["dms", "keybinds"].concat(argv); change.running = true; }
    function assign(action, key) {
        const old = bound[action.id];
        const argv = ["set", provider, key, "spawn dms ipc call awcc-controls " + action.command, "--desc", action.label];
        apply(old && old !== key ? argv.concat(["--replace-key", old]) : argv);
    }
    // "ALT+SHIFT+A" from a key event; "" for a bare modifier or a key without a name.
    function combo(event) {
        const mods = [];
        if (event.modifiers & Qt.MetaModifier) mods.push("SUPER");
        if (event.modifiers & Qt.ControlModifier) mods.push("CTRL");
        if (event.modifiers & Qt.AltModifier) mods.push("ALT");
        if (event.modifiers & Qt.ShiftModifier) mods.push("SHIFT");
        let key = "";
        if (event.key >= Qt.Key_F1 && event.key <= Qt.Key_F24) key = "F" + (event.key - Qt.Key_F1 + 1);
        else if (event.key === Qt.Key_Space) key = "SPACE";
        else if (event.key >= Qt.Key_A && event.key <= Qt.Key_Z) key = String.fromCharCode(event.key);
        else if (event.key >= Qt.Key_0 && event.key <= Qt.Key_9) key = String.fromCharCode(event.key);
        return key && mods.length ? mods.concat([key]).join("+") : "";
    }

    Process {
        id: show
        command: ["dms", "keybinds", "show", root.provider]
        stdout: StdioCollector {
            onStreamFinished: {
                const found = {};
                try {
                    const binds = JSON.parse(text).binds ?? {};
                    for (const group of Object.values(binds))
                        for (const b of group ?? [])
                            for (const a of root.actions)
                                if (String(b.action ?? "").endsWith("awcc-controls " + a.command)) found[a.id] = b.key;
                } catch (e) {}
                root.bound = found;
            }
        }
    }
    Process {
        id: change
        stderr: StdioCollector { onStreamFinished: if (text.trim()) root.error = text.trim().split("\n").pop() }
        onExited: code => { if (code !== 0 && !root.error) root.error = "dms keybinds failed."; root.refresh(); }
    }
    Component.onCompleted: refresh()

    StyledText {
        width: parent.width
        wrapMode: Text.WordWrap
        color: Theme.surfaceVariantText
        font.pixelSize: Theme.fontSizeSmall
        text: root.provider ? "Saved with your other " + ({hyprland: "Hyprland", niri: "niri", sway: "Sway"})[root.provider] + " binds. Press Change, then the keys."
            : "Shortcuts need Hyprland, niri or Sway. Elsewhere, bind these commands yourself: dms ipc call awcc-controls cycle next, cycle previous, window."
    }
    Repeater {
        model: root.provider ? root.actions : []
        Rectangle {
            id: row
            required property var modelData
            readonly property bool listening: root.recording === modelData.id
            readonly property string key: root.bound[modelData.id] ?? ""
            objectName: "shortcut_" + modelData.id
            width: root.width
            height: 56
            radius: 18
            color: listening ? Theme.withAlpha(Theme.primary, 0.16) : Theme.surfaceContainerHigh
            Behavior on color { ColorAnimation { duration: 200 } }
            StyledText {
                x: 16; anchors.verticalCenter: parent.verticalCenter
                width: parent.width - buttons.width - 48
                elide: Text.ElideRight
                text: row.modelData.label
                color: Theme.surfaceText
            }
            Row {
                id: buttons
                anchors.right: parent.right; anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.spacingS
                // The key, or what to press while recording.
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    height: 34; radius: 12
                    width: keyText.implicitWidth + 24
                    color: Theme.withAlpha(Theme.primary, row.key || row.listening ? 0.18 : 0.06)
                    StyledText {
                        id: keyText
                        anchors.centerIn: parent
                        text: row.listening ? "Press keys… (Esc cancels)" : row.key ? row.key.split("+").join(" + ") : "Not set"
                        font.weight: Font.Bold
                        color: row.key || row.listening ? Theme.primary : Theme.surfaceVariantText
                    }
                }
                DButton {
                    text: row.listening ? "Cancel" : row.key ? "Change" : "Add " + row.modelData.suggested.split("+").join(" + ")
                    variant: "tonal"
                    enabled: root.editingEnabled && !change.running
                    onClicked: {
                        if (row.listening) { root.recording = ""; return; }
                        if (!row.key) { root.assign(row.modelData, row.modelData.suggested); return; }
                        root.recording = row.modelData.id; catcher.forceActiveFocus();
                    }
                }
                DButton {
                    visible: !!row.key && !row.listening
                    text: "Remove"
                    variant: "text"
                    enabled: root.editingEnabled && !change.running
                    onClicked: root.apply(["remove", root.provider, row.key])
                }
            }
            Item {
                id: catcher
                focus: row.listening
                Keys.onPressed: event => {
                    event.accepted = true;
                    if (event.key === Qt.Key_Escape) { root.recording = ""; return; }
                    const key = root.combo(event);
                    if (!key) return;
                    root.recording = "";
                    root.assign(row.modelData, key);
                }
            }
        }
    }
    StyledText {
        visible: root.error !== ""
        width: parent.width
        wrapMode: Text.WordWrap
        text: root.error
        color: Theme.error
        font.pixelSize: Theme.fontSizeSmall
    }
}
