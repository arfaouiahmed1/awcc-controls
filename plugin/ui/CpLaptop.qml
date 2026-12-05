import QtQuick
import QtQuick.Shapes
import Quickshell.Io
import qs.Common
import qs.Widgets
import qs.DCommon.Widgets
import "../Photos.js" as Photos

// The laptop: Dell's photo of this model with your wallpaper on its screen, or a drawn laptop when there's no photo.
Item {
    id: root
    property var service: null
    property string model: service?.snapshot?.device_model ?? ""
    // "dell" (default) downloads the photo once into the cache; "drawn" never contacts Dell.
    property string photoChoice: "dell"
    signal choiceMade(string choice)
    readonly property var entry: Photos.forModel(model)
    property string photoPath: ""
    readonly property bool usePhoto: photoChoice === "dell" && photoPath !== "" && photo.status === Image.Ready
    readonly property string wallpaper: {
        var w = SessionData.wallpaperPath ?? "";
        return w && w[0] !== "#" ? (w.indexOf("://") > 0 ? w : "file://" + w) : "";
    }
    readonly property color wallpaperColor: (SessionData.wallpaperPath ?? "")[0] === "#" ? SessionData.wallpaperPath : Theme.primaryContainer
    implicitHeight: 300

    Process {
        id: fetch
        stdout: StdioCollector { onStreamFinished: { var path = text.trim(); if (path) root.photoPath = "file://" + path; } }
    }
    // Set here, not bound: change handlers can run before a bound command catches up with the new model.
    function load() {
        if (photoChoice !== "dell" || !entry || photoPath || fetch.running || !service?.executable) return;
        fetch.command = [service.executable, "photo", entry.url];
        fetch.running = true;
    }
    onServiceChanged: load()
    onPhotoChoiceChanged: load()
    onEntryChanged: { photoPath = ""; load(); }
    Component.onCompleted: load()

    // Dell's photo, with the wallpaper fitted into the display's rectangle.
    Image {
        id: photo
        objectName: "laptopPhoto"
        width: parent.width; height: drawn.room
        source: root.photoChoice === "dell" ? root.photoPath : ""
        fillMode: Image.PreserveAspectFit
        smooth: true; mipmap: true
        asynchronous: true
        visible: root.usePhoto
        readonly property real shownW: paintedWidth
        readonly property real shownH: paintedHeight
        readonly property real offX: (width - paintedWidth) / 2
        readonly property real offY: (height - paintedHeight) / 2
        Item {
            readonly property var r: root.entry?.screen ?? null
            visible: !!r
            x: photo.offX + (r ? r[0] : 0) * photo.shownW
            y: photo.offY + (r ? r[1] : 0) * photo.shownH
            width: (r ? r[2] - r[0] : 0) * photo.shownW
            height: (r ? r[3] - r[1] : 0) * photo.shownH
            clip: true
            Rectangle { anchors.fill: parent; color: root.wallpaperColor }
            Image { anchors.fill: parent; source: root.wallpaper; fillMode: Image.PreserveAspectCrop; asynchronous: true; smooth: true; sourceSize.width: 900 }
        }
    }

    // Drawn laptop: a lid with your wallpaper and a slim base, in the theme's colours.
    Item {
        id: drawn
        objectName: "laptopDrawn"
        visible: !root.usePhoto
        readonly property real room: parent.height - (consent.visible ? consent.height + 12 : 0)
        readonly property real lidW: Math.min(parent.width * 0.78, (room - 24) * 1.6)
        readonly property real lidH: lidW / 1.6
        width: lidW * 1.16; height: lidH + 22
        anchors.horizontalCenter: parent.horizontalCenter
        y: (room - height) / 2
        Rectangle {
            id: lid
            x: (parent.width - drawn.lidW) / 2
            width: drawn.lidW; height: drawn.lidH
            radius: 14
            color: Theme.surfaceContainerHighest
            border.color: Theme.withAlpha(Theme.outline, 0.4)
            Rectangle {
                anchors.fill: parent; anchors.margins: 9; anchors.bottomMargin: 16
                radius: 6
                clip: true
                color: root.wallpaperColor
                Image { anchors.fill: parent; source: root.wallpaper; fillMode: Image.PreserveAspectCrop; asynchronous: true; smooth: true; sourceSize.width: 900 }
            }
        }
        Shape {
            y: lid.height
            width: parent.width; height: 22
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: Theme.surfaceContainerHighest
                strokeColor: Theme.withAlpha(Theme.outline, 0.4)
                startX: lid.x - 4; startY: 0
                PathLine { x: lid.x + lid.width + 4; y: 0 }
                PathLine { x: drawn.width; y: 14 }
                PathQuad { x: drawn.width - 10; y: 22; controlX: drawn.width; controlY: 22 }
                PathLine { x: 10; y: 22 }
                PathQuad { x: 0; y: 14; controlX: 0; controlY: 22 }
                PathLine { x: lid.x - 4; y: 0 }
            }
        }
        Rectangle { y: lid.height + 2; anchors.horizontalCenter: parent.horizontalCenter; width: lid.width * 0.16; height: 4; radius: 2; color: Theme.withAlpha(Theme.outline, 0.35) }
    }

    // First visit, with a photo available: ask before contacting dell.com.
    Rectangle {
        id: consent
        objectName: "photoConsent"
        visible: root.photoChoice === "ask" && !!root.entry
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        width: Math.min(parent.width, consentRow.implicitWidth + 32)
        height: consentRow.implicitHeight + 20
        radius: height / 2
        color: Theme.surfaceContainerHighest
        Row {
            id: consentRow
            anchors.centerIn: parent
            spacing: Theme.spacingS
            StyledText { anchors.verticalCenter: parent.verticalCenter; text: "Show your laptop's photo from dell.com?"; font.pixelSize: Theme.fontSizeSmall }
            DButton { text: "Show"; variant: "filled"; buttonHeight: 32; onClicked: root.choiceMade("dell") }
            DButton { text: "No"; variant: "text"; buttonHeight: 32; onClicked: root.choiceMade("drawn") }
        }
    }
}
