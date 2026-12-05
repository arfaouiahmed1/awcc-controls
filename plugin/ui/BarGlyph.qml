import QtQuick
import QtQuick.Shapes
import qs.Common

// Filled vector glyphs on a 24-unit grid (even-odd cutouts), softened with a rounded outline.
Item {
    id: root
    property string name: "thermo"   // our own icon family: chip card vram bolt thermo gauge flame check fan battery plug heart clock disk shield sliders sun swap terminal cube puzzle alert info pencil dashboard pulse moon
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
        "battery": "M5 6.8H17A2.2 2.2 0 0 1 19.2 9V15A2.2 2.2 0 0 1 17 17.2H5A2.2 2.2 0 0 1 2.8 15V9A2.2 2.2 0 0 1 5 6.8ZM5.4 9H16.6A.6.6 0 0 1 17.2 9.6V14.4A.6.6 0 0 1 16.6 15H5.4A.6.6 0 0 1 4.8 14.4V9.6A.6.6 0 0 1 5.4 9ZM6.6 10.4H12.2V13.6H6.6ZM20.2 10H21.6V14H20.2Z",
        "plug": "M8 2.4H10V7H14V2.4H16V7H17.6V12A5.6 5.6 0 0 1 13 17.5V21.6H11V17.5A5.6 5.6 0 0 1 6.4 12V7H8Z",
        "heart": "M12 20.4C4.6 15.2 2.4 11.8 2.4 8.4C2.4 5.5 4.6 3.6 7 3.6C9 3.6 10.9 4.7 12 6.6C13.1 4.7 15 3.6 17 3.6C19.4 3.6 21.6 5.5 21.6 8.4C21.6 11.8 19.4 15.2 12 20.4Z",
        "clock": "M12 2.6A9.4 9.4 0 1 0 12 21.4A9.4 9.4 0 0 0 12 2.6ZM10.9 6.4H13.3V11.4L16.6 13.4L15.4 15.4L10.9 12.7Z",
        "disk": "M4.2 3.6H19.8A1.8 1.8 0 0 1 21.6 5.4V9.4A1.8 1.8 0 0 1 19.8 11.2H4.2A1.8 1.8 0 0 1 2.4 9.4V5.4A1.8 1.8 0 0 1 4.2 3.6ZM6.4 6.1A1.4 1.4 0 1 0 6.4 8.7A1.4 1.4 0 0 0 6.4 6.1ZM4.2 12.8H19.8A1.8 1.8 0 0 1 21.6 14.6V18.6A1.8 1.8 0 0 1 19.8 20.4H4.2A1.8 1.8 0 0 1 2.4 18.6V14.6A1.8 1.8 0 0 1 4.2 12.8ZM6.4 15.3A1.4 1.4 0 1 0 6.4 17.9A1.4 1.4 0 0 0 6.4 15.3Z",
        "shield": "M12 2.4L20 5.4V11.4C20 16.2 16.6 19.8 12 21.6C7.4 19.8 4 16.2 4 11.4V5.4ZM10.7 15.4L7 11.7L8.6 10.1L10.7 12.2L15.4 7.5L17 9.1Z",
        "shieldplus": "M12 2.4L20 5.4V11.4C20 16.2 16.6 19.8 12 21.6C7.4 19.8 4 16.2 4 11.4V5.4ZM10.6 7.4V10.6H7.4V13.4H10.6V16.6H13.4V13.4H16.6V10.6H13.4V7.4Z",
        "sliders": "M3 4.9H11.2V7.1H3ZM18.8 4.9H21V7.1H18.8ZM13 3.4H17V8.6H13ZM3 10.9H3.4V13.1H3ZM10.8 10.9H21V13.1H10.8ZM5 9.4H9V14.6H5ZM3 16.9H9.2V19.1H3ZM16.8 16.9H21V19.1H16.8ZM11 15.4H15V20.6H11Z",
        "sun": "M12 7A5 5 0 1 0 12 17A5 5 0 0 0 12 7ZM10.9 1.8H13.1V4.8H10.9ZM10.9 19.2H13.1V22.2H10.9ZM1.8 10.9H4.8V13.1H1.8ZM19.2 10.9H22.2V13.1H19.2ZM4.6 6.2L6.2 4.6L8.4 6.8L6.8 8.4ZM17.6 4.6L19.4 6.2L17.2 8.4L15.6 6.8ZM4.6 17.8L6.8 15.6L8.4 17.2L6.2 19.4ZM19.4 17.8L17.8 19.4L15.6 17.2L17.2 15.6Z",
        "swap": "M3 4.4H14.4V2L20.8 6.2L14.4 10.4V8H3ZM21 16H9.6V13.6L3.2 17.8L9.6 22V19.6H21Z",
        "terminal": "M4.4 3.8H19.6A2.4 2.4 0 0 1 22 6.2V17.8A2.4 2.4 0 0 1 19.6 20.2H4.4A2.4 2.4 0 0 1 2 17.8V6.2A2.4 2.4 0 0 1 4.4 3.8ZM6 8.4L10.2 12L6 15.6L4.8 14L7.6 12L4.8 10ZM12 14.2H17.6V16.2H12Z",
        "cube": "M12 2.2L20.6 7V17L12 21.8L3.4 17V7ZM12 11.4L18.2 7.9L12 4.5L5.8 7.9ZM11 13.2L5.4 10V15.8L11 19Z",
        "puzzle": "M4.6 5H9V3.2A2.2 2.2 0 0 1 13.4 3.2V5H17.8A1.6 1.6 0 0 1 19.4 6.6V11H21A2.2 2.2 0 0 1 21 15.4H19.4V19.8A1.6 1.6 0 0 1 17.8 21.4H13.4V19.8A2.2 2.2 0 0 0 9 19.8V21.4H4.6A1.6 1.6 0 0 1 3 19.8V15.4H4.6A2.2 2.2 0 0 0 4.6 11H3V6.6A1.6 1.6 0 0 1 4.6 5Z",
        "alert": "M12 2.6A9.4 9.4 0 1 0 12 21.4A9.4 9.4 0 0 0 12 2.6ZM10.7 6.6H13.3V13H10.7ZM10.7 14.8H13.3V17.4H10.7Z",
        "info": "M12 2.6A9.4 9.4 0 1 0 12 21.4A9.4 9.4 0 0 0 12 2.6ZM10.7 10.4H13.3V17.4H10.7ZM10.7 6.6H13.3V9H10.7Z",
        "pencil": "M3 17.4L15.4 5L19 8.6L6.6 21H3ZM17 3.4L18.4 2L22 5.6L20.6 7Z",
        "dashboard": "M3 3H10.4V12H3ZM13.6 3H21V8.4H13.6ZM3 15.2H10.4V21H3ZM13.6 11.6H21V21H13.6Z",
        "pulse": "M2.6 10.6H7.2L9.4 4.8L13.6 18.2L15.4 10.6H21.4V13.4H17.4L14.4 21L9.2 9.4L8.8 13.4H2.6Z",
        "moon": "M20.4 14.6A8.8 8.8 0 1 1 9.4 3.6A7 7 0 0 0 20.4 14.6Z",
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
