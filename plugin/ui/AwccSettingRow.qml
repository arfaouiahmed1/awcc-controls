import QtQuick
import qs.Common
import qs.DCommon.Common as DC
import qs.DCommon.Widgets

Rectangle {
    id: root
    required property string settingKey
    required property string label
    property string description: ""
    property string kind: "toggle"
    property var value: true
    property var choices: []
    property int minimum: 0
    property int maximum: 100
    property string unit: ""
    property string placeholder: ""
    property int maximumLength: 32
    property bool first: false
    // Optional Material Symbol on an M3 shape before the label (select, slider and text rows).
    property string icon: ""
    property string shape: ""
    property bool last: false
    readonly property var control: field.item?.control ?? field.item
    signal userEdited(var value)
    readonly property real pad: kind === "toggle" ? Theme.spacingXS : Theme.spacingM
    color: Theme.surfaceContainer
    topLeftRadius: first ? DC.Style.groupedListOuterRadius : DC.Style.groupedListInnerRadius
    topRightRadius: topLeftRadius
    bottomLeftRadius: last ? DC.Style.groupedListOuterRadius : DC.Style.groupedListInnerRadius
    bottomRightRadius: bottomLeftRadius
    implicitHeight: field.height + pad * 2
    height: implicitHeight

    component Title: Row {
        spacing: Theme.spacingS
        ShapeIcon {
            visible: root.icon !== ""
            anchors.verticalCenter: parent.verticalCenter
            icon: root.icon; shape: root.shape || "cookie6"; size: 26; glyphScale: 0.6
            color: Theme.primary
        }
        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - (root.icon !== "" ? 26 + parent.spacing : 0)
            text: root.label; font.weight: Font.DemiBold; font.pixelSize: Theme.fontSizeMedium; wrapMode: Text.WordWrap
        }
    }
    Loader {
        id: field
        x: root.pad; y: root.pad
        width: parent.width - root.pad * 2
        height: item?.implicitHeight ?? 0
        sourceComponent: root.kind === "select" ? selectField : root.kind === "slider" ? sliderField : root.kind === "text" ? textField : toggleField
    }
    Component {
        id: toggleField
        Column {
            width: field.width
            property alias control: toggle
            DToggle {
                id: toggle
                width: parent.width
                text: root.label
                description: root.description
                checked: root.value === true
                Accessible.name: root.label
                Accessible.description: root.description
                onToggled: checked => root.userEdited(checked)
            }
        }
    }
    Component {
        id: selectField
        Column {
            width: field.width
            spacing: Theme.spacingXS
            property alias control: dropdown
            Title { width: parent.width }
            StyledText { width: parent.width; visible: text !== ""; text: root.description; color: Theme.surfaceVariantText; font.pixelSize: Theme.fontSizeSmall; wrapMode: Text.WordWrap }
            // Every choice in view as a chip, the current one filled: one click, no menu to open.
            Flow {
                id: dropdown
                width: parent.width
                spacing: Theme.spacingXS
                Accessible.role: Accessible.RadioButton
                Accessible.name: root.label
                Accessible.description: root.description
                readonly property var optionValues: root.choices.map(option => String(option.value))
                readonly property string currentValue: String(root.value)
                // Kept for keyboard and test use: pick by index, then confirm.
                property int selectedIndex: optionValues.indexOf(currentValue)
                function selectCurrent() { const v = root.choices[selectedIndex]?.value; if (v !== undefined && String(v) !== currentValue) root.userEdited(v); }
                Repeater {
                    model: root.choices
                    Rectangle {
                        id: chip
                        required property var modelData
                        required property int index
                        readonly property bool chosen: String(modelData.value) === dropdown.currentValue
                        width: chipLabel.implicitWidth + 32
                        height: 38
                        radius: height / 2
                        color: chosen ? Theme.primary : chipMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh
                        Behavior on color { enabled: !DC.Style.reduceMotion; ColorAnimation { duration: 180 } }
                        activeFocusOnTab: true
                        Accessible.role: Accessible.RadioButton
                        Accessible.name: modelData.label
                        Accessible.checked: chosen
                        Keys.onReturnPressed: { dropdown.selectedIndex = index; dropdown.selectCurrent(); }
                        Keys.onSpacePressed: { dropdown.selectedIndex = index; dropdown.selectCurrent(); }
                        border.width: activeFocus ? 2 : 0
                        border.color: Theme.primary
                        StyledText {
                            id: chipLabel
                            anchors.centerIn: parent
                            text: chip.modelData.label
                            font.weight: chip.chosen ? Font.Bold : Font.Medium
                            color: chip.chosen ? Theme.onPrimary : Theme.surfaceText
                        }
                        MouseArea {
                            id: chipMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: { dropdown.selectedIndex = chip.index; dropdown.selectCurrent(); }
                        }
                    }
                }
            }
        }
    }
    Component {
        id: textField
        Column {
            width: field.width
            spacing: Theme.spacingXS
            property alias control: input
            Title { width: parent.width }
            StyledText { width: parent.width; visible: text !== ""; text: root.description; color: Theme.surfaceVariantText; font.pixelSize: Theme.fontSizeSmall; wrapMode: Text.WordWrap }
            DTextField {
                id: input
                width: parent.width
                placeholderText: root.placeholder
                maximumLength: root.maximumLength
                showClearButton: true
                Accessible.name: root.label
                Accessible.description: root.description
                // Typing stays local; the value is saved once, when editing ends.
                Binding on text { value: String(root.value ?? ""); when: !input.inputFocused }
                function commit() { var next = input.text.trim(); if (next !== String(root.value ?? "")) root.userEdited(next); }
                onEditingFinished: commit()
                onCleared: commit()
            }
        }
    }
    Component {
        id: sliderField
        Column {
            width: field.width
            spacing: Theme.spacingXS
            property alias control: slider
            Row {
                width: parent.width
                spacing: Theme.spacingS
                Title { width: Math.max(0,parent.width-output.implicitWidth-parent.spacing) }
                StyledText { id: output; anchors.verticalCenter: parent.verticalCenter; text: root.value + root.unit; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.Bold; color: Theme.surfaceText }
            }
            StyledText { width: parent.width; visible: text !== ""; text: root.description; color: Theme.surfaceVariantText; font.pixelSize: Theme.fontSizeSmall; wrapMode: Text.WordWrap }
            DSlider {
                id: slider
                width: parent.width
                height: Math.max(48,handleHeight + Theme.spacingXS)
                minimum: root.minimum
                maximum: root.maximum
                unit: root.unit
                wheelEnabled: false
                upDownKeysStep: false
                Accessible.name: root.label
                Accessible.description: root.description
                property int lastPublished: Number(root.value)
                Connections {
                    target: root
                    function onValueChanged() { slider.lastPublished = Number(root.value); }
                }
                // A drag writes once when it ends; every step of the drag stays local.
                function publish(value) {
                    if (slider.lastPublished === value) return;
                    slider.lastPublished = value;
                    root.userEdited(value);
                }
                Binding on value { value: Number(root.value); when: !slider.isDragging }
                onSliderValueChanged: value => { if (!slider.isDragging) slider.publish(value); }
                onSliderDragFinished: value => slider.publish(value)
            }
        }
    }
}
