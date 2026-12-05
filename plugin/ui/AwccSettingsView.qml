import QtQuick
import QtQuick.Shapes
import qs.Common
import qs.DCommon.Common as DC
import qs.DCommon.Widgets
import "../Presentation.js" as Presentation
import "." as Local

Item {
    id: root
    property var settings: ({})
    property var service: null
    property string instanceId: ""
    property bool editingEnabled: true
    property bool paused: false
    property string category: instanceId ? "desktop" : "panel"
    // Fan-pill plugins show only their own page, not the whole Dell settings tree.
    property bool fixedCategory: false
    property string keybindProvider: ""
    property string heading: "AWCC Controls"
    signal settingEdited(string key, var value)
    signal addFanPairRequested()
    signal addCombinedWidgetRequested()
    signal addExtraWidgetsRequested()
    readonly property var options: Presentation.options(settings,DC.Style.densityLevel < 0)
    readonly property bool narrow: width < Theme.fontSizeMedium * 36
    readonly property real previewWidth: narrow ? width : Math.max(180,width*0.35)
    readonly property bool motionOk: !paused && !DC.Style.reduceMotion
    readonly property var sectionIcons: ({"Appearance & layout": "palette", "Telemetry cards": "monitoring", "Header & controls": "title",
        "Mode chip": "toolbar", "Pop-ups": "notifications", "Layout": "view_quilt", "What to show": "visibility",
        "Visibility": "hide_source", "Widget": "widgets", "Readouts": "speed", "Style": "format_paint", "Interaction": "touch_app"})
    readonly property var sectionShapes: ["cookie6", "clover4", "softBurst", "puffy", "cookie9", "gem", "flower"]
    readonly property var accentChoices: [{label:"Primary",value:"primary"},{label:"Secondary",value:"secondary"},{label:"Tertiary",value:"tertiary"}]
    // Only options that still do something for the current choices are listed.
    function relevant(key) {
        var o = options;
        switch (key) {
        case "fanPillAccent": return o.fanPillShowIcon;
        case "sensor": return (settings.kind ?? "fan") === "fan";
        case "fanPillHideBelow": return o.fanPillAutoHide === "cool";
        case "fanPillTrendMetric": return o.fanPillTrend;
        case "fanPillIcons": return o.fanPillShowLabel || (o.fanPillShowUnit && o.fanPillShowRpm) || o.fanPillTemperature || o.fanPillShowUsage;
        case "fanPillShowUnit": return o.fanPillShowRpm;
        case "fanPillMirrorStyle": return o.fanPillMirrorCpu || o.fanPillMirrorGpu;
        case "fanPillSeparator": return [o.fanPillShowIcon || o.fanPillShowLabel, o.fanPillShowRpm, o.fanPillTemperature, o.fanPillShowUsage, o.fanPillTrend].filter(function(v) { return v; }).length >= 2;
        default: return true;
        }
    }
    // Fields of the current page that apply to the current choices (what a user can see).
    readonly property var fields: displayItems.filter(function(f) { return f.kind === "header" || relevant(f.key); })
    // Every row of the page with section headers inserted. It changes only with the page, never with a value,
    // so editing a setting hides or shows rows instead of rebuilding the control that is being used.
    readonly property var displayItems: {
        var all = definitions(category, instanceId), out = [], lastSection = "";
        for (var i = 0; i < all.length; i++) {
            var item = all[i];
            if (item.kind !== "header" && item.section && item.section !== lastSection) {
                out.push({kind: "header", label: item.section});
                lastSection = item.section;
            }
            out.push(item);
        }
        return out;
    }
    // True when no visible row sits between this one and its section edge, so the grouped corners stay right.
    function groupEdge(index, step) {
        for (var j = index + step; j >= 0 && j < displayItems.length; j += step) {
            var item = displayItems[j];
            if (item.kind === "header") return true;
            if (relevant(item.key)) return false;
        }
        return true;
    }
    implicitHeight: body.implicitHeight
    height: implicitHeight

    function definitions(category, instance) {
        if (category === "panel") return [
            {section:"Appearance & layout",key:"accentRole",label:"Instrument accent",description:"Use a colour role from your current Dux theme.",kind:"select",choices:accentChoices},
            {section:"Appearance & layout",key:"mainReading",label:"Main reading",description:"Temperature or fan speed takes the large type; the other stays underneath.",kind:"select",choices:[{label:"Temperature",value:"temperature"},{label:"Fan speed",value:"rpm"}]},
            {section:"Appearance & layout",key:"panelGraph",label:"Graph",description:"What the line beside the big reading draws.",kind:"select",choices:[{label:"Temperature",value:"temperature"},{label:"Fan speed",value:"rpm"},{label:"Off",value:"off"}]},
            {section:"Appearance & layout",key:"temperatureUnit",label:"Temperature unit",description:"Celsius or Fahrenheit everywhere: bar fans, panel and desktop fans.",kind:"select",choices:[{label:"Celsius (°C)",value:"C"},{label:"Fahrenheit (°F)",value:"F"}]},
            {section:"Appearance & layout",key:"panelWidth",label:"Panel width",description:"Preferred popout width, clamped to the available screen.",kind:"slider",minimum:740,maximum:960,unit:" px"},
            {section:"Appearance & layout",key:"densityMode",label:"Panel density",description:"Follow Dux or pick a density for this panel only.",kind:"select",choices:[{label:"Follow Dux",value:"host"},{label:"Comfortable",value:"comfortable"},{label:"Compact",value:"compact"}]},
            {section:"Appearance & layout",key:"typeEmphasis",label:"Type style",description:"Heavy, wide sensor names with light numbers, or plainer headings.",kind:"select",choices:[{label:"Expressive",value:"expressive"},{label:"Restrained",value:"restrained"}]},
            {section:"Appearance & layout",key:"fanAnimation",label:"Spinning fans",description:"Fans in the panel, bar and desktop turn at their measured speed. They stop when covered, idle, or with reduced motion."},
            {section:"Telemetry cards",key:"showPowerLine",label:"Power and VRAM",description:"Show package/GPU power and graphics memory use."},
            {section:"Telemetry cards",key:"showIgpu",label:"Integrated GPU",description:"Show the built-in GPU's load, clock and power on the GPU tab, where the laptop has one."},
            {section:"Telemetry cards",key:"showGpuUtilization",label:"GPU load and clock",description:"Show how busy the graphics card is and its clock speed."},
            {section:"Telemetry cards",key:"showCpuDetails",label:"CPU load, clock and memory",description:"Show CPU usage, average clock speed and memory in use on the CPU tab."},
            {section:"Telemetry cards",key:"showTccChip",label:"Thermal limit",description:"Show the active CPU temperature wall (TCC target). This does not change it."},
            {section:"Telemetry cards",key:"showBoardTemps",label:"Board temperatures",description:"Show the voltage regulator, VRAM, ambient and battery sensors, where the laptop has them."},
            {section:"Header & controls",key:"deviceName",label:"Device name",description:"The panel title. Leave it empty to use the model your laptop reports.",kind:"text"},
            {section:"Header & controls",key:"showLogo",label:"Alienware logo",description:"Show the Alienware logo next to the title, in black or white to match the theme."},
            {section:"Header & controls",key:"showTurboControls",label:"CPU turbo controls",description:"Show manual Off / Efficient / Full controls. Hiding them never changes policy."},
            {section:"Header & controls",key:"showTurboChip",label:"Turbo status",description:"Show the confirmed turbo policy alongside the readings."},
            {section:"Header & controls",key:"showEyebrow",label:"Live status",description:"Mode, power draw and battery next to the panel title."}
        ];
        if (category === "fan") {
            var showChips = [{key:"fanPillShowIcon",label:"Fan icon"},{key:"fanPillShowLabel",label:"Name"},{key:"fanPillShowRpm",label:"Speed"},
                {key:"fanPillShowUnit",label:"RPM unit"},{key:"fanPillTemperature",label:"Temperature"},{key:"fanPillShowUsage",label:"Usage"},{key:"fanPillTrend",label:"Trend line"}];
            return [
                {kind:"header",label:"Layout"},
                {kind:"chips",key:"mirror",label:"Mirror",description:"Flip a pill left to right, on the bar and the desktop.",chips:[{key:"fanPillMirrorCpu",label:"CPU pill"},{key:"fanPillMirrorGpu",label:"GPU pill"}]},
                {key:"fanPillMirrorStyle",label:"Mirror style",description:"What mirroring flips on mirrored pills.",kind:"select",choices:[{label:"Full mirror (order & icons)",value:"full"},{label:"Icons & fan side only",value:"icons"},{label:"Reading order only",value:"order"}]},
                {key:"fanPillSeparator",label:"Separator",description:"A dot between readings, separate boxes like the clock and date, or nothing.",kind:"select",choices:[{label:"Dot",value:"dot"},{label:"Separate boxes",value:"boxes"},{label:"None",value:"none"}]},
                {key:"fanPillIcons",label:"Icons instead of text",description:"Chip, card, gauge and thermometer icons replace the names and units."},
                {key:"fanPillAccent",label:"Fan icon colour",description:"Theme colour role used for the fan icon.",kind:"select",choices:accentChoices},
                {kind:"header",label:"What to show"},
                {kind:"chips",key:"show",label:"In each pill",description:"Pick what each pill shows. With nothing picked, the fan icon stays.",chips:showChips},
                {key:"fanPillTrendMetric",label:"Trend line follows",description:"What the little line draws.",kind:"select",choices:[{label:"Temperature",value:"temperature"},{label:"Fan speed",value:"rpm"}]},
                {key:"fanPillIgpu",label:"Integrated GPU while asleep",description:"While the NVIDIA card sleeps, the GPU pill shows the built-in GPU's load next to the moon."},
                {kind:"header",label:"Visibility"},
                {key:"fanPillAutoHide",label:"Auto-hide",description:"Hide a pill while its fan is stopped or the chip is cool. It comes back when the fan spins up or the temperature rises.",kind:"select",choices:[{label:"Always show",value:"off"},{label:"While the fan is stopped",value:"idle"},{label:"While cool",value:"cool"}]},
                {key:"fanPillHideBelow",label:"Cool means below",description:"Set in °C. The pill returns 3 °C above this, so it does not flicker.",kind:"slider",minimum:30,maximum:80,unit:" °C"}
            ];
        }
        if (category === "desktop") {
            var result=[];
            if (instance) result.push({section:"Widget",key:"kind",label:"Shows",description:"What this desktop widget shows.",kind:"select",choices:[{label:"Fan",value:"fan"},{label:"History, last 30 minutes",value:"history"},{label:"Mode switcher",value:"modes"},{label:"Power draw",value:"power"}]});
            if (instance) result.push({section:"Widget",key:"sensor",label:"Sensor",description:"Choose CPU, GPU, or a combined CPU + GPU dual card for this desktop instance.",kind:"select",choices:[{label:"CPU",value:"cpu"},{label:"GPU",value:"gpu"},{label:"CPU + GPU (Combined)",value:"both"}]});
            result.push(
                {section:"Readouts",key:"desktopMainReading",label:"Main reading",description:"Show fan RPM or temperature as the large headline figure on desktop widgets.",kind:"select",choices:[{label:"Fan speed (RPM)",value:"rpm"},{label:"Temperature",value:"temperature"}]},
                {section:"Readouts",key:"desktopShowTemperature",label:"Secondary reading",description:"Keep temperature underneath measured fan RPM."},
                {section:"Readouts",key:"desktopShowTrend",label:"Sparkline trend",description:"Draw a compact live trend line at the bottom of wider desktop cards."},
                {section:"Readouts",key:"desktopShowChip",label:"Usage & power chip",description:"Show live utilization and wattage in the open corner when space allows."},
                {section:"Style",key:"desktopFanAccent",label:"Fan accent",description:"Use a separate theme role for desktop instruments.",kind:"select",choices:accentChoices},
                {section:"Style",key:"desktopBackgroundOpacity",label:"Background opacity",description:"Fade the background; labels and dials keep a readable backing.",kind:"slider",minimum:0,maximum:100,unit:"%"},
                {section:"Interaction",key:"desktopClickAction",label:"Click action",description:"Open the panel when you click a desktop widget, or do nothing.",kind:"select",choices:[{label:"Open the panel",value:"panel"},{label:"Nothing",value:"none"}]});
            return result;
        }
        if (category === "bar") return [
            {section:"Mode chip",key:"barDisplay",label:"Bar contents",description:"Keep the confirmed mode as text, an icon, or both.",kind:"select",choices:[{label:"Icon and text",value:"icon_and_text"},{label:"Icon only",value:"icon_only"},{label:"Text only",value:"text_only"}]},
            {section:"Mode chip",key:"barModeExtra",label:"Extra next to the mode",description:"Add the turbo state and/or the active CPU power limit (watts) after the mode name.",kind:"select",choices:[{label:"Nothing",value:"none"},{label:"Turbo state",value:"turbo"},{label:"Power cap",value:"watts"},{label:"Both",value:"both"}]},
            {section:"Mode chip",key:"barPillTextSize",label:"Text size",description:"Scale Dell mode text without changing other bar widgets.",kind:"slider",minimum:75,maximum:150,unit:"%"},
            {section:"Mode chip",key:"showStatusBadge",label:"Status badge",description:"Keep a visible warning or pending indicator when status needs attention."},
            {section:"Pop-ups",key:"osdEnabled",label:"Mode pop-up",description:"Show the on-screen pop-up when the thermal mode changes or Alt+Q presses are queued."},
        ];
        return [];
    }
    function edited(key,value,description) {
        if (!editingEnabled) return;
        settingEdited(key,value);
    }
    Column {
        id: body
        width: parent.width
        spacing: Theme.spacingM
        Row {
            spacing: Theme.spacingM
            Local.ShapeIcon {
                objectName: "headingIcon"
                anchors.verticalCenter: parent.verticalCenter
                mode: root.service?.displayIdentity?.mode ?? ""
                glyph: mode ? "" : "fan"
                size: 44
                color: Theme.primary
            }
            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: root.heading
                font.pixelSize: Theme.fontSizeXXLarge
                font.weight: Font.Bold
                color: Theme.surfaceText
            }
        }
        // Tuning, fans and automatic switching live in the Control Panel; settings here are about how things look.
        Rectangle {
            objectName: "controlPanelLink"
            visible: root.instanceId === "" && typeof root.service?.openControlPanel === "function"
            width: parent.width
            height: linkRow.implicitHeight + Theme.spacingM * 2
            radius: 24
            color: Theme.withAlpha(Theme.primary, 0.12)
            Row {
                id: linkRow
                x: Theme.spacingM; anchors.verticalCenter: parent.verticalCenter
                width: parent.width - Theme.spacingM * 2
                spacing: Theme.spacingM
                StyledText {
                    width: parent.width - openPanel.width - parent.spacing
                    anchors.verticalCenter: parent.verticalCenter
                    text: "CPU tuning, Custom, fan curves, automatic switching and system health are in the Alienware Control Panel."
                    wrapMode: Text.WordWrap
                    color: Theme.surfaceText
                }
                DButton { id: openPanel; text: "Open"; variant: "filled"; anchors.verticalCenter: parent.verticalCenter; onClicked: root.service.openControlPanel() }
            }
        }
        Column {
            objectName: "shortcutsSection"
            visible: root.instanceId === "" && !root.fixedCategory
            width: parent.width
            spacing: Theme.spacingS
            Row {
                spacing: Theme.spacingS
                Local.ShapeIcon { icon: "keyboard"; shape: "cookie6"; size: 30; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter }
                StyledText { text: "Keyboard shortcuts"; font.pixelSize: Theme.fontSizeLarge; font.weight: Font.Bold; color: Theme.surfaceText; anchors.verticalCenter: parent.verticalCenter }
            }
            Local.AwccShortcuts { width: parent.width; editingEnabled: root.editingEnabled; providerOverride: root.keybindProvider }
        }
        StyledText {
            width: parent.width
            visible: !root.editingEnabled
            text: "Read-only here. Open AWCC Controls in Settings → Plugins to edit."
            color: Theme.surfaceVariantText
            font.pixelSize: Theme.fontSizeSmall
            wrapMode: Text.WordWrap
        }
        Column {
            id: categories
            visible: root.instanceId === "" && !root.fixedCategory
            width: parent.width
            spacing: Theme.spacingXS
            // Each page's icon sits on its own M3 shape, like every other icon in the plugin.
            readonly property var choices: [{text:"Panel",value:"panel",glyph:"gauge",shape:"cookie4"},{text:"Bar",value:"bar",icon:"toolbar",shape:"square"},
                {text:"Fans",value:"fan",glyph:"fan",shape:"cookie12"},{text:"Desktop",value:"desktop",icon:"desktop_windows",shape:"slanted"}]
            readonly property real minimum: Math.max.apply(null, choices.map(c => categoryFont.advanceWidth(c.text))) + 30 + Theme.spacingS + Theme.spacingM * 2
            readonly property int columns: width>=minimum*4+spacing*3?4:width>=minimum*2+spacing?2:1
            FontMetrics {id:categoryFont;font.family:DC.Style.fontFor("ui");font.pixelSize:Theme.fontSizeSmall;font.weight:Font.Medium}
            Flow {
                objectName: "categoryTabs"
                width: parent.width
                spacing: Theme.spacingXS
                Repeater {
                    model: categories.choices
                    Rectangle {
                        id: tab
                        required property var modelData
                        required property int index
                        readonly property bool selected: root.category === modelData.value
                        readonly property int rowCells: Math.min(categories.columns, categories.choices.length - Math.floor(index / categories.columns) * categories.columns)
                        objectName: "category-" + modelData.value
                        width: (categories.width - parent.spacing * (rowCells - 1)) / rowCells
                        height: Math.max(48, Theme.buttonHeightXS)
                        radius: selected ? height / 2 : DC.Style.cornerRadiusL
                        Behavior on radius { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                        color: selected ? Theme.secondaryContainer : Theme.surfaceContainer
                        border.width: activeFocus ? 2 : 0
                        border.color: Theme.primary
                        activeFocusOnTab: true
                        Accessible.role: Accessible.PageTab
                        Accessible.name: modelData.text
                        Accessible.checked: selected
                        Keys.onPressed: event => {
                            if (event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { root.category = modelData.value; event.accepted = true; }
                        }
                        Row {
                            anchors.centerIn: parent
                            spacing: Theme.spacingS
                            Local.ShapeIcon {
                                anchors.verticalCenter: parent.verticalCenter
                                glyph: tab.modelData.glyph ?? ""
                                icon: tab.modelData.icon ?? ""
                                shape: tab.modelData.shape
                                size: 30
                                color: tab.selected ? Theme.onSecondaryContainer : Theme.primary
                            }
                            StyledText {
                                anchors.verticalCenter: parent.verticalCenter
                                text: tab.modelData.text
                                font.pixelSize: Theme.fontSizeSmall
                                font.weight: tab.selected ? Font.Bold : Font.Medium
                                color: tab.selected ? Theme.onSecondaryContainer : Theme.surfaceVariantText
                            }
                        }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { tab.forceActiveFocus(Qt.MouseFocusReason); root.category = tab.modelData.value; } }
                    }
                }
            }
        }
        Item {
            width: parent.width
            implicitHeight: root.narrow && previewColumn.visible ? fieldsColumn.height + Theme.spacingL + previewColumn.height : Math.max(fieldsColumn.height, previewColumn.visible ? previewColumn.height : 0)
            height: implicitHeight
            Column {
                id: fieldsColumn
                width: root.narrow || root.category === "tuning" ? parent.width : parent.width - root.previewWidth - Theme.spacingL
                spacing: DC.Style.groupedListGap
                Repeater {
                    model: root.displayItems
                    delegate: Loader {
                        id: fieldLoader
                        required property var modelData
                        required property int index
                        width: fieldsColumn.width
                        visible: modelData.kind === "header" || root.relevant(modelData.key)
                        readonly property bool isFirst: root.groupEdge(index, -1)
                        readonly property bool isLast: root.groupEdge(index, 1)
                        sourceComponent: modelData.kind === "header" ? headerField : modelData.kind === "chips" ? chipsField : rowField
                    Component {
                        id: headerField
                        // Section header: an icon on its own M3 shape and heavy, wide type.
                        Item {
                            width: parent ? parent.width : 0
                            implicitHeight: headerRow.height + (fieldLoader.index === 0 ? 0 : Theme.spacingM) + Theme.spacingXS
                            Row {
                                id: headerRow
                                y: fieldLoader.index === 0 ? 0 : Theme.spacingM
                                spacing: Theme.spacingS
                                Local.ShapeIcon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    icon: root.sectionIcons[fieldLoader.modelData.label] ?? "tune"
                                    shape: root.sectionShapes[fieldLoader.index % root.sectionShapes.length]
                                    size: 30
                                    glyphScale: 0.56
                                    color: Theme.primary
                                }
                                StyledText {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: fieldLoader.modelData.label
                                    font.pixelSize: Theme.fontSizeMedium
                                    font.weight: Font.Black
                                    font.variableAxes: ({wght: 850, wdth: 110})
                                    color: Theme.surfaceText
                                }
                            }
                        }
                    }
                    Component {
                        id: chipsField
                        Local.AwccChipRow {
                            label: fieldLoader.modelData.label
                            description: fieldLoader.modelData.description ?? ""
                            chips: fieldLoader.modelData.chips.filter(c => root.relevant(c.key))
                            values: root.options
                            first: fieldLoader.isFirst
                            last: fieldLoader.isLast
                            enabled: root.editingEnabled
                            onToggled: (key, value) => root.edited(key, value, fieldLoader.modelData.description ?? "")
                        }
                    }
                    Component {
                        id: rowField
                        Local.AwccSettingRow {
                            settingKey: fieldLoader.modelData.key
                            label: fieldLoader.modelData.label
                            description: fieldLoader.modelData.description
                            kind: fieldLoader.modelData.kind ?? "toggle"
                            choices: fieldLoader.modelData.choices ?? []
                            minimum: fieldLoader.modelData.minimum ?? 0
                            maximum: fieldLoader.modelData.maximum ?? 100
                            unit: fieldLoader.modelData.unit ?? ""
                            placeholder: settingKey === "deviceName" ? Presentation.panelTitle({}, root.service?.snapshot?.device_model) : ""
                            value: settingKey === "sensor" ? (root.settings.sensor ?? "cpu") : settingKey === "kind" ? (root.settings.kind ?? "fan") : root.options[settingKey]
                            first: fieldLoader.isFirst
                            last: fieldLoader.isLast
                            enabled: root.editingEnabled
                            onUserEdited: value => root.edited(settingKey,value,description)
                        }
                    }
                    }
                }
                StyledText {
                    visible: root.category === "desktop" && root.instanceId === ""
                    width: parent.width
                    topPadding: Theme.spacingM
                    bottomPadding: Theme.spacingXXS
                    text: "Add to desktop"
                    font.pixelSize: Theme.fontSizeSmall
                    font.weight: Font.Bold
                    color: Theme.primary
                    Behavior on color { enabled: root.motionOk; DC.DColorAnim {} }
                }
                DButton {
                    objectName: "addFanPair"
                    visible: root.category === "desktop" && root.instanceId === ""
                    width: parent.width
                    maximumWidth: width
                    buttonHeight: Math.max(48,Theme.buttonHeightS)
                    wrapText: true
                    text: "Add CPU and GPU fans"
                    iconName: "add"
                    enabled: root.editingEnabled
                    onClicked: root.addFanPairRequested()
                }
                DButton {
                    objectName: "addCombinedWidget"
                    visible: root.category === "desktop" && root.instanceId === ""
                    width: parent.width
                    maximumWidth: width
                    buttonHeight: Math.max(48,Theme.buttonHeightS)
                    wrapText: true
                    variant: "tonal"
                    text: "Add combined CPU + GPU card"
                    iconName: "dashboard"
                    enabled: root.editingEnabled
                    onClicked: root.addCombinedWidgetRequested()
                }
                DButton {
                    objectName: "addExtraWidgets"
                    visible: root.category === "desktop" && root.instanceId === ""
                    width: parent.width
                    maximumWidth: width
                    buttonHeight: Math.max(48,Theme.buttonHeightS)
                    wrapText: true
                    variant: "tonal"
                    text: "Add history, mode and power cards"
                    iconName: "add_chart"
                    enabled: root.editingEnabled
                    onClicked: root.addExtraWidgetsRequested()
                }
            }
            // Preview in a hero card: a large, faint M3 shape sits behind the live sample.
            Rectangle {
                id: previewColumn
                objectName: "previewCard"
                visible: root.category !== "tuning"
                x: root.narrow ? 0 : parent.width - width
                y: root.narrow ? fieldsColumn.height + Theme.spacingL : 0
                width: root.previewWidth
                height: previewBody.implicitHeight + Theme.spacingM * 2
                radius: DC.Style.cornerRadiusXL
                color: Theme.surfaceContainer
                clip: true
                DMaterialShape {
                    width: parent.width * 0.9; height: width
                    x: parent.width * 0.35; y: -parent.width * 0.3
                    shape: root.sectionShapes[["panel", "bar", "fan", "desktop"].indexOf(root.category) + 1] ?? "cookie9"
                    color: Theme.withAlpha(Theme.primary, Theme.isLightMode ? 0.07 : 0.1)
                    rotation: 18
                }
                Column {
                    id: previewBody
                    x: Theme.spacingM; y: Theme.spacingM
                    width: parent.width - Theme.spacingM * 2
                    spacing: Theme.spacingS
                    StyledText { text: "Preview"; color: Theme.surfaceVariantText; font.pixelSize: Theme.fontSizeSmall; font.weight: Font.Bold }
                    Loader {
                        id: preview
                        width: parent.width
                        height: item?.implicitHeight ?? 0
                        active: root.visible
                        sourceComponent: root.category === "fan" ? fanPreview : root.category === "desktop" ? desktopPreview : root.category === "bar" ? barPreview : instrumentPreview
                    }
                }
            }
        }
    }
    Component {
        id: instrumentPreview
        Column {
            width: preview.width
            spacing: Theme.spacingS
            Local.AwccInstrument {
                objectName: "settingsInstrument"
                width: parent.width
                miniature: true
                sensor: "cpu"
                rpm: root.service?.sensorNumber("cpu_rpm") ?? null
                temperature: root.service?.sensorNumber("cpu_temp") ?? null
                mainReading: root.options.mainReading
                typeEmphasis: root.options.typeEmphasis
                accentRole: root.options.accentRole
                motionEnabled: root.motionOk && root.options.fanAnimation
                temperatureUnit: root.options.temperatureUnit
            }
        }
    }
    Component {
        id: desktopPreview
        Column {
            id: deskPreviewCol
            width: preview.width
            spacing: Theme.spacingS
            readonly property var sensorsList: root.instanceId
                ? (root.settings.sensor === "both" ? ["cpu", "gpu"] : [root.settings.sensor === "gpu" ? "gpu" : "cpu"])
                : ["cpu", "gpu"]
            Repeater {
                model: deskPreviewCol.sensorsList
                Local.AwccInstrument {
                    required property string modelData
                    readonly property var rpmVal: root.service?.sensorNumber(modelData + "_rpm") ?? null
                    readonly property var tempVal: root.service?.sensorNumber(modelData + "_temp") ?? null
                    width: preview.width
                    miniature: true
                    sensor: modelData
                    mirrored: Presentation.fanMirrored(root.settings, sensor)
                    rpm: rpmVal
                    maxRpm: root.service?.sensorNumber(modelData + "_max_rpm") ?? null
                    temperature: tempVal
                    asleep: modelData === "gpu" && (root.service?.gpuAsleep ?? false)
                    mainReading: root.options.desktopMainReading
                    typeEmphasis: root.options.typeEmphasis
                    accentRole: root.options.desktopFanAccent
                    backgroundOpacity: root.options.desktopBackgroundOpacity / 100
                    showTemperature: root.options.desktopShowTemperature
                    motionEnabled: false
                    temperatureUnit: root.options.temperatureUnit
                    showDialArc: true
                    showUsageChip: root.options.desktopShowChip
                    usageLabel: {
                        var pct = root.service?.metricNumber(modelData === "gpu" ? "gpu_utilization_pct" : "cpu_utilization_pct");
                        return typeof pct === "number" && isFinite(pct) && pct >= 0 ? Math.round(pct) + "%" : "";
                    }
                    showTrend: root.options.desktopShowTrend
                }
            }
        }
    }
    Component {
        id: barPreview
        Rectangle {
            width: preview.width
            implicitHeight: Math.max(64,label.implicitHeight+Theme.spacingL*2)
            color: Theme.surfaceContainer
            radius: DC.Style.cornerRadiusL
            readonly property string modeName: root.service?.displayIdentity?.mode ?? "Reading…"
            readonly property string extra: Presentation.modeExtra(root.settings,
                typeof root.service?.metricNumber === "function" ? root.service.metricNumber("power_limit_w") : null,
                root.service?.displayIdentity?.turbo ?? null)
            readonly property string fullText: modeName + (extra !== "" ? "  ·  " + extra : "")
            Row {
                anchors.centerIn: parent
                width: parent.width - Theme.spacingL*2
                spacing: Theme.spacingS
                Local.ModeGlyph {
                    visible: root.options.barDisplay !== "text_only"
                    mode: root.service?.displayIdentity?.mode ?? ""
                    fallback: "mode_fan"
                    filled: !!root.service?.identity
                    size: Theme.iconSizeSmall
                    color: Theme.primary
                    anchors.verticalCenter: parent.verticalCenter
                }
                StyledText {
                    id: label
                    objectName: "previewBarText"
                    visible: root.options.barDisplay !== "icon_only"
                    width: Math.max(0,parent.width-(root.options.barDisplay!=="text_only"?Theme.iconSizeSmall+parent.spacing:0)-badge.width-parent.spacing)
                    text: parent.parent.fullText
                    font.pixelSize: Theme.fontSizeSmall*root.options.barPillTextSize/100
                    font.weight: Font.DemiBold
                    wrapMode: Text.NoWrap
                    elide: Text.ElideRight
                    color: Theme.surfaceText
                    Accessible.name: text
                }
                Item {
                    id: badge
                    visible: root.options.showStatusBadge && !!(root.service?.stale || root.service?.pending)
                    width: visible ? Theme.iconSizeSmall : 0
                    height: Theme.iconSizeSmall
                    anchors.verticalCenter: parent.verticalCenter
                    DIcon { visible: !!root.service?.stale; anchors.centerIn: parent; name: "warning"; size: Theme.iconSizeSmall; color: Theme.error }
                    Local.PendingGlyph { visible: !root.service?.stale; anchors.centerIn: parent; size: Theme.iconSizeSmall; color: Theme.primary }
                }
            }
        }
    }
    Component {
        id: fanPreview
        Column {
            id: fanPreviewCol
            width: preview.width
            spacing: Theme.spacingS
            Repeater {
                model: ["cpu","gpu"]
                Rectangle {
                    id: pill
                    required property string modelData
                    readonly property color accent: root.options.fanPillAccent === "secondary" ? Theme.secondary
                        : root.options.fanPillAccent === "tertiary" ? Theme.tertiary : Theme.primary
                    readonly property bool boxes: root.options.fanPillSeparator === "boxes"
                    readonly property bool icons: root.options.fanPillIcons
                    readonly property bool mirrorIcons: Presentation.fanMirrorIcons(root.settings, modelData)
                    readonly property bool asleep: modelData === "gpu" && (root.service?.gpuAsleep ?? false)
                    readonly property real rpmNow: root.service?.sensorNumber(modelData + "_rpm") ?? -1
                    readonly property real tempNow: root.service?.sensorNumber(modelData + "_temp") ?? -1
                    readonly property color textCol: Theme.surfaceText
                    readonly property color iconCol: Theme.surfaceText
                    // Honest sample: the trend in the preview is a gentle demonstration, not data.
                    readonly property var sample: [52, 53, 55, 54, 57, 59, 58, 60, 62, 61, 63]
                    width: preview.width
                    height: 48
                    radius: DC.Style.cornerRadiusL
                    color: Theme.surfaceContainer
                    clip: true
                    Row {
                        anchors.centerIn: parent
                        visible: pill.asleep
                        spacing: 5
                        DIcon { name: "bedtime"; size: Theme.iconSizeSmall; color: pill.accent; anchors.verticalCenter: parent.verticalCenter }
                        StyledText { text: "GPU asleep"; font.pixelSize: Theme.fontSizeSmall; color: Theme.surfaceVariantText; anchors.verticalCenter: parent.verticalCenter }
                    }
                    Row {
                        id: previewRow
                        visible: !pill.asleep
                        anchors.centerIn: parent
                        spacing: pill.boxes ? Theme.spacingXS : pill.icons ? Theme.spacingS : Theme.spacingXS
                        scale: implicitWidth > pill.width - Theme.spacingM ? Math.max(0.55, (pill.width - Theme.spacingM) / implicitWidth) : 1
                        Repeater {
                            model: Presentation.fanLayout(root.settings, pill.modelData)
                            delegate: Item {
                                id: previewEntry
                                required property var modelData
                                readonly property bool isDot: !!modelData.dot
                                anchors.verticalCenter: parent.verticalCenter
                                width: isDot ? previewDot.implicitWidth : previewBox.width
                                height: isDot ? previewDot.implicitHeight : previewBox.height
                                StyledText {
                                    id: previewDot
                                    visible: previewEntry.isDot
                                    text: "·"
                                    font.pixelSize: Theme.fontSizeSmall
                                    color: Theme.surfaceVariantText
                                    anchors.centerIn: parent
                                }
                                Rectangle {
                                    id: previewBox
                                    visible: !previewEntry.isDot
                                    height: 32
                                    width: previewEntry.isDot ? 0 : groupRow.implicitWidth + (pill.boxes ? Theme.spacingM * 2 : 0)
                                    radius: height / 2
                                    color: pill.boxes ? Theme.surfaceContainerHigh : "transparent"
                                    Row {
                                        id: groupRow
                                        anchors.centerIn: parent
                                        spacing: pill.icons ? 3 : Theme.spacingXS
                                        Repeater {
                                            model: previewEntry.isDot ? [] : previewEntry.modelData.tokens
                                            delegate: Loader {
                                                required property string modelData
                                                anchors.verticalCenter: parent.verticalCenter
                                                sourceComponent: modelData === "rotor" ? rotorPart : modelData === "label" ? labelPart : modelData === "rpm" ? rpmPart : modelData === "unit" ? unitPart : modelData === "trend" ? trendPart : modelData === "usage" ? usagePart : tempPart
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                    Component {
                        id: rotorPart
                        Local.BarGlyph {
                            name: "fan"; size: Theme.iconSizeSmall
                            color: pill.accent
                        }
                    }
                    Component { id: labelPart; Item { implicitWidth: pill.icons ? Theme.iconSizeSmall : lt.implicitWidth; implicitHeight: pill.icons ? Theme.iconSizeSmall : lt.implicitHeight
                        BarGlyph { visible: pill.icons; name: pill.modelData === "gpu" ? "card" : "chip"; size: Theme.iconSizeSmall; color: pill.iconCol }
                        StyledText { id: lt; visible: !pill.icons; text: pill.modelData === "gpu" ? "GPU" : "CPU"; font.weight: Font.DemiBold; font.pixelSize: Theme.fontSizeSmall; color: pill.textCol } } }
                    Component { id: rpmPart; StyledText { text: pill.rpmNow >= 0 ? String(Math.round(pill.rpmNow)) : "–"; font.pixelSize: Theme.fontSizeSmall; font.features: ({tnum:1}); color: pill.textCol } }
                    Component { id: unitPart; Item { implicitWidth: pill.icons ? Theme.iconSizeSmall : ut.implicitWidth; implicitHeight: pill.icons ? Theme.iconSizeSmall : ut.implicitHeight
                        BarGlyph { visible: pill.icons; name: "gauge"; size: Theme.iconSizeSmall; color: pill.iconCol }
                        StyledText { id: ut; visible: !pill.icons; text: "RPM"; font.pixelSize: Theme.fontSizeSmall; color: pill.textCol } } }
                    Component { id: tempPart; Row { spacing: 3; layoutDirection: pill.mirrorIcons ? Qt.RightToLeft : Qt.LeftToRight
                        BarGlyph { visible: pill.icons; name: "thermo"; size: Theme.iconSizeSmall; color: pill.iconCol; anchors.verticalCenter: parent.verticalCenter }
                        StyledText { text: Presentation.tempText(pill.tempNow, root.settings, !pill.icons); font.pixelSize: Theme.fontSizeSmall; font.features: ({tnum:1}); color: pill.textCol; anchors.verticalCenter: parent.verticalCenter } } }
                    Component { id: usagePart; Row { spacing: 3; layoutDirection: pill.mirrorIcons ? Qt.RightToLeft : Qt.LeftToRight
                        BarGlyph { visible: pill.icons; name: pill.modelData === "gpu" ? "card" : "chip"; size: Theme.iconSizeSmall; color: pill.iconCol; anchors.verticalCenter: parent.verticalCenter }
                        StyledText { text: Presentation.usageText(pill.modelData === "gpu" ? (root.service?.metricNumber("gpu_utilization_pct") ?? null) : (root.service?.metricNumber("cpu_utilization_pct") ?? null)); font.pixelSize: Theme.fontSizeSmall; font.features: ({tnum:1}); color: pill.textCol; anchors.verticalCenter: parent.verticalCenter } } }
                    Component { id: trendPart; Item { id: trendBox; implicitWidth: 56; implicitHeight: 18
                        readonly property string d: Presentation.sparkPath(Presentation.sparkPoints(pill.sample, 56, 18, 3, 3, 6))
                        Shape { anchors.fill: parent; preferredRendererType: Shape.CurveRenderer
                            ShapePath { fillColor: "transparent"; strokeColor: pill.accent; strokeWidth: 2; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin; PathSvg { path: trendBox.d } } } } }
                }
            }
        }
    }
}
