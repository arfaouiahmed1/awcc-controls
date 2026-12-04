import QtQuick
import QtQuick.Shapes
import qs.Common

// Filled vector glyphs on a 24-unit grid (even-odd cutouts), softened with a rounded outline.
Item {
    id: root
    property string name: "thermo"   // chip | card | vram | bolt | thermo | gauge | flame | check | fan
    property color color: Theme.surfaceText
    property real size: Theme.iconSizeSmall
    width: size
    height: size
    implicitWidth: size
    implicitHeight: size
    readonly property var paths: ({
        // Fan rotor: exact 90-degree 4-fold symmetric swept turbine blades with center hub cutout (zero wobble when spinning).
        "fan": "M10.75 9.33C8.98 7.52 9.03 2.87 15.20 2.16C19.27 4.98 15.20 7.90 14.67 10.75C16.48 8.98 21.13 9.03 21.84 15.20C19.02 19.27 16.10 15.20 13.25 14.67C15.02 16.48 14.97 21.13 8.80 21.84C4.73 19.02 8.80 16.10 9.33 13.25C7.52 15.02 2.87 14.97 2.16 8.80C4.98 4.73 7.90 8.80 10.75 9.33ZM12 10.2A1.8 1.8 0 1 0 12 13.8A1.8 1.8 0 1 0 12 10.2Z",
        // CPU: a wide die with a core cutout and pins on the top and bottom only; side pins read as a gear at bar size.
        "chip": "M7.6 5.6H16.4A2 2 0 0 1 18.4 7.6V16.4A2 2 0 0 1 16.4 18.4H7.6A2 2 0 0 1 5.6 16.4V7.6A2 2 0 0 1 7.6 5.6ZM10.2 9.2H13.8A1 1 0 0 1 14.8 10.2V13.8A1 1 0 0 1 13.8 14.8H10.2A1 1 0 0 1 9.2 13.8V10.2A1 1 0 0 1 10.2 9.2ZM8 2.4H10V4.8H8ZM14 2.4H16V4.8H14ZM8 19.2H10V21.6H8ZM14 19.2H16V21.6H14ZM2.4 8H4.8V10H2.4ZM2.4 14H4.8V16H2.4ZM19.2 8H21.6V10H19.2ZM19.2 14H21.6V16H19.2Z",
        // GPU: a card with one fan ring and hub, one vent and the PCIe edge; few, large cutouts that survive 16 px.
        "card": "M4.4 4.2H19.6A2.4 2.4 0 0 1 22 6.6V14.2A2.4 2.4 0 0 1 19.6 16.6H4.4A2.4 2.4 0 0 1 2 14.2V6.6A2.4 2.4 0 0 1 4.4 4.2ZM9.2 6.2A4.2 4.2 0 1 0 9.2 14.6A4.2 4.2 0 1 0 9.2 6.2ZM9.2 8.8A1.6 1.6 0 1 1 9.2 12A1.6 1.6 0 1 1 9.2 8.8ZM16.6 7A1.1 1.1 0 0 0 15.5 8.1V12.7A1.1 1.1 0 0 0 17.7 12.7V8.1A1.1 1.1 0 0 0 16.6 7ZM5 18.4H15A1.1 1.1 0 0 1 15 20.6H5A1.1 1.1 0 0 1 5 18.4Z",
        // VRAM: distinct memory stick with three die modules and gold-finger pins.
        "vram": "M3.8 6.2H20.2A1.8 1.8 0 0 1 22 8V14.8A1.8 1.8 0 0 1 20.2 16.6H3.8A1.8 1.8 0 0 1 2 14.8V8A1.8 1.8 0 0 1 3.8 6.2ZM4.8 8.8V14H8.2V8.8ZM10.3 8.8V14H13.7V8.8ZM15.8 8.8V14H19.2V8.8ZM5.4 17.6H7.6V19.8H5.4ZM9.4 17.6H11.6V19.8H9.4ZM13.4 17.6H15.6V19.8H13.4ZM17.4 17.6H19.6V19.8H17.4Z",
        // Power: bold lightning bolt matching Performance's crisp energy.
        "bolt": "M13.6 2.2L5.0 13.4H10.8L9.6 21.8L19.0 10.2H13.0Z",
        // Temperature / Temp wall: sleek rounded thermometer stem + bulb, clean mercury cutout.
        "thermo": "M12 2.4A3.5 3.5 0 0 0 8.5 5.9V12.4A5.2 5.2 0 1 0 15.5 12.4V5.9A3.5 3.5 0 0 0 12 2.4ZM10.8 5.9A1.2 1.2 0 0 1 13.2 5.9V14.22A2.4 2.4 0 1 1 10.8 14.22Z",
        // RPM / Tachometer: sleek open-bottom speedometer arc with angled needle and hub.
        "gauge": "M5.64 19.36A9 9 0 1 1 18.36 19.36L16.2 17.2A6 6 0 1 0 7.8 17.2ZM10 13A2 2 0 1 0 14 13A2 2 0 1 0 10 13ZM13.6 11.2L17.2 7.8L14.8 12.6Z",
        "flame": "M12.3 1.8C12.8 5.3 10 7.2 8.2 9.6 6.7 11.6 6 13.3 6 15.1A6.1 6.1 0 0 0 18 15.1C18 12.6 16.8 11 15.9 9.8 15.6 11 15 11.8 14.2 12.3 14.6 9 14 5.2 12.3 1.8ZM12 21.2A3.2 3.2 0 0 1 8.8 18C8.8 16.6 9.6 15.7 10.5 14.7 11.1 14 11.6 13.4 11.9 12.6 12.4 13.6 13.3 14.1 14 14.9 14.7 15.7 15.2 16.6 15.2 18A3.2 3.2 0 0 1 12 21.2Z",
        "check": "M12 2.5A9.5 9.5 0 1 0 12 21.5 9.5 9.5 0 0 0 12 2.5ZM10.4 16.7L6.5 12.8 7.9 11.4 10.4 13.9 16.1 8.2 17.5 9.6Z"
    })
    readonly property bool hasGlyph: (root.name in paths)
    Shape {
        visible: root.hasGlyph
        width: 24; height: 24
        transform: Scale { xScale: root.size / 24; yScale: root.size / 24 }
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: root.color
            // Same rounded outline as ModeGlyph, so every icon shares one soft M3 Expressive weight.
            strokeColor: root.color
            strokeWidth: 1.2
            joinStyle: ShapePath.RoundJoin
            capStyle: ShapePath.RoundCap
            fillRule: ShapePath.OddEvenFill
            PathSvg { path: root.paths[root.name] ?? "" }
        }
    }
}
