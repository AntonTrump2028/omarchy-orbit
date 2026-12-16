import QtQuick
import Quickshell.Io

Item {
    id: lyrics
    required property string trackKey
    required property var player
    required property real position
    required property var strings
    readonly property string embedded: String(player?.metadata?.["xesam:asText"] || player?.metadata?.["xesam:lyrics"] || "").slice(0, 48000)
    property var lines: []
    property bool timed: false
    property int cursor: 0
    property string message: ""
    property string requested: ""
    readonly property bool pending: lookup.running
    readonly property string currentLine: {
        if (!lines.length) return message
        if (!timed) return lines[cursor].text
        let lo = 0, hi = lines.length
        while (lo < hi) {
            const mid = (lo + hi) >> 1
            if (lines[mid].at <= position) lo = mid + 1
            else hi = mid
        }
        return lo ? lines[lo-1].text || "♪" : "♪"
    }
    function step(delta) { cursor = Math.max(0, Math.min(lines.length-1, cursor + delta)) }
    function parse(raw) {
        const synced = [], plain = []
        for (const row of raw.slice(0,48000).split(/\r?\n/).slice(0,800)) {
            const stamp = row.match(/^\[(\d{1,3}):([0-5]\d(?:[.:]\d{1,3})?)\](.*)$/)
            if (stamp) {
                const sec = Number(stamp[1]) * 60 + Number(stamp[2].replace(":", "."))
                if (sec <= 7200) synced.push({ at: sec, text: stamp[3].trim().slice(0,240) })
            } else if (row.trim()) plain.push({ text: row.trim().slice(0,240) })
        }
        cursor = 0
        timed = synced.length > 0
        lines = timed ? synced.sort((a,b) => a.at-b.at) : plain
    }
    function reset() {
        requested = ""
        message = ""
        parse(embedded)
    }
    onTrackKeyChanged: reset()
    onEmbeddedChanged: reset()

    function toggle() {
        if (lines.length || message) {
            lines = []
            message = ""
            return
        }
        if (embedded) { parse(embedded); return }
        if (!player?.trackArtist || !player.trackTitle || pending) return
        requested = trackKey
        let url = "https://lrclib.net/api/get?track_name=" + encodeURIComponent(player.trackTitle.slice(0,200))
            + "&artist_name=" + encodeURIComponent(player.trackArtist.slice(0,160))
        const duration = Math.round(player.length)
        if (duration > 0 && duration <= 3600) url += "&duration=" + duration
        lookup.command = ["curl", "--disable", "--silent", "--fail", "--max-time", "8",
                          "--max-filesize", "196608", "--user-agent", "Orbit/2.0 (Omarchy)", url]
        lookup.running = true
    }
    Process {
        id: lookup
        stdout: StdioCollector {
            onStreamFinished: {
                if (!lyrics.requested || lyrics.requested !== lyrics.trackKey) return
                let result = null
                try { result = JSON.parse(text) } catch (_) {}
                const raw = result?.syncedLyrics || result?.plainLyrics
                if (typeof raw === "string") lyrics.parse(raw)
                if (!lyrics.lines.length) lyrics.message = lyrics.strings.t("missing")
            }
        }
    }
}
