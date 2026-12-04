import QtQuick
import qs.Common
import qs.DCommon.Common as DC
import qs.DCommon.Widgets

Grid {
    id: root
    required property var service
    readonly property var identity: service?.displayIdentity ?? null
    readonly property int currentIndex: ["off","efficient","full"].indexOf(identity?.turbo)
    readonly property bool fullAllowed: service?.canAct ?? false
    readonly property bool arrowKeysSelect: false
    readonly property real segmentMinimum: measure.advanceWidth("Efficient") + Theme.iconSize + Theme.spacingM*2 + Theme.spacingS
    columns: width >= segmentMinimum*3+spacing*2 ? 3 : width >= segmentMinimum*2+spacing ? 2 : 1
    spacing: Theme.spacingXS
    height: implicitHeight
    function requestFocus(backwards,reason) { focusSegment(Math.max(0,currentIndex)); }
    function focusSegment(index) {
        var target=buttons.itemAt(Math.max(0,Math.min(2,index)));
        if(target?.enabled)target.forceActiveFocus(Qt.TabFocusReason);
    }
    FontMetrics {id:measure;font.family:DC.Style.fontFor("ui");font.pixelSize:Theme.fontSizeSmall;font.weight:Font.Medium}
    Repeater {
        id:buttons
        model:[
            {text:"Off",value:"off",tip:"Disable CPU turbo boost (base clocks)"},
            {text:"Efficient",value:"efficient",tip:"Cap boost clocks at 78% for quiet efficiency"},
            {text:"Full",value:"full",tip:"Full 100% CPU boost (protected by silicon TCC wall)"}
        ]
        DButton {
            required property var modelData
            required property int index
            width:(root.width-root.spacing*(root.columns-1))/root.columns
            maximumWidth:width
            horizontalPadding:Theme.spacingM
            buttonHeight:Math.max(40,Theme.fontSizeMedium*2.1)
            text:modelData.text
            shape:checked?"round":"square"
            variant:"tonal"
            backgroundColor:checked?Theme.secondaryContainer:Theme.surfaceContainer
            textColor:checked?Theme.onSecondaryContainer:Theme.surfaceVariantText
            checkable:true
            checked:root.currentIndex===index
            enabled:root.service?.canAct??false
            tooltipText:modelData.tip
            onClicked:{if(enabled)root.service.act("turbo",modelData.value);}
        }
    }
}
