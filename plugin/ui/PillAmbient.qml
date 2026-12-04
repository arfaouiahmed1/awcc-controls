import QtQuick
import QtQuick.Window
import qs.Common
import qs.Services
import qs.DCommon.Common as DC

// Living background for fan pills, desktop widgets and the thermal deck, drawn by one fragment shader.
//   Lava: domain-warped magma convection, glowing volcanic veins, buoyant plumes and rising micro-embers.
//   Fire: energetic upward-licking flames and cinders that physically lean with airflow when Air is active.
//   Wind (Air): multi-depth aerodynamic slipstreams, tapered comet streaks and racing air motes from the rotor.
// Costs nothing when idle, hidden, offscreen or under reduced motion.
Item {
    id: root
    property real heat: 0            // 0..1
    property real speed: 0           // 0..1
    property real rpm: 0
    property int direction: 1        // 1 blows to the right, -1 to the left
    property bool wind: false
    property bool lava: false
    property bool fire: false
    property bool running: true
    property real surge: 0           // 0..1 transient boost (alerts)
    property real intensity: 1.0     // 0..1 overall surface presence
    property real radius: 0
    property real topLeftRadius: radius
    property real topRightRadius: radius
    property real bottomRightRadius: radius
    property real bottomLeftRadius: radius
    // Optional shared clock (used in separate-boxes bar pills so 1 FrameAnimation drives every box).
    property bool externalClock: false
    property real externalLavaPhase: 0
    property real externalFirePhase: 0
    property real externalWindPhase: 0
    property real externalGust: 0
    readonly property bool onScreen: root.Window.window?.visible ?? true
    readonly property bool onBattery: typeof BatteryService !== "undefined" && BatteryService && BatteryService.batteryAvailable === true && BatteryService.isPluggedIn === false
    readonly property bool motionAllowed: !DC.Style.reduceMotion && DC.Style.currentAnimationSpeed !== DC.Style.AnimationSpeed.None && !onBattery
    readonly property bool windLive: wind && (speed > 0.01 || surge > 0.01)
    readonly property bool lavaLive: lava && (heat > 0.02 || surge > 0.01)
    readonly property bool fireLive: fire && (heat > 0.02 || surge > 0.01)
    readonly property bool live: running && visible && onScreen && motionAllowed && intensity > 0.01 && (windLive || lavaLive || fireLive)
    property real shownHeat: heat
    Behavior on shownHeat { enabled: root.running && root.onScreen && root.motionAllowed; NumberAnimation { duration: 1000; easing.type: Easing.InOutCubic } }
    property real shownSpeed: speed
    Behavior on shownSpeed { enabled: root.running && root.onScreen && root.motionAllowed; NumberAnimation { duration: 800; easing.type: Easing.InOutCubic } }
    property real lavaPhase: 0
    property real firePhase: 0
    property real windPhase: 0
    property real gustClock: 0
    // Gentle organic gust swell (modulates thickness/brightness and integrates smoothly into windPhase).
    readonly property real organicGust: externalClock ? externalGust
        : windLive ? Math.pow(Math.max(0, Math.sin(gustClock * 0.55) * Math.sin(gustClock * 0.24 + 0.9)), 3) * (0.35 + 0.45 * shownSpeed)
        : 0
    clip: false

    // Integrate every speed/gust/heat rate incrementally per frame so shader phases never lurch or reverse.
    Timer {
        id: ambientTimer
        property double lastTickMs: 0
        interval: 50
        repeat: true
        running: root.live && !root.externalClock && !Theme.wallpaperTransitionActive
        onRunningChanged: lastTickMs = Date.now()
        onTriggered: {
            var now = Date.now();
            var dt = Math.min(0.1, Math.max(0.008, (now - lastTickMs) / 1000));
            lastTickMs = now;
            var h = Math.min(1, root.shownHeat + root.surge * 0.4);
            var s = Math.min(1, root.shownSpeed + root.surge * 0.5);
            var g = Math.min(1, root.organicGust + root.surge);
            root.lavaPhase += dt * (0.65 + h * 0.55);
            root.firePhase += dt * (1.75 + h * 0.95 + root.surge * 0.5);
            root.windPhase += dt * (0.80 + s * 2.50 + g * 0.95);
            root.gustClock += dt;
        }
    }

    ShaderEffect {
        anchors.fill: parent
        visible: root.live
        property vector2d size: Qt.vector2d(width, height)
        property vector4d cornerRadii: Qt.vector4d(root.topLeftRadius, root.topRightRadius, root.bottomRightRadius, root.bottomLeftRadius)
        property real lavaPhase: root.externalClock ? root.externalLavaPhase : root.lavaPhase
        property real firePhase: root.externalClock ? root.externalFirePhase : root.firePhase
        property real windPhase: root.externalClock ? root.externalWindPhase : root.windPhase
        property real lava: root.lavaLive ? Math.min(1, root.shownHeat + root.surge * 0.42) : 0
        property real fire: root.fireLive ? Math.min(1, root.shownHeat + root.surge * 0.45) : 0
        property real wind: root.windLive ? 1 : 0
        property real windSpeed: Math.min(1, root.shownSpeed + root.surge * 0.5)
        property real dir: root.direction
        property real gust: Math.min(1, root.organicGust + root.surge)
        property real intensity: Theme.isLightMode ? root.intensity * 0.80 : root.intensity
        property color lavaCrust: Theme.isLightMode
            ? Theme.blend(Theme.warning, Qt.color("#e85d2a"), 0.45)
            : Theme.blend(Theme.error, Qt.color("#5c1008"), 0.50)
        Behavior on lavaCrust { enabled: root.motionAllowed && root.onScreen; DC.DColorAnim {} }
        property color lavaMid: Theme.isLightMode
            ? Theme.blend(Theme.warning, Qt.color("#ff7a29"), 0.50)
            : Theme.blend(Theme.warning, Qt.color("#f04e18"), 0.48)
        Behavior on lavaMid { enabled: root.motionAllowed && root.onScreen; DC.DColorAnim {} }
        property color lavaCore: Theme.isLightMode
            ? Qt.color("#fff2b2")
            : Theme.blend(Theme.warning, Qt.color("#ffe580"), 0.72)
        Behavior on lavaCore { enabled: root.motionAllowed && root.onScreen; DC.DColorAnim {} }
        property color fireTip: Theme.isLightMode
            ? Qt.color("#e63917")
            : Qt.color("#b81408")
        Behavior on fireTip { enabled: root.motionAllowed && root.onScreen; DC.DColorAnim {} }
        property color fireMid: Theme.isLightMode
            ? Qt.color("#ff7b1c")
            : Qt.color("#f24e10")
        Behavior on fireMid { enabled: root.motionAllowed && root.onScreen; DC.DColorAnim {} }
        property color fireCore: Theme.isLightMode
            ? Qt.color("#fff2b8")
            : Qt.color("#ffcb52")
        Behavior on fireCore { enabled: root.motionAllowed && root.onScreen; DC.DColorAnim {} }
        property color windColor: Theme.isLightMode
            ? Theme.blend(Theme.primary, Qt.color("#ffffff"), 0.35)
            : Theme.blend(Theme.primary, Qt.color("#d8eeff"), 0.62)
        Behavior on windColor { enabled: root.motionAllowed && root.onScreen; DC.DColorAnim {} }
        property color windHighlight: Theme.isLightMode
            ? Qt.color("#ffffff")
            : Theme.blend(Theme.surfaceText, Qt.color("#ffffff"), 0.75)
        Behavior on windHighlight { enabled: root.motionAllowed && root.onScreen; DC.DColorAnim {} }
        fragmentShader: Qt.resolvedUrl("shaders/pillambient.frag.qsb")
        supportsAtlasTextures: false
        blending: true
    }
}
