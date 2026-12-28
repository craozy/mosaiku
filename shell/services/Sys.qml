pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// procesador, memoria, temperatura, disco y tiempo encendido; solo se leen si alguien los muestra
Singleton {
    id: s
    property int watchers: 0
    property real cpu: 0
    property real ram: 0
    property real ramGb: 0
    property real temp: 0
    property real disk: 0
    property real up: 0
    property var cpuLog: []
    property var ramLog: []
    property var was: null
    readonly property string upText: up < 3600 ? Math.floor(up / 60) + " min" : up < 86400 ? Math.floor(up / 3600) + " h" : Math.floor(up / 86400) + " d"

    Timer { interval: 2500; repeat: true; triggeredOnStart: true; running: s.watchers > 0 && !Game.rest; onTriggered: if (!read.running) read.running = true }
    Process {
        id: read
        command: ["sh", "-c", "head -1 /proc/stat; grep -E '^(MemTotal|MemAvailable)' /proc/meminfo; cut -d' ' -f1 /proc/uptime; df -P / | tail -1; for h in /sys/class/hwmon/hwmon*; do n=$(cat $h/name 2>/dev/null); case $n in k10temp|coretemp|zenpower|cpu_thermal|acpitz) cat $h/temp1_input 2>/dev/null; break;; esac; done"]
        stdout: StdioCollector {
            onStreamFinished: {
                const L = text.trim().split("\n");
                if (L.length < 5) return;
                const c = L[0].split(/\s+/).slice(1).map(Number), idle = c[3] + c[4], total = c.slice(0, 8).reduce((a, b) => a + b, 0);
                if (s.was) { const dt = total - s.was[1]; if (dt > 0) s.cpu = Math.max(0, Math.min(1, 1 - (idle - s.was[0]) / dt)); }
                s.was = [idle, total];
                const tot = Number(L[1].match(/\d+/)[0]), av = Number(L[2].match(/\d+/)[0]);
                s.ram = 1 - av / tot;
                s.ramGb = (tot - av) / 1048576;
                s.up = Number(L[3]);
                const d = L[4].split(/\s+/);
                s.disk = Number(d[2]) / Math.max(1, Number(d[2]) + Number(d[3]));
                s.temp = L[5] ? Number(L[5]) / 1000 : 0;
                s.cpuLog = [...s.cpuLog, s.cpu].slice(-40);
                s.ramLog = [...s.ramLog, s.ram].slice(-40);
            }
        }
    }
}
