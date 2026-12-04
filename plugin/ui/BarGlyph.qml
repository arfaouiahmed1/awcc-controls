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
        "chip": "M6.4 6H17.6A2.6 2.6 0 0 1 20.2 8.6V15.4A2.6 2.6 0 0 1 17.6 18H6.4A2.6 2.6 0 0 1 3.8 15.4V8.6A2.6 2.6 0 0 1 6.4 6ZM10.2 9.4A0.8 0.8 0 0 0 9.4 10.2V13.8A0.8 0.8 0 0 0 10.2 14.6H13.8A0.8 0.8 0 0 0 14.6 13.8V10.2A0.8 0.8 0 0 0 13.8 9.4ZM7.4 2.6H8.6V4.8H7.4ZM11.4 2.6H12.6V4.8H11.4ZM15.4 2.6H16.6V4.8H15.4ZM7.4 19.2H8.6V21.4H7.4ZM11.4 19.2H12.6V21.4H11.4ZM15.4 19.2H16.6V21.4H15.4Z",
        // GPU: a card with one fan ring and hub, one vent and the PCIe edge; few, large cutouts that survive 16 px.
        "card": "M4.4 4.6H19.6A2.4 2.4 0 0 1 22 7V14.2A2.4 2.4 0 0 1 19.6 16.6H4.4A2.4 2.4 0 0 1 2 14.2V7A2.4 2.4 0 0 1 4.4 4.6ZM9.6 6.6A4 4 0 1 0 9.6 14.6A4 4 0 1 0 9.6 6.6ZM9.6 9.4A1.2 1.2 0 1 1 9.6 11.8A1.2 1.2 0 1 1 9.6 9.4ZM16.4 7.6A0.9 0.9 0 0 0 15.5 8.5V12.7A0.9 0.9 0 0 0 17.3 12.7V8.5A0.9 0.9 0 0 0 16.4 7.6ZM5 18.4H14.6A0.9 0.9 0 0 1 14.6 20.2H5A0.9 0.9 0 0 1 5 18.4Z",
        // VRAM: distinct memory stick with three die modules and gold-finger pins.
        "vram": "M3.8 6.2H20.2A1.8 1.8 0 0 1 22 8V14.8A1.8 1.8 0 0 1 20.2 16.6H3.8A1.8 1.8 0 0 1 2 14.8V8A1.8 1.8 0 0 1 3.8 6.2ZM4.8 8.8V14H8.2V8.8ZM10.3 8.8V14H13.7V8.8ZM15.8 8.8V14H19.2V8.8ZM5.4 17.6H7.6V19.8H5.4ZM9.4 17.6H11.6V19.8H9.4ZM13.4 17.6H15.6V19.8H13.4ZM17.4 17.6H19.6V19.8H17.4Z",
        // Power: bold lightning bolt matching Performance's crisp energy.
        "bolt": "M13.6 2.2L5.0 13.4H10.8L9.6 21.8L19.0 10.2H13.0Z",
        // Temperature / Temp wall: sleek rounded thermometer stem + bulb, clean mercury cutout.
        "thermo": "M12 2.4A3 3 0 0 0 9 5.4V12.8A4.9 4.9 0 1 0 15 12.8V5.4A3 3 0 0 0 12 2.4ZM11 5.6A1 1 0 0 1 13 5.6V13.8H11ZM12 14.8A2.1 2.1 0 1 1 12 19A2.1 2.1 0 1 1 12 14.8Z",
        // RPM / Tachometer: sleek open-bottom speedometer arc with angled needle and hub.
        "gauge": "M5.64 19.36A9 9 0 1 1 18.36 19.36L16.53 17.53A6.4 6.4 0 1 0 7.47 17.53ZM10.1 13A1.9 1.9 0 1 0 13.9 13A1.9 1.9 0 1 0 10.1 13ZM13.5 11.3L16.9 8.1L14.7 12.5Z",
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
