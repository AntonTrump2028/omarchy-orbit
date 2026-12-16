import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import qs.Commons
import qs.Commons as Commons

Item {
    id: island
    required property var bar
    required property var surface
    required property int headerHeight
    // Let each wing carry its own buttons out from the center.
    readonly property int inset: Style.space(25) + (widgetsOpacity > 0 ? Math.round((fullSpan - span) / 2) : 0)
    readonly property int extra: Style.space(186)
    readonly property int deckWidth: Math.min(width - 32, Style.space(406))
    readonly property int deckHeight: deck.implicitHeight
    readonly property int compactWidth: Math.min(width, Math.ceil(brief.implicitWidth + Style.space(30)))
    readonly property color accent: Util.mix(Qt.color("#ffd4b1"), Commons.Color.accent, 0.22)
    readonly property color ink: Util.mix(Qt.color("#111116"), Commons.Color.background, 0.14)
    readonly property var monitor: surface.screen ? Hyprland.monitorFor(surface.screen) : null
    readonly property int workspaceId: monitor?.activeWorkspace?.id ?? 0
    readonly property var player: {
        const players = Mpris.players.values
        let paused = null
        for (const p of players) {
            if (!p || (!p.trackTitle && !p.trackArtist)) continue
            if (p.isPlaying) return p
            if (!paused) paused = p
        }
        return paused
    }
    readonly property bool playing: !!player && player.isPlaying
    readonly property string title: String(player?.trackTitle || player?.trackArtist || "").slice(0, 320)
    readonly property string artist: String((player?.trackTitle && player?.trackArtist) || player?.identity || "").slice(0, 180)

    // One observer on the surface, including the native widget row. The
    // Wayland input region excludes the empty area beside the drop-down.
    HoverHandler { id: pointer; parent: island.surface.contentItem; blocking: false }
    readonly property bool hasPanel: !!bar.activePopout &&
        bar.sameWindow(bar.targetWindow(bar.activePopout), surface)
    readonly property bool held: hasPanel || surface.dragActive
    property bool revealed: false
    readonly property bool expanded: visible && (revealed || held)
    readonly property bool showDeck: expanded && !held
    readonly property bool inside: visible && (pointer.hovered || held)
    onInsideChanged: {
        if (inside) {
            leave.stop()
            if (!revealed) enter.restart()
        } else {
            enter.stop()
            if (revealed) leave.restart()
        }
    }
    onVisibleChanged: if (!visible) revealed = false
    Timer { id: enter; interval: 85; onTriggered: island.revealed = island.inside }
    Timer { id: leave; interval: 245; onTriggered: if (!island.inside) island.revealed = false }

    // This transition was requested even when Hyprland animations are off.
    // Only the island uses local timings. Native menus keep the system setting.
    property real breadth: expanded ? 1 : 0
    Behavior on breadth {
        SequentialAnimation {
            PauseAnimation { duration: island.expanded ? 0 : 55 }
            NumberAnimation {
                duration: island.expanded ? 295 : 215
                easing.type: Easing.Bezier
                easing.bezierCurve: [0.26, 0.12, 0.22, 1, 1, 1]
            }
        }
    }
    property real depth: showDeck ? 1 : 0
    Behavior on depth {
        SequentialAnimation {
            PauseAnimation { duration: island.showDeck ? 65 : 0 }
            NumberAnimation {
                duration: island.showDeck ? 290 : 170
                easing.type: Easing.OutCubic
            }
        }
    }
    readonly property real widgetsOpacity: visible ? Math.max(0, (breadth - 0.63) / 0.37) : 0
    readonly property real fullSpan: width - 2 * Style.space(10)
    readonly property real span: compactWidth + (fullSpan - compactWidth) * breadth
    readonly property real drop: Math.min(1, Math.max(0, (breadth - 0.33) * 2)) * depth
    readonly property real front: drop * deckHeight

    // Single continuous contour, with inward curves where the two wings
    // meet the player. Keep a single border even mid-transition.
    Shape {
        id: shellShape
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: Qt.rgba(1, 0.91, 0.82, 0.21)
            strokeWidth: 1
            fillColor: island.ink
            joinStyle: ShapePath.RoundJoin
            PathSvg {
                path: {
                    const mid = island.width / 2
                    const x = mid - island.span / 2 + 0.5
                    const y = 2.5
                    const right = island.width - x
                    const base = island.headerHeight - 1.5
                    const r = (base - y) / 2
                    const h = island.front
                    const bottom = base + h
                    const lip = Math.min(Style.space(15), h * 0.38, Math.max(0, (island.span - island.deckWidth) / 2 - r))
                    const corner = Math.min(Style.space(23), h * 0.55)
                    const l = Math.max(x + r + lip, mid - island.deckWidth / 2)
                    const u = island.width - l
                    // Grow the top into the screen edge while the bottom of
                    // each wing keeps its existing footprint and height.
                    const attach = island.breadth
                    const topLeft = (x+r) * (1-attach)
                    const topRight = island.width - topLeft
                    const top = y * (1-attach) - attach
                    const k = 0.55228475
                    const shoulder = right * (1-attach) + (right-r*0.5) * attach
                    const waist = y+r
                    return 'M ' + topLeft + ' ' + top + ' H ' + topRight +
                        ' C ' + ((right-r+k*r)*(1-attach)+(topRight-r*0.45)*attach) + ' ' + top +
                        ' ' + shoulder + ' ' + ((y+r-k*r)*(1-attach)) +
                        ' ' + shoulder + ' ' + waist +
                        ' C ' + shoulder + ' ' + (y+r+k*r) +
                        ' ' + (right-r+k*r) + ' ' + base +
                        ' ' + (right-r) + ' ' + base +
                        ' H ' + (u+lip) + ' q ' + (-lip) + ' 0 ' + (-lip) + ' ' + lip +
                        ' V ' + (bottom-corner) + ' q 0 ' + corner + ' ' + (-corner) + ' ' + corner +
                        ' H ' + (l+corner) + ' q ' + (-corner) + ' 0 ' + (-corner) + ' ' + (-corner) +
                        ' V ' + (base+lip) + ' q 0 ' + (-lip) + ' ' + (-lip) + ' ' + (-lip) +
                        ' H ' + (x+r) +
                        ' C ' + (x+r-k*r) + ' ' + base +
                        ' ' + (island.width-shoulder) + ' ' + (y+r+k*r) +
                        ' ' + (island.width-shoulder) + ' ' + waist +
                        ' C ' + (island.width-shoulder) + ' ' + ((y+r-k*r)*(1-attach)) +
                        ' ' + (island.width-((right-r+k*r)*(1-attach)+(topRight-r*0.45)*attach)) + ' ' + top +
                        ' ' + topLeft + ' ' + top + ' Z'
                }
            }
        }
    }

    SystemClock { id: clock; precision: SystemClock.Minutes }
    Row {
        id: brief
        anchors.horizontalCenter: parent.horizontalCenter
        y: 1
        height: island.headerHeight
        spacing: Style.space(10)
        opacity: Math.max(0, 1 - island.breadth * 3)
        visible: opacity > 0
        Rectangle {
            width: Style.space(20); height: Style.space(18); radius: height / 2
            anchors.verticalCenter: parent.verticalCenter
            color: Util.alpha(island.accent, 0.16)
            Text {
                anchors.centerIn: parent
                textFormat: Text.PlainText
                text: island.workspaceId > 0 ? I18n.formatNumber((island.workspaceId - 1) % 10 + 1) : "·"
                font { family: Style.font.family; pixelSize: Style.space(11); bold: true }
                color: island.accent
            }
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText
            text: clock.date.toLocaleTimeString(Qt.locale(I18n.formatLocale), "HH:mm")
            font { family: Style.font.family; pixelSize: Style.space(13); bold: true }
            color: "#fffaf5"
        }
        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(2)
            height: Style.space(16)
            Repeater {
                model: 4
                Rectangle {
                    id: stick
                    required property int index
                    anchors.verticalCenter: parent.verticalCenter
                    width: Style.space(2); radius: width / 2
                    color: island.accent
                    height: Style.space(island.playing ? [6,12,8,4][index] : island.player ? 7 : [3,5,5,3][index])
                    transform: Scale {
                        id: pulse
                        origin.y: stick.height / 2
                    }
                    SequentialAnimation {
                        running: brief.visible && island.playing && !Style.reduceMotion
                        loops: Animation.Infinite
                        onRunningChanged: if (!running) pulse.yScale = 1
                        NumberAnimation { target: pulse; property: "yScale"; to: 0.45; duration: Style.duration(170 + stick.index * 36); easing.type: Easing.OutCubic }
                        NumberAnimation { target: pulse; property: "yScale"; to: 1.15; duration: Style.duration(215 + stick.index * 24); easing.type: Easing.OutCubic }
                    }
                }
            }
        }
        Text {
            visible: !!island.player
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, Style.space(164))
            textFormat: Text.PlainText
            text: island.title
            color: "#ede7df"
            font { family: "sans-serif"; pixelSize: Style.space(12); weight: Font.Medium }
            elide: Text.ElideRight
        }
    }
    MouseArea {
        enabled: !island.expanded
        anchors.horizontalCenter: parent.horizontalCenter
        height: island.headerHeight
        width: island.compactWidth
        cursorShape: Qt.PointingHandCursor
        onClicked: island.revealed = true
    }
    Item {
        anchors.horizontalCenter: parent.horizontalCenter
        width: island.deckWidth
        y: island.headerHeight - 1
        height: Math.max(0, island.front - 1)
        clip: true
        visible: height > 0
        enabled: island.showDeck
        Deck {
            id: deck
            host: island
            width: parent.width
            y: -Style.space(9) * (1 - island.drop)
            opacity: Math.max(0, (island.drop - 0.28) / 0.72)
        }
    }
}
