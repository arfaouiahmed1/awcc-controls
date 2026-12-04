import QtQuick
import qs.Common
import qs.DCommon.Common as DC
import qs.DCommon.Widgets
import "." as Local
import "../Presentation.js" as Presentation

// Symmetric 3x2 Expressive thermal profile grid with G-Mode as a peer tile. Selection never follows focus.
Item {
    id: root
    property var model: []
    property int currentIndex: -1
    property bool controlsEnabled: true
    property bool gmodeSelected: false
    property bool gmodeEnabled: true
    // Modes AWCC lists for this laptop (null: unknown model, all offered). Missing ones stay visible but disabled.
    property var supportedModes: null
    function supports(mode) { return !Array.isArray(supportedModes) || supportedModes.indexOf(mode) >= 0; }
    property bool customSelected: false
    property bool customEnabled: true
    property bool customShown: true
    signal gmodeActivated()
    function focusGMode() { gcell.forceActiveFocus(Qt.OtherFocusReason); }
    readonly property bool arrowKeysSelect: false
    readonly property bool motionOk: !DC.Style.reduceMotion && DC.Style.currentAnimationSpeed !== DC.Style.AnimationSpeed.None
    FontMetrics {id:labels;font.family:DC.Style.fontFor("ui");font.pixelSize:Theme.fontSizeSmall;font.weight:Font.Bold}
    readonly property real minimumCell: labels.advanceWidth("Battery Saver") + Theme.iconSizeSmall + Theme.spacingS + Theme.spacingM * 2
    readonly property int totalCells: model.length + 1 - (customShown ? 0 : 1)
    readonly property int columns: width >= minimumCell * 3 + grid.spacing * 2 ? 3
        : width >= minimumCell * 2 + grid.spacing ? 2 : 1
    readonly property real rowHeight: Math.max(44, Theme.buttonHeightS)
    signal activated(int index)
    implicitHeight: Math.ceil(totalCells / columns) * rowHeight + Math.max(0, Math.ceil(totalCells / columns) - 1) * grid.spacing
    height: implicitHeight
    function requestFocus(backwards, reason) { focusItem(Math.max(0, currentIndex)); }
    function focusItem(index) {
        var clamped = Math.max(0, Math.min(root.model.length, index));
        // A hidden Custom tile is skipped: moving right lands on G-Mode, moving left on the tile before it.
        if (!root.customShown && root.model[clamped]?.mode === "Custom")
            clamped = repeater.itemAt(clamped - 1)?.activeFocus ? root.model.length : clamped - 1;
        if (clamped === root.model.length) { gcell.forceActiveFocus(Qt.TabFocusReason); return; }
        var item = repeater.itemAt(clamped);
        if (item) item.forceActiveFocus(Qt.TabFocusReason);
    }
    Flow {
        id: grid
        width: root.width
        spacing: Theme.spacingXS
        Repeater {
            id: repeater
            model: root.model
            delegate: Item {
                id: cellItem
                required property var modelData
                required property int index
                readonly property bool selected: root.currentIndex === index
                readonly property color tone: Presentation.modeTone(modelData.mode, Theme)
                readonly property bool live: modelData.mode === "Custom" ? root.customEnabled : root.controlsEnabled && root.supports(modelData.mode)
                objectName: modelData.mode === "Custom" ? "openCustom" : ""
                visible: modelData.mode !== "Custom" || root.customShown
                readonly property int rowCells: Math.min(root.columns, root.totalCells - Math.floor(index / root.columns) * root.columns)
                width: (root.width - grid.spacing * (rowCells - 1)) / rowCells
                height: root.rowHeight
                activeFocusOnTab: true
                Accessible.role: Accessible.Button
                Accessible.name: modelData.text
                Accessible.checked: selected
                Accessible.focusable: true
                function click() { if (live) root.activated(index); }
                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { click(); event.accepted = true; }
                    else if (event.key === Qt.Key_Right || event.key === Qt.Key_Down) { root.focusItem(index + 1); event.accepted = true; }
                    else if (event.key === Qt.Key_Left || event.key === Qt.Key_Up) { root.focusItem(index - 1); event.accepted = true; }
                }
                Rectangle {
                    id: face
                    anchors.fill: parent
                    color: selected ? Theme.withAlpha(cellItem.tone, Theme.isLightMode ? 0.18 : 0.26) : Theme.surfaceContainer
                    opacity: live ? 1 : 0.5
                    radius: selected ? height / 2 : DC.Style.shapeMorph ? 14 : DC.Style.cornerRadiusL
                    scale: cellMouse.pressed && live && root.motionOk ? 0.965 : 1.0
                    Behavior on scale { enabled: root.motionOk; NumberAnimation { duration: 150; easing.type: Easing.OutBack; easing.overshoot: 1.5 } }
                    Behavior on radius { enabled: root.motionOk; NumberAnimation { duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }
                    Behavior on color { enabled: root.motionOk; DC.DColorAnim {} }
                    border.width: cellItem.activeFocus ? 2 : 0
                    border.color: Theme.primary
                    Rectangle {
                        anchors.fill: parent
                        radius: parent.radius
                        color: Theme.onSurface
                        opacity: cellMouse.containsMouse && live ? (cellMouse.pressed ? 0.10 : 0.06) : 0
                        Behavior on opacity { enabled: root.motionOk; NumberAnimation { duration: 120 } }
                    }
                }
                Row {
                    anchors.centerIn: parent
                    spacing: Theme.spacingS
                    opacity: live ? 1 : 0.5
                    scale: face.scale
                    Local.ModeGlyph {
                        objectName: modelData.mode === "Custom" ? "customModeGlyph" : ""
                        mode: modelData.mode
                        fallback: modelData.mode === "Custom" ? "tune" : "mode_fan"
                        filled: true
                        size: Theme.iconSizeSmall
                        color: cellItem.tone
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    StyledText {
                        text: modelData.text
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: selected ? Font.Bold : Font.Medium
                        color: selected ? Theme.surfaceText : Theme.surfaceVariantText
                        Behavior on color { enabled: root.motionOk; DC.DColorAnim {} }
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
                MouseArea {
                    id: cellMouse
                    anchors.fill: parent
                    enabled: live
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { cellItem.forceActiveFocus(Qt.MouseFocusReason); cellItem.click(); }
                }
            }
        }
        Item {
            id: gcell
            objectName: "gmodeAction"
            // G-Mode's place in the grid counts only visible tiles.
            readonly property int rowIndex: root.totalCells - 1
            readonly property int rowCells: Math.min(root.columns, root.totalCells - Math.floor(rowIndex / root.columns) * root.columns)
            width: (root.width - grid.spacing * (rowCells - 1)) / rowCells
            height: root.rowHeight
            readonly property bool selected: root.gmodeSelected
            readonly property bool live: root.gmodeEnabled && root.supports("G-Mode")
            activeFocusOnTab: true
            Accessible.role: Accessible.Button
            Accessible.name: "G-Mode"
            Accessible.description: root.customSelected ? "Leaves Custom for Balanced, then maximum cooling" : "Maximum cooling"
            Accessible.checked: selected
            Accessible.focusable: true
            property bool enabled: live
            function click() { if (live) root.gmodeActivated(); }
            Keys.onPressed: event => {
                if (event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { click(); event.accepted = true; }
                else if (event.key === Qt.Key_Left || event.key === Qt.Key_Up) { root.focusItem(root.model.length - 1); event.accepted = true; }
            }
            Rectangle {
                id: gface
                anchors.fill: parent
                color: gcell.selected ? Theme.error : Theme.withAlpha(Theme.error, 0.16)
                opacity: gcell.live ? 1 : 0.5
                radius: gcell.selected ? height / 2 : DC.Style.shapeMorph ? 14 : DC.Style.cornerRadiusL
                scale: gmouse.pressed && gcell.live && root.motionOk ? 0.965 : 1.0
                Behavior on scale { enabled: root.motionOk; NumberAnimation { duration: 150; easing.type: Easing.OutBack; easing.overshoot: 1.5 } }
                Behavior on radius { enabled: root.motionOk; NumberAnimation { duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }
                Behavior on color { enabled: root.motionOk; DC.DColorAnim {} }
                border.width: gcell.activeFocus ? 2 : 0
                border.color: Theme.onSurface
                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    color: gcell.selected ? Theme.onError : Theme.error
                    opacity: gmouse.containsMouse && gcell.live ? (gmouse.pressed ? 0.12 : 0.08) : 0
                    Behavior on opacity { enabled: root.motionOk; NumberAnimation { duration: 120 } }
                }
            }
            Row {
                anchors.centerIn: parent
                spacing: Theme.spacingS
                opacity: gcell.live ? 1 : 0.5
                scale: gface.scale
                Local.ModeGlyph { mode: "G-Mode"; filled: true; size: Theme.iconSizeSmall; color: gcell.selected ? Theme.onError : Theme.error; Behavior on color { enabled: root.motionOk; DC.DColorAnim {} } anchors.verticalCenter: parent.verticalCenter }
                StyledText { text: "G-Mode"; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.Bold; color: gcell.selected ? Theme.onError : Theme.error; Behavior on color { enabled: root.motionOk; DC.DColorAnim {} } anchors.verticalCenter: parent.verticalCenter }
            }
            MouseArea {
                id: gmouse
                anchors.fill: parent
                enabled: gcell.live
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: { gcell.forceActiveFocus(Qt.MouseFocusReason); gcell.click(); }
            }
        }
    }
}
