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
    property var instanceMotionMode: null
    property bool editingEnabled: true
    property bool paused: false
    property string category: instanceId ? "desktop" : "panel"
    // Fan-pill plugins show only their own page, not the whole Dell settings tree.
    property bool fixedCategory: false
    property string heading: "Make it yours."
    property string notice: "Change an option to see its effect. Previews use measured readings when available."
    signal settingEdited(string key, var value)
    signal addFanPairRequested()
    signal addCombinedWidgetRequested()
    readonly property var options: Presentation.options(settings,DC.Style.densityLevel < 0)
    readonly property bool narrow: width < Theme.fontSizeMedium * 36
    readonly property real previewWidth: narrow ? width : Math.max(180,width*0.35)
    readonly property bool motionOk: !paused && options.motionMode !== "reduced" && !DC.Style.reduceMotion
    readonly property bool desktopMotionOk: !paused && !DC.Style.reduceMotion
        && Presentation.desktopMotion(options,instanceId ? instanceMotionMode : null) !== "reduced"
    readonly property var accentChoices: [{label:"Primary",value:"primary"},{label:"Secondary",value:"secondary"},{label:"Tertiary",value:"tertiary"}]
    // Only options that still do something for the current choices are listed.
    function relevant(key) {
        var o = options;
        switch (key) {
        case "fanPillAccent": return o.fanPillShowIcon;
        case "fanPillRotation": return o.fanPillShowIcon;
        case "fanPillHeat": return o.fanPillTemperature || o.fanPillShowIcon || o.fanPillShowLabel;
        case "fanPillSpeedColor": return o.fanPillShowRpm || o.fanPillShowIcon || o.fanPillShowLabel;
        case "fanPillHeatTarget": return (o.fanPillHeat || o.fanPillSpeedColor) && o.fanPillShowIcon && (o.fanPillShowRpm || o.fanPillTemperature || o.fanPillShowLabel);
        case "colour": return true;
        case "fanPillHideBelow": return o.fanPillAutoHide === "cool";
        case "fanPillTrendMetric": return o.fanPillTrend;
        case "fanPillIcons": return o.fanPillShowLabel || (o.fanPillShowUnit && o.fanPillShowRpm) || o.fanPillTemperature || o.fanPillShowUsage;
        case "fanPillSpin": return o.fanPillShowIcon;
        case "fanPillSpinDirection": return o.fanPillShowIcon && o.fanPillSpin;
        case "fanPillShowUnit": return o.fanPillShowRpm;
        case "ambientMode": return o.fanPillEffect !== "off";
        case "fanPillMirrorStyle": return o.fanPillMirrorCpu || o.fanPillMirrorGpu;
        case "fanPillSeparator": return [o.fanPillShowIcon || o.fanPillShowLabel, o.fanPillShowRpm, o.fanPillTemperature, o.fanPillShowUsage, o.fanPillTrend].filter(function(v) { return v; }).length >= 2;
        default: return true;
        }
    }
    // Editable fields list (kept free of visual-only headers on panel/desktop/bar/motion for programmatic matrices).
    readonly property var fields: definitions(category,instanceId).filter(function(f) { return f.kind === "header" || relevant(f.key); })
    // Grouped display items with section headers inserted automatically whenever `section` changes.
    readonly property var displayItems: {
        var out = [], lastSection = "";
        for (var i = 0; i < fields.length; i++) {
            var item = fields[i];
            if (item.kind !== "header" && item.section && item.section !== lastSection) {
                out.push({kind: "header", label: item.section});
                lastSection = item.section;
            }
            out.push(item);
        }
        return out;
    }
    implicitHeight: body.implicitHeight
    height: implicitHeight

    function definitions(category, instance) {
        if (category === "panel") return [
            {section:"Appearance & layout",key:"accentRole",label:"Instrument accent",description:"Use a colour role from your current Dux theme.",kind:"select",choices:accentChoices},
            {section:"Appearance & layout",key:"mainReading",label:"Main reading",description:"Temperature or fan speed takes the large type; the other stays underneath.",kind:"select",choices:[{label:"Temperature",value:"temperature"},{label:"Fan speed",value:"rpm"}]},
            {section:"Appearance & layout",key:"temperatureUnit",label:"Temperature unit",description:"Celsius or Fahrenheit everywhere: bar fans, panel and desktop fans.",kind:"select",choices:[{label:"Celsius (°C)",value:"C"},{label:"Fahrenheit (°F)",value:"F"}]},
            {section:"Appearance & layout",key:"panelWidth",label:"Panel width",description:"Preferred popout width, clamped to the available screen.",kind:"slider",minimum:740,maximum:960,unit:" px"},
            {section:"Appearance & layout",key:"densityMode",label:"Panel density",description:"Follow Dux or keep a local preference. Your previous compact choice is retained.",kind:"select",choices:[{label:"Follow Dux",value:"host"},{label:"Comfortable",value:"comfortable"},{label:"Compact",value:"compact"}]},
            {section:"Appearance & layout",key:"panelAmbient",label:"Thermal deck ambient",description:"Keep a restrained lava, fire or air accent behind the selected sensor when ambient effects are active."},
            {section:"Telemetry cards",key:"showPowerLine",label:"Power and VRAM",description:"Show package/GPU power and graphics memory use."},
            {section:"Telemetry cards",key:"showGpuUtilization",label:"GPU utilization",description:"Show measured GPU activity beneath the instrument."},
            {section:"Telemetry cards",key:"showTccChip",label:"Thermal limit",description:"Show the active CPU temperature wall (TCC target). This does not change it."},
            {section:"Header & controls",key:"showTurboControls",label:"CPU turbo controls",description:"Show manual Off / Efficient / Full controls. Hiding them never changes policy."},
            {section:"Header & controls",key:"showTurboChip",label:"Turbo status",description:"Show the confirmed turbo policy alongside the readings."},
            {section:"Header & controls",key:"showEyebrow",label:"Model label",description:"Keep the model label alongside Dell G15."}
        ];
        if (category === "fan") {
            var o = options;
            var showChips = [{key:"fanPillShowIcon",label:"Fan icon"},{key:"fanPillShowLabel",label:"Name"},{key:"fanPillShowRpm",label:"Speed"}];
            if (o.fanPillShowRpm) showChips.push({key:"fanPillShowUnit",label:"RPM unit"});
            showChips.push({key:"fanPillTemperature",label:"Temperature"},{key:"fanPillShowUsage",label:"Usage"},{key:"fanPillTrend",label:"Trend line"});
            return [
                {kind:"header",label:"Layout"},
                {kind:"chips",key:"mirror",label:"Mirror",description:"Mirror a pill horizontally across bar and desktop widgets. Swap CPU/GPU to put Speed inside vs outside.",chips:[{key:"fanPillMirrorCpu",label:"CPU pill"},{key:"fanPillMirrorGpu",label:"GPU pill"}]},
                {key:"fanPillMirrorStyle",label:"Mirror style",description:"What mirroring flips on mirrored pills.",kind:"select",choices:[{label:"Full mirror (order & icons)",value:"full"},{label:"Icons & fan side only",value:"icons"},{label:"Reading order only",value:"order"}]},
                {key:"fanPillSeparator",label:"Separator",description:"A dot between readings, separate boxes like the clock and date, or nothing.",kind:"select",choices:[{label:"Dot",value:"dot"},{label:"Separate boxes",value:"boxes"},{label:"None",value:"none"}]},
                {key:"fanPillIcons",label:"Icons instead of text",description:"Chip, card, gauge and thermometer icons replace the names and units."},
                {kind:"header",label:"What to show"},
                {kind:"chips",key:"show",label:"In each pill",description:"Pick what appears. A pill never goes empty.",chips:showChips},
                {key:"fanPillTrendMetric",label:"Trend line follows",description:"What the little line draws.",kind:"select",choices:[{label:"Temperature",value:"temperature"},{label:"Fan speed",value:"rpm"}]},
                {key:"temperatureUnit",label:"Temperature unit",description:"Celsius or Fahrenheit everywhere.",kind:"select",choices:[{label:"Celsius (°C)",value:"C"},{label:"Fahrenheit (°F)",value:"F"}]},
                {kind:"header",label:"Colour and motion"},
                {kind:"chips",key:"colour",label:"Colour from",description:"Colour drifts through amber to red as these climb.",chips:[{key:"fanPillHeat",label:"Temperature"},{key:"fanPillSpeedColor",label:"Fan speed"}]},
                {key:"fanPillHeatTarget",label:"Colour applies to",description:"Which parts of the pill take the colour.",kind:"select",choices:[{label:"Text and icons",value:"both"},{label:"Text only",value:"text"},{label:"Icons only",value:"icon"}]},
                {key:"fanPillEffect",label:"Ambient effect",description:"Air streams off the rotor; lava rises as magma; fire flickers and leans with airflow. Respects reduced motion.",kind:"select",choices:[{label:"Off",value:"off"},{label:"Air only",value:"wind"},{label:"Lava only",value:"lava"},{label:"Lava + Air",value:"both"},{label:"Fire only",value:"fire"},{label:"Fire + Air",value:"fire_wind"}]},
                {key:"ambientMode",label:"Ambient trigger",description:"Wait for real load (3500+ RPM or near the temp wall), or keep a gentle breeze and glow during everyday warmth.",kind:"select",choices:[{label:"When working hard",value:"reactive"},{label:"Always subtle",value:"subtle"}]},
                {key:"fanPillRotation",label:"Rotation",description:"Which way each rotor turns. Speed always follows the measured RPM.",kind:"select",choices:[{label:"Still",value:"off"},{label:"CPU anticlockwise, GPU clockwise",value:"opposite"},{label:"CPU clockwise, GPU anticlockwise",value:"swapped"},{label:"Both clockwise",value:"cw"},{label:"Both anticlockwise",value:"ccw"}]},
                {key:"fanPillAccent",label:"Accent",description:"The colour role of the rotor.",kind:"select",choices:accentChoices},
                {kind:"header",label:"Alerts and visibility"},
                {key:"alerts",label:"Alerts",description:"Announce when a chip runs hot, reaches its limit, cools down, or its fan maxes out.",kind:"select",choices:[{label:"Off",value:"off"},{label:"In the pill",value:"pill"},{label:"Pill and pop-up",value:"both"}]},
                {key:"fanPillAutoHide",label:"Auto-hide",description:"Remove a pill while it has nothing to say. Dell fans stop completely at idle, so \"While the fan is stopped\" hides it until they spin up (after 8 seconds, never flapping).",kind:"select",choices:[{label:"Always show",value:"off"},{label:"While the fan is stopped",value:"idle"},{label:"While cool",value:"cool"}]},
                {key:"fanPillHideBelow",label:"Cool means below",description:"Always in °C. It returns 3 degrees above, so it never flickers.",kind:"slider",minimum:30,maximum:80,unit:" °C"}
            ];
        }
        if (category === "desktop") {
            var result=[];
            if (instance) result.push({section:"Widget",key:"sensor",label:"Sensor",description:"Choose CPU, GPU, or a combined CPU + GPU dual card for this desktop instance.",kind:"select",choices:[{label:"CPU",value:"cpu"},{label:"GPU",value:"gpu"},{label:"CPU + GPU (Combined)",value:"both"}]});
            result.push(
                {section:"Readouts",key:"desktopMainReading",label:"Main reading",description:"Show fan RPM or temperature as the large headline figure on desktop widgets.",kind:"select",choices:[{label:"Fan speed (RPM)",value:"rpm"},{label:"Temperature",value:"temperature"}]},
                {section:"Readouts",key:"desktopShowTemperature",label:"Secondary reading",description:"Keep temperature underneath measured fan RPM."},
                {section:"Readouts",key:"desktopShowTrend",label:"Sparkline trend",description:"Draw a compact live trend line at the bottom of wider desktop cards."},
                {section:"Readouts",key:"desktopShowChip",label:"Usage & power chip",description:"Show live utilization and wattage in the open corner when space allows."},
                {section:"Style & effects",key:"desktopFanAccent",label:"Fan accent",description:"Use a separate theme role for desktop instruments.",kind:"select",choices:accentChoices},
                {section:"Style & effects",key:"desktopBackgroundOpacity",label:"Background opacity",description:"Fade the background; labels and dials keep a readable backing.",kind:"slider",minimum:0,maximum:100,unit:"%"},
                {section:"Style & effects",key:"desktopThermalTint",label:"Thermal reactivity",description:"Warm the tachometer arc, rotor and border from amber to red under heat or high RPM."},
                {section:"Style & effects",key:"desktopAmbient",label:"Desktop ambient",description:"Follow the bar fan lava, fire or air setting, pick one directly, or turn it off.",kind:"select",choices:[{label:"Follow bar setting",value:"follow"},{label:"Off",value:"off"},{label:"Air only",value:"wind"},{label:"Lava only",value:"lava"},{label:"Lava + Air",value:"both"},{label:"Fire only",value:"fire"},{label:"Fire + Air",value:"fire_wind"}]},
                {section:"Interaction & motion",key:"desktopClickAction",label:"Click action",description:"Open the Dell control panel when clicking a desktop widget, or leave it passive.",kind:"select",choices:[{label:"Open Dell panel",value:"panel"},{label:"None (passive)",value:"none"}]},
                instance ? {section:"Interaction & motion",key:"motionMode",label:"Fan motion",description:"Pause this instance without hiding its readings.",kind:"select",choices:[{label:"Normal",value:"normal"},{label:"Paused",value:"reduced"}]}
                    : {section:"Interaction & motion",key:"desktopMotionMode",label:"Desktop fan motion",description:"Follow the global motion preference or pause desktop fans only.",kind:"select",choices:[{label:"Follow global",value:"follow"},{label:"Normal",value:"normal"},{label:"Paused",value:"reduced"}]});
            return result;
        }
        if (category === "bar") return [
            {section:"Mode chip",key:"barDisplay",label:"Bar contents",description:"Keep the confirmed mode as text, an icon, or both.",kind:"select",choices:[{label:"Icon and text",value:"icon_and_text"},{label:"Icon only",value:"icon_only"},{label:"Text only",value:"text_only"}]},
            {section:"Mode chip",key:"barModeExtra",label:"Extra next to the mode",description:"Add the turbo state and/or the active CPU power limit (watts) after the mode name.",kind:"select",choices:[{label:"Nothing",value:"none"},{label:"Turbo state",value:"turbo"},{label:"Power cap",value:"watts"},{label:"Both",value:"both"}]},
            {section:"Mode chip",key:"barPillTextSize",label:"Text size",description:"Scale Dell mode text without changing other bar widgets.",kind:"slider",minimum:75,maximum:150,unit:"%"},
            {section:"Mode chip",key:"showStatusBadge",label:"Status badge",description:"Keep a visible warning or pending indicator when status needs attention."},
            {section:"Pop-ups",key:"osdEnabled",label:"Mode pop-up",description:"Show Dux's on-screen display with the animated mode icon when the thermal mode changes."}
        ];
        return [
            {section:"Animation & typography",key:"motionMode",label:"Motion preference",description:"Follow Dux motion or pause fans and spatial travel. System reduced motion always wins.",kind:"select",choices:[{label:"Follow Dux",value:"normal"},{label:"Reduced / paused",value:"reduced"}]},
            {section:"Animation & typography",key:"typeEmphasis",label:"Type emphasis",description:"Contrast a heavy, wider sensor name with light numerals, or use quieter headings.",kind:"select",choices:[{label:"Expressive",value:"expressive"},{label:"Restrained",value:"restrained"}]}
        ];
    }
    function edited(key,value,description) {
        if (!editingEnabled) return;
        notice=description;
        if (key === "fanPillRotation") {
            // One friendly choice, stored as the two keys the pills already understand.
            if (value === "off") { settingEdited("fanPillSpin", false); return; }
            settingEdited("fanPillSpin", true);
            settingEdited("fanPillSpinDirection", {opposite:"opposite",swapped:"oppositeSwapped",cw:"clockwise",ccw:"counterclockwise"}[value] ?? "opposite");
            return;
        }
        settingEdited(key,value);
    }
    readonly property string rotationValue: !options.fanPillSpin ? "off"
        : ({opposite:"opposite",oppositeSwapped:"swapped",clockwise:"cw",counterclockwise:"ccw"})[options.fanPillSpinDirection] ?? "opposite"
    Column {
        id: body
        width: parent.width
        spacing: Theme.spacingM
        StyledText {
            text: root.heading
            font.pixelSize: Theme.fontSizeXXLarge
            font.weight: Font.Bold
            color: Theme.surfaceText
        }
        StyledText {
            width: parent.width
            text: root.editingEnabled ? "Only Dell Controls. Changes update the live preview." : "Settings are read-only here. Open Dell Controls from Dux's plugin settings to edit them."
            color: Theme.surfaceVariantText
            font.pixelSize: Theme.fontSizeSmall
            wrapMode: Text.WordWrap
        }
        Column {
            id: categories
            visible: root.instanceId === "" && !root.fixedCategory
            width: parent.width
            spacing: Theme.spacingXS
            readonly property var choices: [{text:"Panel",value:"panel"},{text:"Desktop",value:"desktop"},{text:"Bar",value:"bar"},{text:"Motion",value:"motion"}]
            readonly property real minimum: categoryFont.advanceWidth("Desktop")+Theme.iconSizeSmall+Theme.spacingM*2+Theme.spacingS
            readonly property int columns: width>=minimum*4+spacing*3?4:width>=minimum*2+spacing?2:1
            readonly property int selected: ["panel","desktop","bar","motion"].indexOf(root.category)
            FontMetrics {id:categoryFont;font.family:DC.Style.fontFor("ui");font.pixelSize:Theme.fontSizeSmall;font.weight:Font.Medium}
            Repeater {
                model: Math.ceil(4/categories.columns)
                DButtonGroup {
                    required property int index
                    readonly property int offset:index*categories.columns
                    width:categories.width;maximumWidth:width;fillWidth:true
                    buttonHeight:Math.max(48,Theme.buttonHeightXS)
                    buttonPadding:Theme.spacingS
                    textSize:Theme.fontSizeSmall
                    currentIndex:categories.selected>=offset&&categories.selected<offset+model.length?categories.selected-offset:-1
                    selectedColor:Theme.secondaryContainer;selectedContentColor:Theme.onSecondaryContainer
                    unselectedColor:Theme.surfaceContainer;unselectedContentColor:Theme.surfaceVariantText
                    model:categories.choices.slice(offset,offset+categories.columns)
                    onSelectionChanged:(index,selected)=>{if(selected)root.category=model[index].value;}
                }
            }
        }
        Item {
            width: parent.width
            implicitHeight: root.narrow ? fieldsColumn.height + Theme.spacingL + previewColumn.height : Math.max(fieldsColumn.height,previewColumn.height)
            height: implicitHeight
            Column {
                id: fieldsColumn
                width: root.narrow ? parent.width : parent.width - root.previewWidth - Theme.spacingL
                spacing: DC.Style.groupedListGap
                Repeater {
                    model: root.displayItems
                    delegate: Loader {
                        id: fieldLoader
                        required property var modelData
                        required property int index
                        width: fieldsColumn.width
                        readonly property bool isFirst: index === 0 || root.displayItems[index - 1].kind === "header"
                        readonly property bool isLast: index === root.displayItems.length - 1 || root.displayItems[index + 1].kind === "header"
                        sourceComponent: modelData.kind === "header" ? headerField : modelData.kind === "chips" ? chipsField : rowField
                    Component {
                        id: headerField
                        StyledText {
                            width: parent ? parent.width : 0
                            topPadding: fieldLoader.index === 0 ? 0 : Theme.spacingM
                            bottomPadding: Theme.spacingXXS
                            text: fieldLoader.modelData.label
                            font.pixelSize: Theme.fontSizeSmall
                            font.weight: Font.Bold
                            color: Theme.primary
                            Behavior on color { enabled: root.motionOk; DC.DColorAnim {} }
                        }
                    }
                    Component {
                        id: chipsField
                        Local.DellChipRow {
                            label: fieldLoader.modelData.label
                            description: fieldLoader.modelData.description ?? ""
                            chips: fieldLoader.modelData.chips
                            values: root.options
                            first: fieldLoader.isFirst
                            last: fieldLoader.isLast
                            enabled: root.editingEnabled
                            onToggled: (key, value) => root.edited(key, value, fieldLoader.modelData.description ?? "")
                        }
                    }
                    Component {
                        id: rowField
                        Local.DellSettingRow {
                            settingKey: fieldLoader.modelData.key
                            label: fieldLoader.modelData.label
                            description: fieldLoader.modelData.description
                            kind: fieldLoader.modelData.kind ?? "toggle"
                            choices: fieldLoader.modelData.choices ?? []
                            minimum: fieldLoader.modelData.minimum ?? 0
                            maximum: fieldLoader.modelData.maximum ?? 100
                            unit: fieldLoader.modelData.unit ?? ""
                            value: settingKey === "sensor" ? (root.settings.sensor ?? "cpu")
                                : settingKey === "fanPillRotation" ? root.rotationValue
                                : settingKey === "motionMode" && root.instanceId ? Presentation.desktopMotion(root.options,root.instanceMotionMode) : root.options[settingKey]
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
                    onClicked: { root.notice="Missing CPU/GPU instances are added once. Existing placements stay unchanged.";root.addFanPairRequested(); }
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
                    onClicked: { root.notice="Adds one combined CPU + GPU desktop card if none exists yet.";root.addCombinedWidgetRequested(); }
                }
            }
            Column {
                id: previewColumn
                x: root.narrow ? 0 : parent.width - width
                y: root.narrow ? fieldsColumn.height + Theme.spacingL : 0
                width: root.previewWidth
                spacing: Theme.spacingS
                StyledText { text:"Live preview";color:Theme.surfaceVariantText;font.pixelSize:Theme.fontSizeSmall }
                Loader {
                    id: preview
                    width: parent.width
                    height: item?.implicitHeight ?? 0
                    active: root.visible
                    sourceComponent: root.category === "fan" ? fanPreview : root.category === "desktop" ? desktopPreview : root.category === "bar" ? barPreview : instrumentPreview
                }
                StyledText {width:parent.width;text:root.notice;color:Theme.surfaceVariantText;font.pixelSize:Theme.fontSizeSmall;wrapMode:Text.WordWrap}
                StyledText {width:parent.width;text:"Theme, corners and accessibility follow Dux. Previews never send hardware actions.";color:Theme.surfaceVariantText;font.pixelSize:Theme.fontSizeSmall;wrapMode:Text.WordWrap}
            }
        }
    }
    Component {
        id: instrumentPreview
        Column {
            width: preview.width
            spacing: Theme.spacingS
            property bool selected: false
            Local.DellInstrument {
                objectName: "settingsInstrument"
                width: parent.width
                miniature: true
                sensor: "cpu"
                rpm: root.service?.sensorNumber("cpu_rpm") ?? null
                temperature: root.service?.sensorNumber("cpu_temp") ?? null
                mainReading: root.options.mainReading
                typeEmphasis: root.options.typeEmphasis
                accentRole: root.options.accentRole
                motionEnabled: root.motionOk
                temperatureUnit: root.options.temperatureUnit
            }
            DButton {
                visible: root.category === "motion"
                text: parent.selected ? "Selected" : "Preview selection"
                reserveText: "Preview selection"
                shape: parent.selected ? "square" : "round"
                variant: "tonal"
                checkable: true
                checked: parent.selected
                onClicked: parent.selected=!parent.selected
            }
        }
    }
    Component {
        id: desktopPreview
        Column {
            id: deskPreviewCol
            width: preview.width
            spacing: Theme.spacingS
            readonly property string effect: Presentation.resolvedDesktopEffect(root.settings)
            readonly property bool windOn: Presentation.effectHasWind(effect)
            readonly property bool lavaOn: Presentation.effectHasLava(effect)
            readonly property bool fireOn: Presentation.effectHasFire(effect)
            readonly property real wallC: root.service?.metricNumber("tcc_target_c") ?? 85
            readonly property var sensorsList: root.instanceId
                ? (root.settings.sensor === "both" ? ["cpu", "gpu"] : [root.settings.sensor === "gpu" ? "gpu" : "cpu"])
                : ["cpu", "gpu"]
            Repeater {
                model: deskPreviewCol.sensorsList
                Local.DellInstrument {
                    required property string modelData
                    readonly property var rpmVal: root.service?.sensorNumber(modelData + "_rpm") ?? null
                    readonly property var tempVal: root.service?.sensorNumber(modelData + "_temp") ?? null
                    width: preview.width
                    miniature: true
                    sensor: modelData
                    mirrored: Presentation.fanMirrored(root.settings, sensor)
                    rpm: rpmVal
                    temperature: tempVal
                    mainReading: root.options.desktopMainReading
                    typeEmphasis: root.options.typeEmphasis
                    accentRole: root.options.desktopFanAccent
                    backgroundOpacity: root.options.desktopBackgroundOpacity / 100
                    showTemperature: root.options.desktopShowTemperature
                    motionEnabled: root.desktopMotionOk
                    temperatureUnit: root.options.temperatureUnit
                    showDialArc: true
                    showUsageChip: root.options.desktopShowChip
                    usageLabel: {
                        var pct = root.service?.metricNumber(modelData === "gpu" ? "gpu_utilization_pct" : "cpu_utilization_pct");
                        return typeof pct === "number" && isFinite(pct) && pct >= 0 ? Math.round(pct) + "%" : "";
                    }
                    showTrend: root.options.desktopShowTrend
                    ambientWind: deskPreviewCol.windOn
                    ambientLava: deskPreviewCol.lavaOn
                    ambientFire: deskPreviewCol.fireOn
                    windStrength: Presentation.effectiveWindLevel(root.settings, rpmVal)
                    lavaStrength: Presentation.effectiveLavaLevel(root.settings, tempVal, deskPreviewCol.wallC)
                    ambientIntensity: 0.72
                    thermalFactor: root.options.desktopThermalTint ? Presentation.signalFactor(tempVal, deskPreviewCol.wallC, rpmVal) : 0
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
            property real spinPhase: 0
            // One shared 60fps preview clock so Rotation direction changes are immediately visible.
            FrameAnimation {
                running: fanPreviewCol.visible && root.motionOk && root.options.fanPillSpin
                onTriggered: fanPreviewCol.spinPhase = (fanPreviewCol.spinPhase + Math.min(0.05, frameTime) * 180) % 360
            }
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
                    readonly property real rpmNow: root.service?.sensorNumber(modelData + "_rpm") ?? -1
                    readonly property real tempNow: root.service?.sensorNumber(modelData + "_temp") ?? -1
                    readonly property real factor: Presentation.colorFactor(root.settings, tempNow, root.service?.metricNumber("tcc_target_c") ?? 85, rpmNow)
                    readonly property bool tintText: factor > 0 && root.options.fanPillHeatTarget !== "icon"
                    readonly property bool tintIcon: factor > 0 && root.options.fanPillHeatTarget !== "text"
                    readonly property int spinSign: Presentation.fanSpinSign(root.settings, modelData)
                    function tone(base) {
                        if (factor <= 0) return base;
                        return factor < 0.5 ? Theme.blend(base, Theme.warning, factor * 2) : Theme.blend(Theme.warning, Theme.error, (factor - 0.5) * 2);
                    }
                    readonly property color textCol: tintText ? tone(Theme.surfaceText) : Theme.surfaceText
                    readonly property color iconCol: tintIcon ? tone(Theme.surfaceText) : Theme.surfaceText
                    // Honest sample: the trend in the preview is a gentle demonstration, not data.
                    readonly property var sample: [52, 53, 55, 54, 57, 59, 58, 60, 62, 61, 63]
                    width: preview.width
                    height: 48
                    radius: DC.Style.cornerRadiusL
                    color: Theme.surfaceContainer
                    clip: true
                    // Live ambient preview: uses real readings when active, or a gentle visual demo while idle.
                    readonly property bool previewWindOn: Presentation.effectHasWind(root.options.fanPillEffect)
                    readonly property bool previewLavaOn: Presentation.effectHasLava(root.options.fanPillEffect)
                    readonly property bool previewFireOn: Presentation.effectHasFire(root.options.fanPillEffect)
                    readonly property real liveWind: Presentation.effectiveWindLevel(root.settings, rpmNow >= 0 ? rpmNow : null)
                    readonly property real liveLava: Presentation.effectiveLavaLevel(root.settings, tempNow >= 0 ? tempNow : null, root.service?.metricNumber("tcc_target_c") ?? 85)
                    Local.PillAmbient {
                        anchors.fill: parent
                        radius: pill.radius
                        wind: pill.previewWindOn
                        lava: pill.previewLavaOn
                        fire: pill.previewFireOn
                        speed: pill.liveWind > 0.01 ? pill.liveWind : (pill.previewWindOn ? 0.55 : 0)
                        heat: pill.liveLava > 0.01 ? pill.liveLava : ((pill.previewLavaOn || pill.previewFireOn) ? 0.56 : 0)
                        direction: Presentation.fanMirrored(root.settings, pill.modelData) ? -1 : 1
                        intensity: 0.85
                        running: root.motionOk && (pill.previewWindOn || pill.previewLavaOn || pill.previewFireOn)
                    }
                    Row {
                        id: previewRow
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
                            color: pill.tintIcon ? pill.tone(pill.accent) : pill.accent
                            rotation: fanPreviewCol.spinPhase * pill.spinSign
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
                            ShapePath { fillColor: "transparent"; strokeColor: pill.tintText ? pill.tone(pill.accent) : pill.accent; strokeWidth: 2; capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin; PathSvg { path: trendBox.d } } } } }
                }
            }
        }
    }
}
