import QtQuick
import qs.core
import qs.ui
import qs.services
import qs.panels

// lo que enseña el notch al abrirse: la música y lo próximo del día
Column {
    spacing: 10
    PlayerCard { width: parent.width; visible: Media.there; flat: true }
    LGroup {
        width: parent.width
        LItem { visible: !Media.there; icon: "music_off"; title: Tr.t("No suena nada") }
        LItem {
            readonly property var n: Agenda.next
            icon: n ? (n.timer ? "timer" : "event") : "event_available"
            title: n ? n.text || Tr.t("Temporizador") : Tr.t("Nada pendiente")
            sub: n ? (n.timer ? Agenda.left(n.due - Agenda.now) : Tr.date(new Date(n.due), n.day === Agenda.today ? "HH:mm" : "ddd d, HH:mm")) : Tr.date(Agenda.date, "dddd, d MMMM")
        }
    }
}
