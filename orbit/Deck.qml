import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Ui

Item {
    id: deck
    required property var host
    readonly property var player: host.player
    readonly property string trackKey: JSON.stringify([player?.dbusName, host.title, host.artist, duration])
    readonly property real duration: player?.lengthSupported && isFinite(player.length) ? Math.max(0, player.length) : 0
    readonly property bool canSeek: !!player?.canSeek && duration > 0
    property int pulse: 0
    readonly property real position: {
        const tick = pulse
        return player?.positionSupported && isFinite(player.position) ? Math.max(0, player.position) : 0
    }
    readonly property color accent: host.accent
    readonly property int lyricSpace: lyrics.lines.length || lyrics.message ? Math.max(Style.space(27), line.implicitHeight + Style.space(10)) : 0
    implicitHeight: player ? Style.space(134) + lyricSpace : Style.space(86)
    Behavior on implicitHeight { NumberAnimation { duration: Style.duration(170); easing.type: Easing.OutCubic } }
    Translations { id: strings; directory: Qt.resolvedUrl("i18n") }
    Timer {
        interval: 500
        running: deck.visible && deck.host.showDeck && deck.host.playing
        repeat: true
        triggeredOnStart: true
        onTriggered: deck.pulse++
    }

    function timeLabel(seconds) {
        const whole = Math.max(0, Math.floor(seconds))
        return Math.floor(whole / 60) + ":" + String(whole % 60).padStart(2, "0")
    }
    function ask() {
        Quickshell.execDetached(["foot", "python3", Quickshell.env("HOME") + "/Work/shmuli/assistant.py", "--text"])
    }
    component Label: Text {
        textFormat: Text.PlainText
        font.family: "sans-serif"
        font.pixelSize: Style.space(12)
        color: "#f8f6f5"
        elide: Text.ElideRight
    }
    component Key: Rectangle {
        id: key
        required property string label
        property bool primary: false
        property bool glyph: false
        property bool highlighted: false
        readonly property bool hovered: hit.containsMouse
        signal clicked()
        height: Style.space(primary && glyph ? 36 : 28)
        width: glyph ? height : keyLabel.implicitWidth + Style.space(20)
        radius: height / 2
        opacity: enabled ? 1 : 0.35
        color: primary ? (hovered ? "#fff6ee" : deck.accent)
            : hovered || highlighted ? "#32ffffff" : glyph ? "transparent" : "#10ffffff"
        scale: hit.pressed ? 0.95 : 1
        Behavior on scale { NumberAnimation { duration: Style.duration(105); easing.type: Easing.OutCubic } }
        Behavior on color { ColorAnimation { duration: Style.duration(120) } }
        Label {
            id: keyLabel
            anchors.centerIn: parent
            font.family: key.glyph ? Style.font.family : "sans-serif"
            font.pixelSize: Style.space(key.glyph ? 17 : 12)
            font.weight: Font.DemiBold
            text: key.label
            color: key.primary ? "#19161a" : key.highlighted ? deck.accent : "#f7f2ef"
        }
        MouseArea {
            id: hit
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            hoverEnabled: true
            onClicked: key.clicked()
        }
    }

    Rectangle {
        x: Style.space(16)
        width: parent.width - 2*x
        height: 1
        color: "#23ffffff"
    }
    Column {
        visible: !deck.player
        anchors.horizontalCenter: parent.horizontalCenter
        y: Style.space(11)
        spacing: Style.space(9)
        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            color: deck.accent
            font.weight: Font.Medium
            text: strings.t("quick")
        }
        Row {
            spacing: Style.space(6)
            Key { label: strings.t("files"); onClicked: Quickshell.execDetached(["xdg-open", Quickshell.env("HOME")]) }
            Key { label: strings.t("browser"); onClicked: Quickshell.execDetached(["omarchy", "launch", "browser"]) }
            Key { label: strings.t("terminal"); onClicked: Quickshell.execDetached(["foot"]) }
            Key { label: strings.t("ask"); primary: true; onClicked: deck.ask() }
        }
    }

    Item {
        anchors.fill: parent
        anchors.leftMargin: Style.space(17)
        anchors.rightMargin: Style.space(17)
        visible: !!deck.player

        Item {
            id: top
            width: parent.width
            y: Style.space(12)
            height: Style.space(50)
            Rectangle {
                id: cover
                width: parent.height; height: width
                radius: Style.space(11)
                gradient: Gradient {
                    GradientStop { position: 0; color: Util.alpha(deck.accent, 0.33) }
                    GradientStop { position: 1; color: "#19ffffff" }
                }
                Label {
                    anchors.centerIn: parent
                    font.family: Style.font.family
                    font.pixelSize: Style.space(23)
                    color: deck.accent
                    text: "󰝚"
                    visible: art.status !== Image.Ready
                }
                // Flatpak browsers can report paths in a private /tmp. Only
                // ask Qt to decode the artwork if the file is available here.
                readonly property string localArt: {
                    const src = String(deck.player?.trackArtUrl || "")
                    if (!src.startsWith("file:///") || src.length >= 2048) return ""
                    try { return decodeURIComponent(src.slice(7)) } catch (_) { return "" }
                }
                property string checked: ""
                property string available: ""
                function checkArt() {
                    if (probe.running || !deck.visible || !localArt || checked === localArt) return
                    checked = localArt
                    probe.command = ["/usr/bin/test", "-f", checked]
                    probe.running = true
                }
                onLocalArtChanged: Qt.callLater(checkArt)
                onVisibleChanged: if (visible) Qt.callLater(checkArt)
                Process {
                    id: probe
                    onExited: (code, status) => {
                        cover.available = code === 0 ? cover.checked : ""
                        Qt.callLater(cover.checkArt)
                    }
                }
                SizedImage {
                    id: art
                    anchors.fill: parent
                    crop: true
                    url: deck.visible && cover.available && cover.available === cover.localArt ? deck.player.trackArtUrl : ""
                }
            }
            Column {
                anchors.left: cover.right
                anchors.leftMargin: Style.space(12)
                anchors.right: transport.left
                anchors.rightMargin: Style.space(8)
                anchors.verticalCenter: parent.verticalCenter
                spacing: Style.space(3)
                Label {
                    width: parent.width
                    font.pixelSize: Style.space(14)
                    font.weight: Font.DemiBold
                    maximumLineCount: 2
                    wrapMode: Text.Wrap
                    text: deck.host.title
                }
                Label { width: parent.width; color: "#c5bdba"; text: deck.host.artist }
            }
            Row {
                id: transport
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: Style.space(4)
                Key {
                    anchors.verticalCenter: parent.verticalCenter
                    label: "󰒮"; glyph: true
                    enabled: !!deck.player?.canGoPrevious
                    onClicked: deck.player.previous()
                }
                Key {
                    label: deck.host.playing ? "󰏤" : "󰐊"
                    primary: true; glyph: true
                    enabled: !!deck.player && (deck.player.canTogglePlaying || (deck.host.playing ? deck.player.canPause : deck.player.canPlay))
                    onClicked: {
                        if (deck.player.canTogglePlaying) deck.player.togglePlaying()
                        else if (deck.host.playing) deck.player.pause()
                        else deck.player.play()
                    }
                }
                Key {
                    anchors.verticalCenter: parent.verticalCenter
                    label: "󰒭"; glyph: true
                    enabled: !!deck.player?.canGoNext
                    onClicked: deck.player.next()
                }
            }
        }

        Label {
            id: elapsed
            anchors.verticalCenter: seek.verticalCenter
            font { family: Style.font.family; pixelSize: Style.space(10) }
            text: deck.timeLabel(deck.position)
            color: "#c5bdba"
        }
        MouseArea {
            id: seek
            y: Style.space(65)
            height: Style.space(23)
            anchors.left: elapsed.right
            anchors.leftMargin: Style.space(10)
            anchors.right: lengthLabel.left
            anchors.rightMargin: Style.space(10)
            enabled: deck.canSeek
            cursorShape: Qt.PointingHandCursor
            hoverEnabled: true
            onClicked: mouse => deck.player.position = Math.max(0, Math.min(1, mouse.x / width)) * deck.duration
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: Style.space(seek.containsMouse ? 6 : 4)
                radius: height / 2
                color: "#30ffffff"
                Rectangle {
                    width: parent.width * (deck.duration > 0 ? Math.min(1, deck.position / deck.duration) : 0)
                    height: parent.height; radius: parent.radius
                    color: deck.accent
                }
            }
        }
        Label {
            id: lengthLabel
            anchors.right: parent.right
            anchors.verticalCenter: seek.verticalCenter
            font { family: Style.font.family; pixelSize: Style.space(10) }
            text: deck.duration > 0 ? deck.timeLabel(deck.duration) : "—"
            color: "#c5bdba"
        }
        Lyrics {
            id: lyrics
            trackKey: deck.trackKey
            player: deck.player
            position: deck.position
            strings: strings
        }
        Label {
            id: line
            width: parent.width
            y: Style.space(89)
            maximumLineCount: 2
            wrapMode: Text.Wrap
            horizontalAlignment: Text.AlignHCenter
            text: lyrics.currentLine
            color: deck.accent
            MouseArea {
                anchors.fill: parent
                enabled: !lyrics.timed && lyrics.lines.length > 1
                cursorShape: Qt.PointingHandCursor
                onClicked: lyrics.step(1)
                onWheel: wheel => lyrics.step(wheel.angleDelta.y < 0 ? 1 : -1)
            }
        }
        Row {
            y: Style.space(92) + deck.lyricSpace
            width: parent.width
            spacing: Style.space(8)
            Key {
                id: lyricKey
                label: lyrics.pending ? "…" : lyrics.lines.length || lyrics.embedded ? strings.t("lyrics") : "LRCLIB"
                highlighted: lyrics.lines.length > 0
                enabled: !lyrics.pending && (!!lyrics.embedded || (!!deck.player?.trackArtist && !!deck.player?.trackTitle))
                onClicked: lyrics.toggle()
            }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - lyricKey.width - askKey.width - 2*parent.spacing
                text: lyricKey.hovered && !lyrics.lines.length && !lyrics.embedded ? strings.t("lookup") : String(deck.player?.identity || "").slice(0, 60)
                font.pixelSize: Style.space(11)
                color: lyricKey.hovered ? deck.accent : "#beb6b7"
            }
            Key { id: askKey; label: strings.t("ask"); onClicked: deck.ask() }
        }
    }
}
