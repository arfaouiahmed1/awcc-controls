import QtQuick
import Quickshell.Io
import qs.Common
import qs.Services
import qs.DCommon.Widgets
import "." as Local

// About: the version you run, a manual update check against GitHub, who made it, and what it stands on.
Column {
    id: root
    required property var service
    property bool motionEnabled: true
    property var manifest: ({})
    property var check: null
    readonly property string version: manifest.version ?? ""
    readonly property string repo: manifest.repo ?? "https://github.com/arfaouiahmed1/awcc-controls"
    spacing: Theme.spacingM

    FileView {
        path: Qt.resolvedUrl("../plugin.json")
        onLoaded: { try { root.manifest = JSON.parse(text()); } catch (e) { root.manifest = ({}); } }
    }
    Process {
        id: probe
        command: [root.service?.executable ?? "awcc-controls", "update-check", root.version || "0"]
        stdout: StdioCollector { onStreamFinished: { try { root.check = JSON.parse(text); } catch (e) { root.check = {error: "Could not read the answer."}; } } }
    }
    function open(url) { Qt.openUrlExternally(url); }

    Grid {
        id: pair
        width: parent.width
        spacing: Theme.spacingM
        columns: width >= 860 ? 2 : 1
        readonly property real cell: (width - spacing * (columns - 1)) / columns

        Local.CpCard {
            id: versionCard
            objectName: "aboutVersion"
            width: pair.cell
            height: pair.columns === 2 ? Math.max(implicitHeight, devCard.implicitHeight) : implicitHeight
            family: "primary"
            title: manifest.name ?? "AWCC Controls"
            subtitle: "Modes, CPU limits and fans for Dell gaming laptops"
            icon: "mode_fan"; shape: "softBurst"
            Row {
                spacing: Theme.spacingL
                Local.ShapeIcon {
                    glyph: "fan"; shape: "cookie9"; size: 104; glyphScale: 0.62
                    color: Theme.onPrimaryContainer
                    container: Theme.withAlpha(Theme.onPrimaryContainer, 0.16)
                    spinning: root.motionEnabled; period: 4200
                    anchors.verticalCenter: parent.verticalCenter
                }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    StyledText { text: "Version"; color: Theme.withAlpha(Theme.onPrimaryContainer, 0.75) }
                    StyledText {
                        text: root.version ? root.version : "–"
                        color: Theme.onPrimaryContainer
                        font.pixelSize: Theme.fontSizeXLarge * 2.3
                        font.weight: Font.Black
                        font.variableAxes: ({wght: 900, wdth: 85})
                        font.features: ({tnum: 1})
                    }
                }
            }
            Flow {
                width: parent.width
                spacing: Theme.spacingS
                DButton {
                    objectName: "updateCheck"
                    text: probe.running ? "Checking…" : "Check for updates"
                    variant: "filled"
                    enabled: !probe.running && root.version !== ""
                    onClicked: { root.check = null; probe.running = true; }
                }
                DButton { text: "Release notes"; variant: "tonal"; visible: !!root.check?.url; onClicked: root.open(root.check.url) }
                DButton { text: "Changelog"; variant: "tonal"; onClicked: root.open(root.repo + "/blob/main/CHANGELOG.md") }
            }
                StyledText {
                    objectName: "updateResult"
                    width: parent.width
                    wrapMode: Text.WordWrap
                    color: root.check?.newer ? Theme.onPrimaryContainer : Theme.withAlpha(Theme.onPrimaryContainer, 0.8)
                    font.weight: root.check?.newer ? Font.Bold : Font.Normal
                    text: probe.running ? "Asking GitHub…" : !root.check ? "Only asks GitHub when you press the button."
                        : root.check.error ? root.check.error
                        : root.check.message ? root.check.message
                        : root.check.newer ? root.check.latest + " is out (" + (root.check.published ?? "") + ")"
                        : "You're on the latest release (" + (root.check.latest ?? root.version) + ")."
                }
            Rectangle {
                visible: !!root.check?.newer
                width: parent.width; height: updateCommand.implicitHeight + 24; radius: 18
                color: Theme.withAlpha(Theme.onPrimaryContainer, 0.12)
                StyledText {
                    id: updateCommand
                    x: 16; anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 32
                    text: "sh system/update.sh"
                    font.family: "monospace"
                    color: Theme.onPrimaryContainer
                }
            }
        }

        Local.CpCard {
            id: devCard
            objectName: "aboutDeveloper"
            width: pair.cell
            height: pair.columns === 2 ? Math.max(implicitHeight, versionCard.implicitHeight) : implicitHeight
            title: "Developer"
            subtitle: "Made on a Dell G15 5520"
            icon: "terminal"; shape: "puffy"
            Row {
                spacing: Theme.spacingM
                Local.ShapeIcon { glyph: ""; icon: "favorite"; shape: "cookie9"; size: 72; color: Theme.primary; anchors.verticalCenter: parent.verticalCenter }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    StyledText { text: manifest.author ?? "Ahmed Arfaoui"; font.pixelSize: Theme.fontSizeXLarge; font.weight: Font.Black; font.variableAxes: ({wght: 850, wdth: 90}) }
                    StyledText { text: "@arfaouiahmed1 on GitHub"; color: Theme.surfaceVariantText }
                }
            }
            Flow {
                width: parent.width
                spacing: Theme.spacingS
                DButton { text: "GitHub profile"; variant: "tonal"; onClicked: root.open("https://github.com/arfaouiahmed1") }
                DButton { text: "Source code"; variant: "tonal"; onClicked: root.open(root.repo) }
                DButton { text: "Report a problem"; variant: "tonal"; onClicked: root.open(root.repo + "/issues") }
            }
            StyledText {
                width: parent.width
                wrapMode: Text.WordWrap
                color: Theme.surfaceVariantText
                text: "A side project, tested on one machine. Hardware reports and pull requests are welcome."
            }
        }
    }

    Local.CpCard {
        objectName: "aboutStack"
        title: "Built on"
        subtitle: "Not affiliated with Dell or Alienware"
        icon: "extension"; shape: "gem"
        Local.CpTiles {
            width: parent.width
            Local.CpTile { label: "Shell"; icon: "dashboard"; value: "DMS " + String(manifest.requires_dms ?? "").replace(">=", "≥ ") }
            Local.CpTile { label: "Firmware access"; icon: "terminal"; value: "AWCC for Linux" }
            Local.CpTile { label: "License"; icon: "check"; value: "GPL-3.0" }
            Local.CpTile { label: "Runs on"; icon: "info"; value: "Quickshell" }
        }
        DButton {
            text: "Plugin settings"
            variant: "tonal"
            onClicked: PopoutService.openSettingsWithTab("plugin:awccControls")
        }
    }
}
