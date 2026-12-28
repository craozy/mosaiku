import QtQuick
import Quickshell.Io
import qs.core

// una pregunta a mosaiku que contesta en JSON
Process {
    id: a
    property var args: []
    signal got(var j)
    command: [Env.bin, ...args]
    running: args.length > 0
    stdout: StdioCollector {
        onStreamFinished: {
            let j = null;
            try { j = JSON.parse(text); } catch (e) {}
            if (j !== null) a.got(j);
        }
    }
}
