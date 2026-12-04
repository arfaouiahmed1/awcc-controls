import QtQuick
import qs.Common
import qs.DCommon.Common as DC
import qs.DCommon.Widgets
import "../CustomPolicy.js" as Policy
import "." as Local

// Tuning for the active Custom profile. Inline Reset/Apply keep card height fixed (no layout jump).
Rectangle {
    id: root
    required property var service
    property var customPolicy: service?.customPolicy ?? null
    property var limits: customPolicy?.limits ?? null
    property var draft: Policy.draft(customPolicy?.saved, customPolicy?.limits ?? null)
    property var savedDraft: Policy.draft(customPolicy?.saved, customPolicy?.limits ?? null)
    readonly property bool dirty: Policy.dirty(draft, savedDraft)
    readonly property bool pending: service?.pending ?? false
    readonly property bool canApply: !!customPolicy?.available && Policy.valid(draft, limits) && !!service?.canAct
    readonly property bool needsApply: !pending && (dirty || !customPolicy?.managed)
    readonly property bool narrow: width < 460
    readonly property real padX: Theme.spacingM
    readonly property real padY: Theme.spacingM
    readonly property string statusTag: {
        if (pending) return "Applying…";
        if (!customPolicy?.available) return customPolicy?.stale ? "Status stale · refresh" : "Controls unavailable";
        if (!customPolicy?.managed) return "Unmanaged · click Apply";
        if (dirty) return "Unsaved edits";
        return "";
    }
    // Clamped to this machine's limits (never above the CPU's power cap); a preset that lands on the same values
    // as the one before it is dropped, so a low-power CPU doesn't show three identical chips.
    readonly property var presets: {
        var list = [], all = [
            {name: "Whisper", shape: "puffy", icon: "bedtime", w: 15, c: 70},
            {name: "Eco", shape: "clover4", icon: "eco", w: 25, c: 75},
            {name: "Cool", shape: "cookie6", icon: "ac_unit", w: 35, c: 80},
            {name: "Balanced", shape: "cookie9", icon: "balance", w: 55, c: 88},
            {name: "Turbo", shape: "softBurst", icon: "speed", w: 75, c: 92},
            {name: "Max", shape: "burst", icon: "local_fire_department", w: 115, c: 95}];
        if (!limits) return list;
        for (var p of all) {
            var w = Math.max(limits.power_min_w, Math.min(limits.power_max_w, p.w));
            var c = Math.max(limits.target_min_c, Math.min(limits.target_max_c, p.c));
            var last = list[list.length - 1];
            var entry = {name: p.name, icon: p.icon, shape: p.shape, w: w, c: c};
            if (last && last.w === w && last.c === c) list[list.length - 1] = entry;
            else list.push(entry);
        }
        return list;
    }
    signal applyRequested(var policy)
    function discard() {
        var l = customPolicy?.limits ?? limits;
        savedDraft = Policy.draft(customPolicy?.saved, l);
        draft = Policy.draft(customPolicy?.saved, l);
    }
    function editPower(value) { draft={power_w:Math.round(value),target_c:draft.target_c}; }
    function editTarget(value) { draft={power_w:draft.power_w,target_c:Math.round(value)}; }
    onCustomPolicyChanged: {
        if (!dirty || !Policy.dirty(draft,customPolicy?.saved)) discard();
    }
    readonly property bool motionOk: !DC.Style.reduceMotion && DC.Style.currentAnimationSpeed !== DC.Style.AnimationSpeed.None
    radius: DC.Style.cornerRadiusXL
    color: Theme.secondaryContainer
    Behavior on color { enabled: root.motionOk; DC.DColorAnim {} }
    implicitHeight: content.implicitHeight + padY * 2
    height: implicitHeight
    Column {
        id: content
        x: root.padX; y: root.padY
        width: parent.width - root.padX * 2
        spacing: Theme.spacingM
        Flow {
            id: headerBar
            width: parent.width
            spacing: Theme.spacingS
            Row {
                id: titleRow
                width: root.narrow ? parent.width : Math.max(0, parent.width - actionsRow.width - parent.spacing)
                height: root.narrow ? implicitHeight : actionsRow.height
                spacing: Theme.spacingS
                Local.ModeGlyph { mode: "Custom"; filled: true; size: Theme.iconSizeSmall; color: Theme.onSecondaryContainer; anchors.verticalCenter: parent.verticalCenter }
                StyledText { text: "Custom CPU"; font.pixelSize: Theme.fontSizeMedium; font.weight: Font.Bold; color: Theme.onSecondaryContainer; anchors.verticalCenter: parent.verticalCenter }
                StyledText {
                    objectName: "customStatus"
                    width: Math.max(0, titleRow.width - x)
                    text: root.statusTag
                    font.pixelSize: Theme.fontSizeXSmall
                    color: Theme.withAlpha(Theme.onSecondaryContainer, 0.78)
                    elide: Text.ElideRight
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
            Row {
                id: actionsRow
                spacing: Theme.spacingXS
                readonly property int btnH: root.narrow ? 44 : 32
                DButton {
                    objectName: "resetCustom"
                    text: "Reset"
                    variant: "text"
                    textColor: Theme.onSecondaryContainer
                    buttonHeight: actionsRow.btnH
                    enabled: root.dirty && !root.pending
                    onClicked: root.discard()
                }
                DButton {
                    objectName: "applyCustom"
                    text: "Apply"
                    variant: "filled"
                    buttonHeight: actionsRow.btnH
                    enabled: root.canApply && root.needsApply
                    onClicked: if (root.canApply && root.needsApply) root.applyRequested({power_w:root.draft.power_w,target_c:root.draft.target_c})
                }
            }
        }
        // One click applies; values are clamped to this machine's limits, and the label shows what is really set.
        Grid {
            id: presetGrid
            objectName: "customPresets"
            width: parent.width
            // Three per row so each chip has room for its name and values.
            columns: root.narrow ? 2 : Math.min(3, Math.max(1, root.presets.length))
            spacing: Theme.spacingS
            visible: !!root.limits && !!root.customPolicy?.available
            Repeater {
                model: root.presets
                Rectangle {
                    id: presetChip
                    required property var modelData
                    readonly property int targetW: modelData.w
                    readonly property int targetC: modelData.c
                    readonly property bool on: root.draft.power_w === targetW && root.draft.target_c === targetC
                    objectName: "preset" + modelData.name
                    function apply() {
                        root.draft = {power_w: targetW, target_c: targetC};
                        if (root.canApply && root.needsApply) root.applyRequested({power_w: targetW, target_c: targetC});
                    }
                    width: (presetGrid.width - presetGrid.spacing * (presetGrid.columns - 1)) / presetGrid.columns
                    height: 48
                    radius: on ? height / 2 : DC.Style.cornerRadiusM
                    Behavior on radius { enabled: root.motionOk; NumberAnimation { duration: 220; easing.type: Easing.OutBack } }
                    color: on ? Theme.primary : hover.containsMouse ? Theme.withAlpha(Theme.onSecondaryContainer, 0.14) : Theme.withAlpha(Theme.onSecondaryContainer, 0.08)
                    Behavior on color { enabled: root.motionOk; DC.DColorAnim {} }
                    Row {
                        anchors.centerIn: parent
                        spacing: Theme.spacingS
                        Local.ShapeIcon {
                            icon: presetChip.modelData.icon
                            shape: presetChip.modelData.shape
                            size: 30
                            glyphScale: 0.6
                            color: presetChip.on ? Theme.primaryText : Theme.onSecondaryContainer
                            container: Theme.withAlpha(color, presetChip.on ? 0.2 : 0.14)
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            StyledText { text: presetChip.modelData.name; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.Bold; color: presetChip.on ? Theme.primaryText : Theme.onSecondaryContainer }
                            StyledText { text: presetChip.targetW + " W · " + presetChip.targetC + " °C"; font.pixelSize: Theme.fontSizeXSmall; font.features: ({tnum: 1}); color: Theme.withAlpha(presetChip.on ? Theme.primaryText : Theme.onSecondaryContainer, 0.8) }
                        }
                    }
                    MouseArea {
                        id: hover
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: !root.pending
                        cursorShape: Qt.PointingHandCursor
                        onClicked: presetChip.apply()
                    }
                    Accessible.role: Accessible.Button
                    Accessible.name: modelData.name + ", " + targetW + " watts, " + targetC + " degrees"
                }
            }
        }
        Grid {
            id: values
            width: parent.width
            columns: root.narrow ? 1 : 2
            spacing: Theme.spacingL
            Column {
                width: (values.width - values.spacing * (values.columns - 1)) / values.columns
                spacing: Theme.spacingXXS
                Item {
                    width: parent.width; height: powerReadout.implicitHeight
                    StyledText {anchors.left:parent.left;anchors.right:powerReadout.left;anchors.rightMargin:Theme.spacingS;anchors.baseline:powerReadout.baseline;text:"Power cap";font.pixelSize:Theme.fontSizeSmall;font.weight:Font.DemiBold;color:Theme.onSecondaryContainer;elide:Text.ElideRight}
                    StyledText {id:powerReadout;objectName:"customPowerReadout";anchors.right:parent.right;text:Policy.powerText(root.draft.power_w);font.pixelSize:Theme.fontSizeLarge;font.weight:Font.Bold;font.features:({tnum:1});color:Theme.onSecondaryContainer}
                }
                DSlider {
                    objectName:"customPowerSlider";width:parent.width;size:root.narrow?"m":"s";height:root.narrow?44:34
                    minimum:root.limits?.power_min_w??15;maximum:root.limits?.power_max_w??115
                    value:root.draft.power_w;unit:" W";wheelEnabled:false;trackColor:Theme.withAlpha(Theme.onSecondaryContainer,0.22)
                    enabled:!!root.customPolicy?.available && !root.pending
                    Accessible.name:"CPU power limit, watts"
                    onSliderValueChanged: value=>root.editPower(value)
                    onSliderDragFinished: value=>root.editPower(value)
                }
            }
            Column {
                width: (values.width - values.spacing * (values.columns - 1)) / values.columns
                spacing: Theme.spacingXXS
                Item {
                    width: parent.width; height: targetReadout.implicitHeight
                    StyledText {anchors.left:parent.left;anchors.right:targetReadout.left;anchors.rightMargin:Theme.spacingS;anchors.baseline:targetReadout.baseline;text:"Temp wall";font.pixelSize:Theme.fontSizeSmall;font.weight:Font.DemiBold;color:Theme.onSecondaryContainer;elide:Text.ElideRight}
                    StyledText {id:targetReadout;objectName:"customTargetReadout";anchors.right:parent.right;text:root.draft.target_c+" °C";font.pixelSize:Theme.fontSizeLarge;font.weight:Font.Bold;font.features:({tnum:1});color:Theme.onSecondaryContainer}
                }
                DSlider {
                    objectName:"customTargetSlider";width:parent.width;size:root.narrow?"m":"s";height:root.narrow?44:34
                    minimum:root.limits?.target_min_c??65;maximum:root.limits?.target_max_c??95
                    value:root.draft.target_c;unit:" °C";wheelEnabled:false;trackColor:Theme.withAlpha(Theme.onSecondaryContainer,0.22)
                    enabled:!!root.customPolicy?.available && !root.pending
                    Accessible.name:"CPU temperature target, degrees Celsius"
                    onSliderValueChanged: value=>root.editTarget(value)
                    onSliderDragFinished: value=>root.editTarget(value)
                }
            }
        }
        Local.AwccFanCurve {
            objectName: "fanCurve"
            width: parent.width
            visible: !!root.customPolicy?.managed && !!root.customPolicy?.fan_curve?.curve
            service: root.service
            fanCurve: root.customPolicy?.fan_curve ?? null
            wall: root.draft.target_c
        }
    }
}
