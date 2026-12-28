pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import qs.core

Singleton {
    id: m
    readonly property var all: Mpris.players.values
    property var last: null
    property var pick: null             // el elegido a mano, si lo hay
    // el que suena; si ninguno, el último que sonó
    readonly property var p: pick && all.includes(pick) ? pick : all.find(x => x.isPlaying) ?? (last && all.includes(last) ? last : all[0]) ?? null
    readonly property bool there: !!p && (p.trackTitle || "") !== ""
    readonly property bool playing: p?.isPlaying ?? false
    readonly property string title: p?.trackTitle || ""
    readonly property string artist: p?.trackArtist || ""
    readonly property string art: p?.trackArtUrl || ""
    readonly property real length: p?.lengthSupported ? p.length : 0
    property real pos: 0
    readonly property real part: length > 0 ? Math.min(1, pos / length) : 0
    onPChanged: if (p?.isPlaying) last = p
    Timer { interval: 500; repeat: true; triggeredOnStart: true; running: m.there && m.watchers > 0; onTriggered: m.pos = m.p?.positionSupported ? m.p.position : 0 }
    property int watchers: 0            // quién mira la posición: sin nadie, no se pregunta

    function toggle() { if (p?.canTogglePlaying) p.togglePlaying(); }
    function next() { if (p?.canGoNext) p.next(); }
    function prev() { if (p?.canGoPrevious) p.previous(); }
    function seek(v) { if (p?.canSeek && length > 0) { p.position = v * length; pos = v * length; } }
    function clock(s) { s = Math.max(0, Math.floor(s)); return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0"); }

    // letras: solo se piden cuando algo las muestra
    property int readers: 0
    property var lines: []
    property string lyricsFor: ""
    readonly property alias asking: lyr.running
    readonly property int line: { let k = -1; for (let i = 0; i < lines.length; i++) if (lines[i][0] <= pos + 0.3) k = i; return k; }
    readonly property string want: readers > 0 && there && artist ? artist + "\n" + title : ""
    onWantChanged: if (want && want !== lyricsFor) { lines = []; lyricsFor = want; lyr.running = false; lyr.command = [Env.bin, "lyrics", artist, title, String(length)]; lyr.running = true; }
    Process { id: lyr; stdout: StdioCollector { onStreamFinished: { try { m.lines = JSON.parse(text); } catch (e) { m.lines = []; } } } }
}
