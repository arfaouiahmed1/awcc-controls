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
            DDropdown {
                id: dropdown
                width: parent.width
                // In DDropdown, showLabel:false also hides the selected value.
                // Empty built-in labels retain a compact, readable value trigger.
                showLabel: true
                dropdownWidth: width
                triggerHeight: Math.max(48,Theme.buttonHeightXS)
                options: root.choices.map(option => option.label)
                optionValues: root.choices.map(option => option.value)
                text: ""
                focusPolicy: Qt.StrongFocus
                Accessible.name: root.label
                Accessible.description: root.description
                downKeyOpens: false
                menuBlurEnabled: false
                Binding on currentValue { value: String(root.value) }
                onValueChanged: value => { if (optionValues.indexOf(value) >= 0) root.userEdited(value); }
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
