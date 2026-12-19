pragma ComponentBehavior: Bound
import QtQuick
import "../components"
import "../telemetry"

// Full-screen lyric player inside PITWALL, built after x-shell's Player
// station: the active MPRIS player large on the left, synced LRCLIB lyrics
// on the right. The current line fills as it is sung; clicking a line or
// the seek bar seeks; Space toggles, Left/Right seek five seconds (the
// scene routes those keys here via the controller's lyric signals).
// `monitor` is MediaMonitor-shaped, `lyrics` is LyricsMonitor-shaped;
// both are duck-typed so tests drive them with plain objects.
Item {
    id: root
    required property var monitor
    required property var lyrics
    required property var spectrum
    signal toggleRequested()
    signal nextRequested()
    signal previousRequested()
    signal seekRequested(real t)

    readonly property real len: monitor.length ?? 0
    readonly property real pos: lyrics.pos ?? 0
    readonly property real frac: len > 0 ? Math.max(0, Math.min(1, pos / len)) : 0

    function mmss(s) {
        s = Math.max(0, Math.floor(Number(s) || 0));
        return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0");
    }
    function seekAt(fraction) {
        if (monitor.canSeek && len > 0)
            seekRequested(Math.max(0, Math.min(1, fraction)) * len);
    }

    Rectangle {
        anchors.fill: parent
        color: "#cc050505"
    }
    MouseArea { anchors.fill: parent }

    // ── header ──
    Item {
        x: 48; y: 48
        width: parent.width - 96
        height: 44
        Ink {
            text: "PIT RADIO"
            font.pixelSize: 20
            font.bold: true
            font.letterSpacing: 3
            color: "#d8d8d8"
        }
        Ink {
            x: 190; y: 5
            text: monitor.hasPlayer ? (monitor.identity + " · MPRIS").toUpperCase() : "NO PLAYER"
            color: "#8a8a8a"
        }
        Ink {
            anchors.right: parent.right
            y: 5
            text: "SPACE PLAY · ←→ SEEK · ESC BACK"
            color: "#8a8a8a"
        }
        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: 1
            color: "#454545"
        }
        Rectangle {
            anchors.bottom: parent.bottom
            width: 320; height: 3; y: -1
            color: "#d8d8d8"
        }
    }

    // ── record column ──
    Column {
        x: 96; y: 150
        width: 460
        spacing: 0

        Item {
            width: 460; height: 460
            Rectangle {
                anchors.fill: parent
                color: "#8c0b0b0b"
                border.color: "#8a8a8a"
                border.width: 1
                clip: true
                Image {
                    id: cover
                    anchors.fill: parent
                    visible: status === Image.Ready
                    source: root.monitor.hasPlayer ? root.monitor.artUrl : ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize: Qt.size(920, 920)
                }
                Ink {
                    visible: cover.status !== Image.Ready
                    x: 24; y: 24
                    width: parent.width - 48
                    text: (root.monitor.title || "NOTHING PLAYING").toUpperCase()
                    wrapMode: Text.Wrap
                    font.pixelSize: 52
                    font.bold: true
                    lineHeight: 0.95
                    color: "#dedede"
                }
            }
        }
        Item {
            width: parent.width
            height: visible ? 43 : 0
            visible: root.monitor.isPlaying
            Rectangle {
                width: parent.width
                height: 1
                color: "#333"
            }
            Waveform {
                y: 1
                width: parent.width
                height: 42
                spectrum: root.spectrum
            }
        }
        Ink {
            topPadding: 14
            width: parent.width
            elide: Text.ElideRight
            text: (root.monitor.album ?? "").toUpperCase()
            color: "#8a8a8a"
            font.letterSpacing: 1.5
        }
        Ink {
            topPadding: 8
            width: parent.width
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
            text: root.monitor.title || "Nothing playing"
            font.pixelSize: 40
            font.bold: true
            color: "#d8d8d8"
        }
        Ink {
            topPadding: 6
            width: parent.width
            elide: Text.ElideRight
            text: root.monitor.artist ?? ""
            font.pixelSize: 20
            color: "#a6a6a6"
        }

        Item {
            width: parent.width
            height: 52
            Text {
                x: 4; y: 0
                text: root.mmss(root.pos)
                color: "#8a8a8a"
                font.family: "IBM Plex Mono"
                font.pixelSize: 11
            }
            Text {
                anchors.right: parent.right
                y: 0
                text: "-" + root.mmss(root.len - root.pos)
                color: "#8a8a8a"
                font.family: "IBM Plex Mono"
                font.pixelSize: 11
            }
            Rectangle {
                y: 24
                width: parent.width
                height: 6
                color: "#222"
                Rectangle {
                    width: parent.width * root.frac
                    height: parent.height
                    color: "#dedede"
                }
                Rectangle {
                    x: parent.width * root.frac - 2
                    y: -6
                    width: 4; height: 18
                    color: "#d8d8d8"
                }
            }
            MouseArea {
                id: bar
                objectName: "seekBar"
                anchors.fill: parent
                y: 14
                height: 30
                cursorShape: Qt.PointingHandCursor
                onClicked: mouse => root.seekAt(mouse.x / width)
            }
        }

        Row {
            topPadding: 16
            spacing: 10

            component Ctl: MouseArea {
                id: ctl
                property string label: ""
                property bool enabledNow: true
                property string inkName: ""
                width: 72; height: 48
                cursorShape: enabledNow ? Qt.PointingHandCursor : Qt.ArrowCursor
                hoverEnabled: true
                Rectangle {
                    anchors.fill: parent
                    color: ctl.pressed ? "#242424" : ctl.containsMouse && ctl.enabledNow ? "#222" : "transparent"
                    border.color: ctl.enabledNow ? "#8a8a8a" : "#333"
                    border.width: 1
                }
                Ink {
                    objectName: ctl.inkName
                    anchors.centerIn: parent
                    text: ctl.label
                    font.pixelSize: 14
                    font.letterSpacing: 1.5
                    color: ctl.enabledNow ? "#d8d8d8" : "#555"
                }
            }
            Ctl {
                objectName: "lyricPrev"
                inkName: "lyricPrevLabel"
                label: "PREV"
                enabledNow: root.monitor.canPrevious
                onClicked: if (enabledNow) root.previousRequested()
            }
            Ctl {
                objectName: "lyricPlay"
                inkName: "lyricPlayLabel"
                width: 110
                label: root.monitor.isPlaying ? "PAUSE" : "PLAY"
                enabledNow: root.monitor.canToggle
                onClicked: if (enabledNow) root.toggleRequested()
            }
            Ctl {
                objectName: "lyricNext"
                inkName: "lyricNextLabel"
                label: "NEXT"
                enabledNow: root.monitor.canNext
                onClicked: if (enabledNow) root.nextRequested()
            }
        }
    }

    // ── lyrics ──
    Item {
        x: 640; y: 150
        width: root.width - 640 - 48
        height: root.height - 150 - 64

        Ink {
            objectName: "lyricState"
            text: ({
                loading: "LRCLIB · SEARCHING",
                synced: "LRCLIB · SYNCED · " + root.lyrics.lines.length + " LINES",
                plain: "LRCLIB · UNSYNCED",
                none: "LRCLIB · NOT FOUND",
                off: "LYRICS OFF · PITWALL_NO_LYRICS",
                idle: ""
            })[root.lyrics.state] ?? ""
            color: "#8a8a8a"
            font.letterSpacing: 1.5
        }
        Rectangle {
            y: 30
            width: parent.width
            height: 1
            color: "#454545"
        }

        Flickable {
            id: flick
            x: 0; y: 48
            width: parent.width
            height: parent.height - 48
            clip: true
            contentWidth: width
            contentHeight: lineCol.height
            boundsBehavior: Flickable.StopAtBounds
            Behavior on contentY { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }

            Column {
                id: lineCol
                width: parent.width

                Repeater {
                    model: root.lyrics.state === "synced" ? root.lyrics.lines : []
                    delegate: MouseArea {
                        id: row
                        required property int index
                        required property var modelData
                        objectName: "lyricLine" + index
                        width: flick.width
                        height: 48
                        cursorShape: Qt.PointingHandCursor
                        Ink {
                            x: 8
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 24
                            elide: Text.ElideRight
                            text: row.modelData.text
                            font.pixelSize: index === root.lyrics.line ? 27 : 19
                            font.weight: index === root.lyrics.line ? Font.Bold : Font.Normal
                            color: index === root.lyrics.line ? "#d8d8d8"
                                 : index < root.lyrics.line ? "#8a8a8a" : "#a6a6a6"
                        }
                        Rectangle {
                            visible: index === root.lyrics.line
                            x: 8; y: parent.height - 5
                            width: (parent.width - 24) * (root.lyrics.fill ?? 0)
                            height: 2
                            color: "#d8d8d8"
                        }
                        onClicked: root.seekRequested(row.modelData.t + 0.01)
                    }
                }
            }
            Text {
                visible: root.lyrics.state === "plain"
                width: parent.width
                text: root.lyrics.plain
                wrapMode: Text.Wrap
                color: "#bbb"
                font.family: "IBM Plex Mono"
                font.pixelSize: 18
                lineHeight: 1.35
            }
        }
        Connections {
            target: root.lyrics
            function onLineChanged() {
                const line = root.lyrics.line;
                if (line < 0)
                    return;
                const target = Math.max(0, line * 48 - flick.height * 0.35);
                flick.contentY = Math.min(target,
                    Math.max(0, flick.contentHeight - flick.height));
            }
        }

        Column {
            anchors.centerIn: parent
            width: parent.width
            spacing: 10
            visible: root.lyrics.state === "none" || root.lyrics.state === "off" || !root.monitor.hasPlayer
            Ink {
                objectName: "lyricEmpty"
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: root.lyrics.state === "off" ? "LYRICS ARE OFF" : "NO SYNCED LYRICS"
                font.pixelSize: 24
                font.bold: true
                color: "#666"
            }
            Ink {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                visible: root.lyrics.state === "none"
                text: "LRCLIB found nothing for this track"
                color: "#555"
            }
        }
        Ink {
            objectName: "lyricLoading"
            anchors.centerIn: parent
            visible: root.lyrics.state === "loading"
            text: "SEARCHING LRCLIB…"
            color: "#8a8a8a"
            font.letterSpacing: 1.5
        }
    }
}
