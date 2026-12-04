import QtQuick
import qs.Common
import qs.DCommon.Common as DC
import qs.DCommon.Widgets
import "." as Local
import "../Presentation.js" as Presentation

// CPU tuning: an experimental switch, then each mode's power limits, temperature ceiling, turbo and
// energy preference. Every change is a verified hardware action through the runtime queue.
Column {
    id: root
    property var service: null
    property bool editingEnabled: true
    readonly property var tuning: service?.tuning ?? null
    readonly property bool on: tuning?.enabled === true
    readonly property bool canAct: editingEnabled && (service?.canAct ?? false)
    property bool confirming: false
    property string mode: "Balanced"
    readonly property var keys: ({"Battery Saver": "battery", "Quiet": "quiet", "Balanced": "balanced", "Performance": "performance", "G-Mode": "gmode"})
    readonly property var values: tuning?.modes?.[mode] ?? null
    readonly property var limits: tuning?.limits ?? ({})
    // Intel controls tuning can't use here (absent, or not writable yet); the backend names them.
    readonly property var blocked: tuning?.blocked ?? []
    readonly property bool needsPermission: blocked.some(name => name.indexOf("permission") >= 0)
    spacing: DC.Style.groupedListGap

    function apply(field, value) {
        if (!values || !canAct) return;
        var next = {mode: keys[mode], pl1: values.pl1, pl2: values.pl2, tcc: values.tcc, turbo: values.turbo, epp: values.epp};
        next[field] = value;
        // Sustained power can never exceed boost power; move the other one along.
        if (field === "pl1" && next.pl2 < value) next.pl2 = value;
        if (field === "pl2" && next.pl1 > value) next.pl1 = value;
        service.act("modeTune", next);
    }
    function reset() {
        var d = tuning?.defaults?.[mode];
        if (d && canAct) service.act("modeTune", {mode: keys[mode], pl1: d.pl1, pl2: d.pl2, tcc: d.tcc, turbo: d.turbo, epp: d.epp});
    }

    Rectangle {
        width: parent.width
        // DToggle reports its size through height, not implicitHeight.
        implicitHeight: toggle.height + Theme.spacingXS * 2
        height: implicitHeight
        radius: DC.Style.groupedListOuterRadius
        color: Theme.surfaceContainer
        DToggle {
            id: toggle
            objectName: "tuningToggle"
            x: Theme.spacingXS; y: Theme.spacingXS
            width: parent.width - Theme.spacingXS * 2
            text: "CPU tuning (experimental)"
            description: root.on ? "Per-mode power limits, temperature ceiling, turbo and energy preference."
                : "Off: the laptop runs its stock CPU settings. Modes still switch."
            checked: root.on || root.confirming
            enabled: root.canAct
            Accessible.name: text
            onToggled: checked => {
                if (checked) root.confirming = true;
                else { root.confirming = false; if (root.on) root.service.act("tuning", false); }
            }
        }
    }
    Rectangle {
        objectName: "tuningWarning"
        visible: root.confirming && !root.on
        width: parent.width
        implicitHeight: warning.implicitHeight + Theme.spacingM * 2
        height: visible ? implicitHeight : 0
        radius: DC.Style.groupedListOuterRadius
        color: Theme.withAlpha(Theme.error, 0.12)
        Column {
            id: warning
            x: Theme.spacingM; y: Theme.spacingM
            width: parent.width - Theme.spacingM * 2
            spacing: Theme.spacingS
            StyledText {
                width: parent.width
                wrapMode: Text.WordWrap
                text: "This writes CPU power limits and the temperature ceiling. Wrong values can make the laptop hotter, louder or unstable. Your current values are saved and put back when you turn it off."
                color: Theme.surfaceText
                font.pixelSize: Theme.fontSizeSmall
            }
            Row {
                spacing: Theme.spacingS
                DButton { objectName: "tuningConfirm"; text: "Turn on"; enabled: root.canAct && root.blocked.length === 0; onClicked: { root.confirming = false; root.service.act("tuning", true); } }
                DButton { text: "Cancel"; variant: "text"; onClicked: root.confirming = false }
            }
        }
    }
    StyledText {
        objectName: "tuningBlocked"
        width: parent.width
        visible: root.blocked.length > 0
        wrapMode: Text.WordWrap
        text: (root.on ? "Tuning is on but can't run, so modes switch without it. " : "")
            + (root.needsPermission ? "Run system/install.sh, then log out and back in. " : "CPU tuning needs an Intel CPU with intel_pstate. ")
            + "Unavailable: " + root.blocked.join(", ") + "."
        color: Theme.error
        font.pixelSize: Theme.fontSizeSmall
    }
    StyledText {
        objectName: "tuningRebootNote"
        width: parent.width
        visible: !root.on && root.tuning?.stock?.saved === true && root.tuning?.stock?.clean !== true
        wrapMode: Text.WordWrap
        text: "Restart to return the CPU to its firmware defaults."
        color: Theme.surfaceVariantText
        font.pixelSize: Theme.fontSizeSmall
    }

    Column {
        objectName: "modeTuning"
        visible: root.on && !!root.values
        width: parent.width
        spacing: DC.Style.groupedListGap
        // Mode picker with the plugin's own mode glyphs, on their M3 shapes.
        Row {
            objectName: "tuningModes"
            width: parent.width
            spacing: Theme.spacingXS
            readonly property var names: ["Battery Saver", "Quiet", "Balanced", "Performance", "G-Mode"]
            Repeater {
                model: parent.names
                Rectangle {
                    id: pick
                    required property string modelData
                    readonly property bool selected: root.mode === modelData
                    width: (parent.width - parent.spacing * 4) / 5
                    height: 52
                    radius: selected ? height / 2 : DC.Style.cornerRadiusL
                    Behavior on radius { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                    color: selected ? Theme.withAlpha(Presentation.modeTone(modelData, Theme), Theme.isLightMode ? 0.18 : 0.26) : Theme.surfaceContainer
                    Accessible.role: Accessible.Button
                    Accessible.name: modelData
                    Row {
                        anchors.centerIn: parent
                        spacing: Theme.spacingS
                        Local.ShapeIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            mode: pick.modelData
                            size: 30
                            color: Presentation.modeTone(pick.modelData, Theme)
                        }
                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: pick.width > 120
                            text: pick.modelData === "Battery Saver" ? "Battery" : pick.modelData === "Performance" ? "Perf" : pick.modelData
                            font.pixelSize: Theme.fontSizeSmall
                            font.weight: pick.selected ? Font.Bold : Font.Medium
                            color: Theme.surfaceText
                        }
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.mode = pick.modelData }
                }
            }
        }
        Local.AwccSettingRow {
            width: parent.width
            settingKey: "pl1"; icon: "bolt"; shape: "cookie6"; label: "Sustained power"; kind: "slider"; unit: " W"; first: true
            minimum: root.limits.power_min_w ?? 5; maximum: root.limits.power_max_w ?? 115
            value: root.values?.pl1 ?? 0; enabled: root.canAct
            onUserEdited: v => root.apply("pl1", v)
        }
        Local.AwccSettingRow {
            width: parent.width
            settingKey: "pl2"; icon: "rocket_launch"; shape: "clover4"; label: "Boost power"; kind: "slider"; unit: " W"
            minimum: root.limits.power_min_w ?? 5; maximum: root.limits.power_max_w ?? 115
            value: root.values?.pl2 ?? 0; enabled: root.canAct
            onUserEdited: v => root.apply("pl2", v)
        }
        Local.AwccSettingRow {
            width: parent.width
            settingKey: "tcc"; icon: "thermostat"; shape: "softBurst"; label: "Temperature ceiling"; kind: "slider"; unit: " °C"
            minimum: root.limits.tcc_min_c ?? 65; maximum: root.limits.tcc_max_c ?? 95
            value: root.values?.tcc ?? 0; enabled: root.canAct && root.limits.tcc_min_c !== null
            onUserEdited: v => root.apply("tcc", v)
        }
        Local.AwccSettingRow {
            width: parent.width
            settingKey: "turbo"; icon: "speed"; shape: "puffy"; label: "Turbo"; kind: "select"
            choices: [{label: "Off", value: "off"}, {label: "Efficient", value: "efficient"}, {label: "Full", value: "full"}]
            value: root.values?.turbo ?? "efficient"; enabled: root.canAct
            onUserEdited: v => root.apply("turbo", v)
        }
        Local.AwccSettingRow {
            width: parent.width
            settingKey: "epp"; icon: "eco"; shape: "flower"; label: "Energy preference"; kind: "select"; last: true
            choices: [{label: "Power saving", value: "power"}, {label: "Balanced power", value: "balance_power"},
                      {label: "Balanced performance", value: "balance_performance"}, {label: "Performance", value: "performance"}]
            value: root.values?.epp ?? "balance_performance"; enabled: root.canAct
            onUserEdited: v => root.apply("epp", v)
        }
        DButton {
            objectName: "tuningReset"
            visible: (root.tuning?.customised ?? []).indexOf(root.mode) >= 0
            text: "Reset " + root.mode
            variant: "tonal"
            enabled: root.canAct
            onClicked: root.reset()
        }
    }
}
