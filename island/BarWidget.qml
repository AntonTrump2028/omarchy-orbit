import QtQuick
import Quickshell.Services.Mpris
import qs.Ui
import qs.Commons

BarWidget {
  id: root
  moduleName: "kharabar.island"

  readonly property var players: Mpris.players ? Mpris.players.values : []
  readonly property var activePlayer: {
    var idle = null
    for (var i = 0; i < players.length; i++) {
      var player = players[i]
      if (!player || !(player.trackTitle || player.trackArtist)) continue
      if (player.isPlaying) return player
      if (!idle) idle = player
    }
    return idle
  }
  readonly property bool hasMedia: !!activePlayer && !!(activePlayer.trackTitle || activePlayer.trackArtist)
  readonly property bool isPlaying: !!activePlayer && !!activePlayer.isPlaying
  readonly property string track: activePlayer ? String(activePlayer.trackTitle || activePlayer.trackArtist || "") : ""
  property string clockText: Qt.formatTime(new Date(), "HH:mm")

  implicitWidth: capsule.implicitWidth
  implicitHeight: barSize
  readonly property bool acceptsUnderFullscreen: true

  Timer {
    interval: 10000
    running: true
    repeat: true
    onTriggered: root.clockText = Qt.formatTime(new Date(), "HH:mm")
  }

  Rectangle {
    id: capsule
    anchors.centerIn: parent
    implicitWidth: content.implicitWidth + Style.space(24)
    height: Math.max(22, root.barSize - 3)
    radius: height / 2
    color: "#17191e"
    border.color: root.isPlaying ? "#596a82" : "#3b414b"
    border.width: 1

    Behavior on implicitWidth {
      NumberAnimation { duration: Style.duration(220); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut }
    }
    Behavior on border.color { ColorAnimation { duration: Style.duration(180) } }

    Row {
      id: content
      anchors.centerIn: parent
      spacing: Style.space(8)

      Text {
        textFormat: Text.PlainText
        text: root.clockText
        color: "#f4f4f5"
        font.family: root.bar ? root.bar.fontFamily : Style.font.family
        font.pixelSize: Style.font.body
        font.bold: true
        anchors.verticalCenter: parent.verticalCenter
      }

      Rectangle {
        visible: root.hasMedia
        width: visible ? 1 : 0
        height: Style.space(12)
        color: "#616a79"
        anchors.verticalCenter: parent.verticalCenter
      }

      Text {
        visible: root.hasMedia
        textFormat: Text.PlainText
        text: root.isPlaying ? "󰏤" : "󰐊"
        color: "#c2d5f0"
        font.family: root.bar ? root.bar.fontFamily : Style.font.family
        font.pixelSize: Style.font.body
        anchors.verticalCenter: parent.verticalCenter
      }

      Text {
        visible: root.hasMedia
        width: visible ? Math.min(205, implicitWidth) : 0
        elide: Text.ElideRight
        textFormat: Text.PlainText
        text: root.track + (root.activePlayer && root.activePlayer.trackArtist && root.activePlayer.trackTitle
                           ? " · " + root.activePlayer.trackArtist : "")
        color: "#e4e9f1"
        font.family: root.bar ? root.bar.fontFamily : Style.font.family
        font.pixelSize: Style.font.body
        anchors.verticalCenter: parent.verticalCenter
      }
    }

    MouseArea {
      anchors.fill: parent
      acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
      cursorShape: root.hasMedia ? Qt.PointingHandCursor : Qt.ArrowCursor
      onClicked: function(mouse) {
        var player = root.activePlayer
        if (!player) return
        if (mouse.button === Qt.MiddleButton && player.canGoNext) player.next()
        else if (mouse.button === Qt.RightButton && player.canGoPrevious) player.previous()
        else if (mouse.button === Qt.LeftButton && player.canTogglePlaying) player.togglePlaying()
        else if (mouse.button === Qt.LeftButton && player.isPlaying && player.canPause) player.pause()
        else if (mouse.button === Qt.LeftButton && !player.isPlaying && player.canPlay) player.play()
      }
    }
  }
}
