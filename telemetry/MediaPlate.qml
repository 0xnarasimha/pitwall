pragma ComponentBehavior: Bound
import QtQuick
import "../components"

// Click the now-playing card to open the full player. `monitor` is duck-typed
// ({hasPlayer,title,artist,artUrl,isPlaying,canToggle,canNext,canPrevious})
// so tests can drive it with a plain object. Artwork is desaturated to
// keep the strict monochrome sheet.
DraftFrame {
    id: plate
    required property var monitor
    required property var spectrum
    signal playPauseRequested()
    signal nextRequested()
    signal previousRequested()
    signal openRequested()
    width: 292
    height: 168
    ink: "#a6a6a6"
    notch: 10
    weight: 1
    border.color: "#555"

    MouseArea {
        anchors.fill: parent
        enabled: plate.monitor.hasPlayer
        cursorShape: Qt.PointingHandCursor
        onClicked: plate.openRequested()
    }
    Ink {
        objectName: "mediaHeader"
        x: 12; y: 9
        text: plate.monitor.hasPlayer ? "NOW PLAYING" : "MEDIA"
        font.letterSpacing: 1.5
        color: "#cccccc"
    }
    Ink {
        objectName: "mediaState"
        anchors.right: parent.right
        anchors.rightMargin: 12
        y: 9
        text: !plate.monitor.hasPlayer ? "" : plate.monitor.isPlaying ? "PLAYING" : "PAUSED"
        color: "#8a8a8a"
        font.letterSpacing: 1.2
    }
    Rectangle { x: 12; y: 28; width: parent.width - 24; height: 1; color: "#454545" }

    Item {
        x: 12; y: 38
        width: 72; height: 72
        clip: true
        Rectangle {
            anchors.fill: parent
            color: "#111"
            border.color: "#454545"
            border.width: 1
        }
        Image {
            id: art
            anchors.fill: parent
            visible: status === Image.Ready
            source: plate.monitor.hasPlayer ? plate.monitor.artUrl : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            sourceSize: Qt.size(144, 144)
        }
        Ink {
            anchors.centerIn: parent
            visible: art.status !== Image.Ready
            text: (plate.monitor.title || "?").slice(0, 1).toUpperCase()
            font.pixelSize: 26
            font.bold: true
            color: "#666"
        }
    }
    Ink {
        objectName: "mediaTitle"
        x: 96; y: 40
        width: parent.width - 108
        elide: Text.ElideRight
        text: plate.monitor.hasPlayer ? (plate.monitor.title || "Unknown title") : "Nothing playing"
        font.pixelSize: 15
        font.weight: Font.Medium
        color: "#d8d8d8"
    }
    Ink {
        objectName: "mediaArtist"
        x: 96; y: 64
        width: parent.width - 108
        elide: Text.ElideRight
        text: plate.monitor.artist ?? ""
        color: "#a6a6a6"
    }
    Waveform {
        x: 96; y: 86
        width: parent.width - 108
        height: 24
        visible: plate.monitor.isPlaying
        spectrum: plate.spectrum
    }
    Rectangle { x: 12; y: 118; width: parent.width - 24; height: 1; color: "#454545" }

    component TransportButton: MouseArea {
        id: button
        required property string label
        required property bool enabledNow
        property string inkName: ""
        width: 80
        height: 34
        y: 126
        // Always enabled so clicks never fall through to the card's
        // click-to-open area; handlers guard on enabledNow instead.
        cursorShape: enabledNow ? Qt.PointingHandCursor : Qt.ArrowCursor
        hoverEnabled: true
        Rectangle {
            anchors.fill: parent
            anchors.margins: 3
            color: button.pressed ? "#242424" : button.containsMouse && button.enabledNow ? "#222" : "transparent"
            border.color: button.enabledNow ? "#666" : "#333"
            border.width: 1
        }
        Ink {
            objectName: button.inkName
            anchors.centerIn: parent
            text: button.label
            font.letterSpacing: 1.2
            color: button.enabledNow ? "#dedede" : "#555"
        }
    }
    TransportButton {
        x: 12
        label: "PREV"
        enabledNow: plate.monitor.canPrevious
        onClicked: if (enabledNow) plate.previousRequested()
    }
    TransportButton {
        x: 104
        width: 84
        inkName: "mediaPlay"
        label: plate.monitor.isPlaying ? "PAUSE" : "PLAY"
        enabledNow: plate.monitor.canToggle
        onClicked: if (enabledNow) plate.playPauseRequested()
    }
    TransportButton {
        x: 200
        label: "NEXT"
        enabledNow: plate.monitor.canNext
        onClicked: if (enabledNow) plate.nextRequested()
    }
}
