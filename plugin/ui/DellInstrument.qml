import QtQuick
import QtQuick.Shapes
import qs.Common
import qs.DCommon.Common as DC
import qs.DCommon.Widgets
import "../Presentation.js" as Presentation
import "." as Local

Item {
    id: root
    property string sensor: "cpu"
    property var temperature: null
    property var rpm: null
    property string mainReading: "temperature"
    property string typeEmphasis: "expressive"
    property string accentRole: "primary"
    property bool motionEnabled: true
    property bool showTemperature: true
    property bool compact: false
    property bool miniature: false
    // Connected-deck presentation: square top joining the sensor tab, kind label and fan detail.
    property bool deck: false
    property bool showTurboStatus: false
    property string turboLabel: ""
    property string temperatureUnit: "C"
    // Recent readings of the main value, oldest first; drawn as a quiet trend line.
    property var trend: []
    property bool showTrend: true
    property bool mirrored: false
    property bool showBackground: true
    property real backgroundOpacity: 1
    // When hosted inside a unified card (e.g. combined CPU+GPU), the host supplies the opaque backing.
    property real effectiveBackgroundOpacity: showBackground ? backgroundOpacity : 0
    // Optional desktop & deck polish layers (all inert / zero-cost when off).
    property bool showDialArc: false
    property real dialProgress: Presentation.rpmProgress(rpm)
    property bool showUsageChip: false
    property string usageLabel: ""
    property real chipEdgeInset: 0
    property real topInset: 0
    property bool flatLeftEdge: false
    property bool flatRightEdge: false
    property bool flatTopEdge: false
    property bool flatBottomEdge: false
    property bool ambientWind: false
    property bool ambientLava: false
    property bool ambientFire: false
    property real windStrength: 0
    property real lavaStrength: 0
    property real ambientSurge: 0
    property real ambientIntensity: 0.78
    property int ambientDirection: mirrored ? -1 : 1
    property real thermalFactor: 0
    property real alertPulse: 0
    property color alertToneColor: Theme.warning
    property alias phase: fan.phase
    // The concept's "box" roles are the scheme's own containers, not the shell's softened tint.
    readonly property color rawPrimaryBox: Theme.currentThemeData?.primaryContainer ?? Theme.primaryContainer
    readonly property color containerColor: accentRole === "secondary" ? Theme.secondaryContainer
        : accentRole === "tertiary" ? Theme.tertiaryContainer : rawPrimaryBox
    readonly property color contentColor: accentRole === "secondary" ? Theme.onSecondaryContainer
        : accentRole === "tertiary" ? Theme.onTertiaryContainer : (Theme.currentThemeData?.onPrimaryContainer ?? Theme.onPrimaryContainer)
    property real shownThermal: Math.max(0, Math.min(1, thermalFactor))
    readonly property bool animOk: root.motionEnabled && root.visible && !DC.Style.reduceMotion && DC.Style.currentAnimationSpeed !== DC.Style.AnimationSpeed.None
    Behavior on shownThermal {
        enabled: root.animOk
        NumberAnimation { duration: 1000; easing.type: Easing.InOutCubic }
    }
    onSensorChanged: {
        if (root.deck && root.animOk) sensorSwap.restart();
    }
    // Crisp, non-overshooting readout glide when switching CPU <-> GPU (never invents fake values).
    ParallelAnimation {
        id: sensorSwap
        NumberAnimation { target: words; property: "opacity"; from: 0.62; to: 1.0; duration: 200; easing.type: Easing.OutCubic }
        NumberAnimation { target: wordsShift; property: "x"; from: root.sensor === "gpu" ? 8 : -8; to: 0; duration: 220; easing.type: Easing.OutCubic }
    }
    function thermalTone(base) {
        var f = shownThermal;
        if (f <= 0.005) return base;
        return f < 0.5 ? Theme.blend(base, Theme.warning, f * 2) : Theme.blend(Theme.warning, Theme.error, (f - 0.5) * 2);
    }
    readonly property color dialAccent: shownThermal > 0.005 ? thermalTone(contentColor) : contentColor
    readonly property color rimColor: alertPulse > 0.02
        ? Theme.withAlpha(alertToneColor, 0.28 + 0.52 * alertPulse)
        : shownThermal > 0.005
            ? Theme.withAlpha(thermalTone(contentColor), 0.18 + 0.34 * shownThermal)
            : Theme.withAlpha(contentColor, 0.14)
    readonly property real pad: miniature ? Theme.spacingS : compact ? Theme.spacingS : deck ? 14 : Theme.spacingM
    readonly property real gap: miniature ? Theme.spacingS + 2 : Theme.spacingM
    readonly property string uiFont: DC.Style.fontFor("ui")
    readonly property real topCornerRadius: root.deck && !DC.Style.classic ? 6 : DC.Style.cornerRadiusXL
    readonly property real bottomCornerRadius: root.deck ? 20 : DC.Style.cornerRadiusXL
    readonly property bool stacked: miniature
        ? width - pad * 2 - fanSide - gap < minimumReserve.implicitWidth + unit.implicitWidth + Theme.spacingXXS
        : width < Theme.iconSize * 5 + Theme.fontSizeMedium * 14
    readonly property real fanSide: miniature ? Math.min(width * 0.31, Theme.iconSize * 3.1)
        : deck ? Math.min(Theme.iconSize * 3.8, width * 0.24)
        : Math.min(Theme.iconSize * (stacked ? 3 : 4.8), width * 0.32)
    readonly property real readoutWidth: Math.max(0, width - pad * 2 - (stacked ? 0 : fanSide + gap))
    readonly property real mainSize: Math.max(Theme.fontSizeLarge, Math.min(
        miniature ? Theme.fontSizeXXLarge : Theme.fontSizeDisplay * (deck ? 1.32 : 1.65),
        miniature ? (readoutWidth - unit.implicitWidth - Theme.spacingXXS) * Theme.fontSizeLarge / Math.max(1, minimumReserve.implicitWidth)
            : readoutWidth / (mainReading === "rpm" ? 4.4 : 2.8)))
    readonly property string detail: deck ? " / " + (sensor === "gpu" ? "graphics fan" : "processor fan") : ""
    readonly property real readingHeight: words.implicitHeight
    readonly property bool desktopTrendVisible: miniature && showTrend && !stacked && trend.length >= 3 && width >= 240 && height >= 122 && (height - topInset - pad * 2 - readingHeight >= 22)
    readonly property bool desktopChipVisible: miniature && showUsageChip && !stacked && usageLabel !== "" && width >= 220 && readoutWidth >= heading.implicitWidth + desktopUsageChip.implicitWidth + root.chipEdgeInset + Theme.spacingS
    implicitHeight: Math.max(deck && !compact ? 128 : 0, (stacked ? fanSide + gap + readingHeight : Math.max(fanSide, readingHeight)) + pad * 2)
    height: implicitHeight
    Accessible.role: Accessible.StaticText
    Accessible.name: (sensor === "gpu" ? "GPU" : "CPU") + ": "
        + (temperature === null ? "temperature unavailable" : Presentation.numberLabel(temperature, 0) + " degrees Celsius")
        + ", " + (rpm === null ? "fan speed unavailable" : Presentation.numberLabel(rpm, 0) + " RPM")

    Rectangle {
        objectName: "instrumentBackground"
        anchors.fill: parent
        visible: root.showBackground
        color: root.containerColor
        Behavior on color { enabled: root.animOk; DC.DColorAnim {} }
        opacity: root.backgroundOpacity
        topLeftRadius: root.topCornerRadius
        topRightRadius: topLeftRadius
        bottomLeftRadius: root.bottomCornerRadius
        bottomRightRadius: bottomLeftRadius
    }
    Local.PillAmbient {
        id: ambient
        objectName: "instrumentAmbient"
        anchors.fill: parent
        wind: root.ambientWind
        lava: root.ambientLava
        fire: root.ambientFire
        heat: root.lavaStrength
        speed: root.windStrength
        rpm: typeof root.rpm === "number" && isFinite(root.rpm) ? Math.max(0, root.rpm) : 0
        direction: root.ambientDirection
        surge: root.ambientSurge
        intensity: root.ambientIntensity
        running: root.motionEnabled && root.visible && opacity > 0.01
        opacity: root.effectiveBackgroundOpacity <= 0.01 ? 0 : Math.min(1, 0.25 + root.effectiveBackgroundOpacity * 0.75)
        topLeftRadius: root.flatLeftEdge || root.flatTopEdge ? 0 : root.topCornerRadius
        topRightRadius: root.flatRightEdge || root.flatTopEdge ? 0 : root.topCornerRadius
        bottomLeftRadius: root.flatLeftEdge || root.flatBottomEdge ? 0 : root.bottomCornerRadius
        bottomRightRadius: root.flatRightEdge || root.flatBottomEdge ? 0 : root.bottomCornerRadius
    }
    // Crisp hairline framing on desktop instruments; fades out completely at 0% opacity so no ghost wireframe appears.
    Rectangle {
        objectName: "instrumentRim"
        anchors.fill: parent
        visible: root.miniature && root.showBackground && opacity > 0.01
        opacity: Math.max(root.effectiveBackgroundOpacity, root.alertPulse * 0.85)
        color: "transparent"
        topLeftRadius: root.topCornerRadius
        topRightRadius: topLeftRadius
        bottomLeftRadius: root.bottomCornerRadius
        bottomRightRadius: bottomLeftRadius
        border.width: root.alertPulse > 0.02 ? 1.5 : 1
        border.color: root.rimColor
        Behavior on border.color { enabled: root.animOk; DC.DColorAnim {} }
    }
    // Only as much backing as legibility needs: the background plus this layer add up to about 90% cover,
    // so a mostly-opaque card shows no hard inner box at all.
    readonly property real coverOpacity: root.effectiveBackgroundOpacity
    readonly property real labelBackingAlpha: coverOpacity <= 0 ? 0.9 : coverOpacity >= 0.9 ? 0 : 1 - 0.1 / (1 - coverOpacity)
    Rectangle {
        objectName: "instrumentLabelBacking"
        visible: root.labelBackingAlpha > 0.001
        opacity: root.labelBackingAlpha
        x: Math.max(root.pad * 0.5, words.x - Theme.spacingXS)
        y: Math.max(root.topInset > 0 ? root.topInset + 2 : root.pad * 0.5, words.y - Theme.spacingXS)
        width: Math.min(root.width - root.pad * 0.5 - x, words.width + Theme.spacingS)
        height: Math.min(root.height - root.pad * 0.5 - y, words.implicitHeight + Theme.spacingS)
        color: root.containerColor
        Behavior on color { enabled: root.animOk; DC.DColorAnim {} }
        radius: DC.Style.cornerRadiusL
    }
    Local.DellFanDial {
        id: fan
        objectName: "instrumentDial"
        width: Math.max(0, root.fanSide)
        height: width
        x: root.stacked ? (root.width - width) / 2 : root.mirrored ? root.width - root.pad - width : root.pad
        y: root.stacked ? root.pad + root.topInset : root.topInset + (root.height - root.topInset - height) / 2
        rpm: root.rpm
        reverse: root.sensor === "gpu"
        accent: root.dialAccent
        arcColor: root.dialAccent
        trackColor: Theme.withAlpha(root.contentColor, 0.15)
        backingColor: root.containerColor
        backingOpacity: root.miniature ? Math.max(0, 1 - root.coverOpacity / 0.6) * 0.9 : 0
        showArc: root.showDialArc
        progress: root.dialProgress
        motionEnabled: root.motionEnabled
    }
    // Optional usage/wattage chip on desktop instruments, tucked into the open corner opposite the rotor.
    Rectangle {
        id: desktopUsageChip
        objectName: "desktopUsageChip"
        visible: root.desktopChipVisible
        x: root.mirrored ? root.pad + root.chipEdgeInset : root.width - root.pad - root.chipEdgeInset - width
        y: root.pad
        implicitWidth: desktopUsageText.implicitWidth + Theme.spacingS * 2
        implicitHeight: desktopUsageText.implicitHeight + 4
        width: implicitWidth
        height: implicitHeight
        radius: height / 2
        color: root.effectiveBackgroundOpacity < 0.5 ? root.containerColor : Theme.withAlpha(root.contentColor, 0.13)
        Behavior on color { enabled: root.animOk; DC.DColorAnim {} }
        opacity: root.effectiveBackgroundOpacity < 0.5 ? 0.9 : 1
        StyledText {
            id: desktopUsageText
            anchors.centerIn: parent
            text: root.usageLabel
            font.pixelSize: Theme.fontSizeXSmall
            font.weight: Font.DemiBold
            font.features: ({tnum: 1})
            color: root.contentColor
            Behavior on color { enabled: root.animOk; DC.DColorAnim {} }
        }
    }
    Row {
        id: deckTopMeta
        anchors.right: parent.right; anchors.rightMargin: root.pad
        y: root.pad - 2
        spacing: Theme.spacingS
        visible: root.deck && !root.stacked
        Rectangle {
            objectName: "turboChip"
            visible: root.showTurboStatus
            anchors.verticalCenter: parent.verticalCenter
            implicitWidth: turboChipText.implicitWidth + Theme.spacingS * 2
            implicitHeight: turboChipText.implicitHeight + 4
            radius: height / 2
            color: Theme.withAlpha(root.contentColor, 0.14)
            Behavior on color { enabled: root.animOk; DC.DColorAnim {} }
            StyledText {
                id: turboChipText
                anchors.centerIn: parent
                text: root.turboLabel ? ("Turbo " + root.turboLabel) : "Turbo –"
                font.pixelSize: Theme.fontSizeXSmall
                font.weight: Font.DemiBold
                color: root.contentColor
                Behavior on color { enabled: root.animOk; DC.DColorAnim {} }
            }
        }
        StyledText {
            objectName: "instrumentKind"
            anchors.verticalCenter: parent.verticalCenter
            text: root.mainReading === "rpm" ? "Fan speed" : "Temperature"
            font.pixelSize: Theme.fontSizeSmall
            font.weight: Font.Medium
            color: root.contentColor
            Behavior on color { enabled: root.animOk; DC.DColorAnim {} }
        }
    }
    Column {
        id: words
        x: root.stacked ? root.pad : root.mirrored ? root.pad : root.pad + root.fanSide + root.gap
        y: root.stacked ? root.pad + root.topInset + root.fanSide + root.gap
            : root.desktopTrendVisible ? Math.max(root.topInset + root.pad, root.topInset + (root.height - root.topInset - implicitHeight - 22) / 2)
            : root.topInset + (root.height - root.topInset - implicitHeight) / 2
        width: root.readoutWidth
        spacing: Theme.spacingXXS
        transform: Translate { id: wordsShift; x: 0 }
        StyledText {
            id: heading
            objectName: "instrumentHeading"
            width: parent.width
            text: root.sensor === "gpu" ? "GPU" : "CPU"
            font.family: root.uiFont
            font.styleName: root.uiFont.indexOf("Google Sans Flex") >= 0 ? "Regular" : ""
            font.pixelSize: root.miniature ? Theme.fontSizeSmall : root.deck ? Theme.fontSizeLarge : Theme.fontSizeXLarge
            font.weight: root.typeEmphasis === "expressive" ? Font.Black : Font.DemiBold
            font.variableAxes: ({wght: root.typeEmphasis === "expressive" ? 900 : 600, wdth: root.typeEmphasis === "expressive" ? 115 : 100})
            color: root.contentColor
            Behavior on color { enabled: root.animOk; DC.DColorAnim {} }
            wrapMode: Text.NoWrap
            horizontalAlignment: root.mirrored ? Text.AlignRight : Text.AlignLeft
        }
        Item {
            id: reading
            width: parent.width
            height: number.height
            readonly property real numWidth: Math.max(0, Math.min(Math.max(reserve.implicitWidth, number.implicitWidth), reading.width - unit.implicitWidth - Theme.spacingXS))
            readonly property real unitGap: root.miniature ? Theme.spacingXS : Theme.spacingS
            readonly property real drawnRight: Math.min(number.contentWidth * (root.miniature ? 0.96 : 0.90) + unitGap, reading.width - unit.implicitWidth)
            readonly property real pairWidth: Math.min(reading.width, drawnRight + unit.implicitWidth)
            readonly property real pairOffset: root.mirrored && !root.stacked ? Math.max(0, reading.width - pairWidth) : 0
            StyledText {
                id: number
                objectName: "instrumentValue"
                x: reading.pairOffset
                text: Presentation.numberLabel(root.mainReading === "rpm" ? root.rpm : (root.temperature === null ? null : Presentation.tempConvert(root.temperature, root.temperatureUnit)), 0)
                width: reading.numWidth
                font.family: root.uiFont
                font.styleName: root.uiFont.indexOf("Google Sans Flex") >= 0 ? "Regular" : ""
                font.pixelSize: root.mainSize
                font.weight: Font.Light
                font.variableAxes: ({wght: 300, wdth: 95})
                font.features: ({tnum: 1})
                lineHeight: 0.85
                lineHeightMode: Text.ProportionalHeight
                wrapMode: Text.NoWrap
                renderType: Text.QtRendering
                color: root.contentColor
                Behavior on color { enabled: root.animOk; DC.DColorAnim {} }
            }
            StyledText {
                id: unit
                objectName: "instrumentUnit"
                text: root.mainReading === "rpm" ? "rpm" : (root.temperatureUnit === "F" ? "°F" : "°C")
                font.pixelSize: root.miniature ? Theme.fontSizeSmall : Theme.fontSizeLarge
                font.weight: Font.Bold
                color: root.contentColor
                Behavior on color { enabled: root.animOk; DC.DColorAnim {} }
                // Track the drawn variable-width digits; shift the whole pair right when mirrored.
                x: Math.min(reading.pairOffset + reading.drawnRight, reading.width - implicitWidth)
                anchors.baseline: number.baseline
            }
        }
        StyledText {
            objectName: "instrumentSecondary"
            width: parent.width
            visible: root.miniature ? root.showTemperature : (root.mainReading !== "rpm" || root.showTemperature)
            text: root.mainReading === "rpm"
                ? (root.temperature === null ? "Temperature unavailable" : Presentation.numberLabel(Presentation.tempConvert(root.temperature, root.temperatureUnit), 0) + (root.temperatureUnit === "F" ? " °F" : " °C") + root.detail)
                : (root.rpm === null ? "Fan speed unavailable" : Presentation.numberLabel(root.rpm, 0).replace(/\B(?=(\d{3})+(?!\d))/g, ",") + " rpm" + root.detail)
            font.pixelSize: root.deck ? Theme.fontSizeMedium : Theme.fontSizeSmall
            font.weight: root.deck ? Font.DemiBold : Font.Medium
            font.features: ({tnum: 1})
            color: root.contentColor
            Behavior on color { enabled: root.animOk; DC.DColorAnim {} }
            wrapMode: Text.Wrap
            horizontalAlignment: root.mirrored ? Text.AlignRight : Text.AlignLeft
        }
    }
    // Compact live trend ribbon at the bottom of desktop cards when space allows.
    Item {
        id: desktopSpark
        objectName: "desktopTrend"
        visible: root.desktopTrendVisible
        x: words.x
        y: root.height - root.pad - height
        width: root.readoutWidth
        height: 18
        readonly property var pts: visible ? Presentation.sparkPoints(root.trend, width, height, 3, 3, root.mainReading === "rpm" ? 250 : 4) : []
        readonly property string path: Presentation.sparkPath(pts)
        Shape {
            anchors.fill: parent
            visible: desktopSpark.path !== ""
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: "transparent"
                fillGradient: LinearGradient {
                    x1: 0; y1: 0; x2: 0; y2: desktopSpark.height
                    GradientStop { position: 0; color: Theme.withAlpha(root.dialAccent, 0.24) }
                    GradientStop { position: 1; color: Theme.withAlpha(root.dialAccent, 0.0) }
                }
                PathSvg { path: desktopSpark.path + " L" + desktopSpark.width.toFixed(1) + " " + desktopSpark.height.toFixed(1) + " L0 " + desktopSpark.height.toFixed(1) + " Z" }
            }
            ShapePath {
                fillColor: "transparent"
                strokeColor: root.dialAccent
                strokeWidth: 2
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                PathSvg { path: desktopSpark.path }
            }
        }
        Rectangle {
            visible: desktopSpark.path !== ""
            readonly property var last: desktopSpark.pts.length ? desktopSpark.pts[desktopSpark.pts.length - 1] : [0, 0]
            x: last[0] - width / 2; y: last[1] - height / 2
            width: 5; height: 5; radius: 2.5
            color: root.dialAccent
        }
    }
    Item {
        id: spark
        objectName: "instrumentTrend"
        readonly property real trendX: words.x + Math.max(number.width + unit.implicitWidth + Theme.spacingXL, 0) + Theme.spacingM
        readonly property real headerFloor: root.deck && !root.stacked ? deckTopMeta.y + deckTopMeta.height + 4 : root.pad + 4
        x: trendX
        y: headerFloor
        width: Math.max(0, root.width - root.pad - trendX)
        height: Math.max(0, root.height - root.pad - y - 4)
        visible: root.deck && !root.stacked && root.trend.length >= 3 && width > 120
        readonly property var trendPoints: visible ? Presentation.sparkPoints(root.trend, width, height, 10, 12, 8) : []
        readonly property string trendPath: Presentation.sparkPath(trendPoints)
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: "transparent"
                fillGradient: LinearGradient {
                    x1: 0; y1: 0; x2: 0; y2: spark.height
                    GradientStop { position: 0; color: Theme.withAlpha(root.contentColor, 0.30) }
                    GradientStop { position: 1; color: Theme.withAlpha(root.contentColor, 0.0) }
                }
                PathSvg { path: spark.trendPath + " L" + spark.width.toFixed(1) + " " + spark.height.toFixed(1) + " L0 " + spark.height.toFixed(1) + " Z" }
            }
            ShapePath {
                fillColor: "transparent"
                strokeColor: root.contentColor
                strokeWidth: 4
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                PathSvg { path: spark.trendPath }
            }
        }
        Rectangle {
            readonly property var last: spark.trendPoints.length ? spark.trendPoints[spark.trendPoints.length - 1] : [0, 0]
            x: last[0] - width / 2; y: last[1] - height / 2
            width: 12; height: 12; radius: 6
            color: root.contentColor
            Rectangle {
                id: liveRing
                anchors.centerIn: parent
                width: 22; height: 22; radius: 11
                color: "transparent"
                border.width: 2
                border.color: Theme.withAlpha(root.contentColor, 0.35)
                SequentialAnimation {
                    running: spark.visible && root.animOk
                    loops: Animation.Infinite
                    ParallelAnimation {
                        NumberAnimation { target: liveRing; property: "scale"; from: 0.92; to: 1.24; duration: 1150; easing.type: Easing.InOutSine }
                        NumberAnimation { target: liveRing; property: "opacity"; from: 0.85; to: 0.25; duration: 1150; easing.type: Easing.InOutSine }
                    }
                    ParallelAnimation {
                        NumberAnimation { target: liveRing; property: "scale"; from: 1.24; to: 0.92; duration: 1150; easing.type: Easing.InOutSine }
                        NumberAnimation { target: liveRing; property: "opacity"; from: 0.25; to: 0.85; duration: 1150; easing.type: Easing.InOutSine }
                    }
                }
            }
        }
    }
    // Match Qt Quick's rendered variable-font metrics, not QFontMetrics' differing advance.
    StyledText {
        id: minimumReserve
        visible: false
        text: root.mainReading === "rpm" ? "88888" : "888"
        font.family: root.uiFont
        font.styleName: root.uiFont.indexOf("Google Sans Flex") >= 0 ? "Regular" : ""
        font.pixelSize: Theme.fontSizeLarge
        font.weight: Font.Light
        font.variableAxes: ({wght: 300, wdth: 95})
        font.features: ({tnum: 1})
        renderType: Text.QtRendering
        wrapMode: Text.NoWrap
    }
    StyledText {
        id: reserve
        visible: false
        text: root.mainReading === "rpm" ? "8888" : "88"
        font: number.font
        renderType: number.renderType
        wrapMode: Text.NoWrap
    }
}
