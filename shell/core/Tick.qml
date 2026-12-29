pragma Singleton
import QtQuick
import Quickshell

// el pulso de lo que se mueve sin parar: 30 por segundo y el mismo para todos. Con un reloj cada uno iban desfasados
// y la barra se redibujaba el doble. Quien lo quiera suma 1 a `users`; sin nadie, se para
Singleton {
    id: k
    property int users: 0
    readonly property real step: 0.033  // segundos
    signal beat()
    Timer { running: k.users > 0; repeat: true; interval: 33; onTriggered: k.beat() }
}
