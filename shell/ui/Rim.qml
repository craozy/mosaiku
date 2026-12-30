import QtQuick
import qs.core

// el contorno de «brutal» para lo que no es ni tecla ni surco: una barrita, un punto, una insignia. En los demás materiales no se ve
Rectangle {
    visible: Mat.raw
    anchors.fill: parent
    radius: parent?.radius ?? 0
    color: "transparent"
    border.width: Math.min(2, height / 4)
    border.color: Mat.rim
}
