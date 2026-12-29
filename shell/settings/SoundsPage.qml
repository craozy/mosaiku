import QtQuick
import qs.core
import qs.ui

Page {
    LGroup {
        width: parent.width
        OptSw { key: "sounds.on"; title: Tr.t("Sonidos de la interfaz"); sub: Tr.t("Toques suaves al usar el escritorio"); onFlipped: v => { if (v) Snd.play("enciende"); } }
    }
    Head { text: Tr.t("Material") }
    SoundPick { width: parent.width }
    LGroup {
        width: parent.width
        opacity: Cfg.d.sounds.on ? 1 : 0.5
        enabled: Cfg.d.sounds.on
        Opt {
            id: vol
            title: Tr.t("Volumen de los sonidos")
            sub: Tr.t("Aparte del volumen general")
            Slid { width: vol.roomy ? 280 : vol.inner; wheel: false; tip: vol.title; value: Cfg.d.sounds.vol / 100; onDone: v => { Cfg.set("sounds.vol", Math.round(v * 100)); Snd.send("aviso", 0); } }
        }
        Opt { title: Tr.t("Escuchar una muestra"); Btn { text: Tr.t("Escuchar"); icon: "play_arrow"; onClicked: Snd.demo() } }
    }
    Head { text: Tr.t("Qué suena") }
    LGroup {
        width: parent.width
        opacity: Cfg.d.sounds.on ? 1 : 0.5
        enabled: Cfg.d.sounds.on
        OptSw { key: "sounds.alerts"; icon: "notifications"; title: Tr.t("Avisos"); sub: Tr.t("Notificaciones, temporizadores y batería. No molestar calla las notificaciones") }
        OptSw { key: "sounds.windows"; icon: "select_window"; title: Tr.t("Ventanas y paneles"); sub: Tr.t("Abrir, cerrar, cambiar de espacio y de fondo") }
        OptSw { key: "sounds.touch"; icon: "touch_app"; title: Tr.t("Botones y teclas"); sub: Tr.t("Interruptores, volumen, capturas y lo que escribes en Mosaiku") }
        OptSw { key: "sounds.session"; icon: "lock"; title: Tr.t("Entrar y bloquear"); sub: Tr.t("Inicio de sesión, bloqueo y contraseña incorrecta") }
    }
}
