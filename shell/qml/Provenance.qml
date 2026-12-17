// Codebyr OS Mobile — confirmation tactile de provenance et support USB-C / SD.
import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as Plasma5Support

Kirigami.ApplicationWindow {
    id: fenetre
    title: textes.titre || "Origine et confiance du fichier"
    width: 420
    height: 520
    visible: true

    property var textes: ({})

    Plasma5Support.DataSource {
        id: source
        engine: "executable"
        connectedSources: ["/usr/bin/codebyr-mobile-partage --textes"]
        onNewData: function (src, data) {
            var brut = (data["stdout"] || "").trim();
            disconnectSource(src);
            try {
                fenetre.textes = JSON.parse(brut || "{}");
            } catch (_e) {
            }
        }
    }

    pageStack.initialPage: Kirigami.ScrollablePage {
        title: fenetre.textes.titre || "Origine et confiance du fichier"

        ColumnLayout {
            width: parent.width
            spacing: Kirigami.Units.largeSpacing

            Kirigami.InlineMessage {
                Layout.fillWidth: true
                visible: true
                type: Kirigami.MessageType.Warning
                text: fenetre.textes.explication_origine
                    || "Ce fichier provient d'un autre Espace : il s'ouvre sous cloche tant que vous ne confirmez pas qu'il vous appartient."
            }

            Kirigami.InlineMessage {
                Layout.fillWidth: true
                visible: true
                type: Kirigami.MessageType.Information
                text: fenetre.textes.explication_support
                    || "Ce fichier provient d'un support USB-C OTG ou d'une carte SD inconnue : il s'ouvre sous cloche sans réseau."
            }

            Controls.Button {
                Layout.fillWidth: true
                implicitHeight: 56
                text: fenetre.textes.ouvrir_jetable || "Ouvrir en Jetable (hors-ligne)"
                onClicked: Qt.quit()
            }

            Controls.Button {
                Layout.fillWidth: true
                implicitHeight: 56
                text: fenetre.textes.adopter || "Ce fichier m'appartient"
                onClicked: Qt.quit()
            }
        }
    }
}
