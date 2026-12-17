// Codebyr OS Mobile — fenêtre autonome d'aperçu du lanceur Luma Linux (codebyr-luma --ui).
import QtQuick
import QtQuick.Window

Window {
    width: 420
    height: 860
    visible: true
    title: "Luma Codebyr Mobile"
    color: "#0E1015"

    LumaLauncherRoot {
        anchors.fill: parent
        topInset: 16
        bottomInset: 16
    }
}
