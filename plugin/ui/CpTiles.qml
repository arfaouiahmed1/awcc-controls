import QtQuick
import qs.Common
import qs.DCommon.Widgets

// Tiles in even columns about 200 px wide; hidden tiles take no room.
Flow {
    id: root
    spacing: Theme.spacingS
    property color ink: Theme.surfaceText
    readonly property int columns: Math.max(1, Math.floor((width + spacing) / (200 + spacing)))
    readonly property real cell: (width - spacing * (columns - 1)) / columns
    // Tiles share the columns evenly; a short last row stretches across the full width, so no cell is left empty.
    function fit() {
        var shown = [];
        for (var c of children) if ("ink" in c) { c.ink = ink; if (c.visible) shown.push(c); }
        var rest = shown.length % columns;
        for (var i = 0; i < shown.length; i++)
            shown[i].width = rest && i >= shown.length - rest ? (width - spacing * (rest - 1)) / rest : cell;
    }
    onWidthChanged: fit()
    onCellChanged: fit()
    onInkChanged: fit()
    onChildrenChanged: fit()
}
