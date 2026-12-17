// Codebyr OS Mobile — tiroir tactile complet du Sceau (Espaces, état du poste, actions rapides).
import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as Plasma5Support

Kirigami.ApplicationWindow {
    id: fenetre
    title: textes.titre || "Sceau Codebyr"
    width: 420
    height: 780
    visible: true

    property var espaces: []
    property var resume: ({ niveau: "ok", message: "", backend: "" })
    property var textes: ({})

    Plasma5Support.DataSource {
        id: sourceDonnees
        engine: "executable"
        connectedSources: [
            "/usr/bin/codebyr-mobile-sceau --espaces",
            "/usr/bin/codebyr-mobile-sceau --resume",
            "/usr/bin/codebyr-mobile-sceau --textes"
        ]
        onNewData: function (source, data) {
            var brut = (data["stdout"] || "").trim();
            disconnectSource(source);
            if (!brut) {
                return;
            }
            try {
                if (source.indexOf("--espaces") >= 0) {
                    fenetre.espaces = JSON.parse(brut);
                } else if (source.indexOf("--resume") >= 0) {
                    fenetre.resume = JSON.parse(brut);
                } else if (source.indexOf("--textes") >= 0) {
                    fenetre.textes = JSON.parse(brut);
                }
            } catch (_e) {
            }
        }
    }

    Plasma5Support.DataSource {
        id: lanceur
        engine: "executable"
        connectedSources: []
        onNewData: function (source) {
            disconnectSource(source);
            if (source.indexOf("--ouvrir ") >= 0 || source.indexOf("codebyr-mobile-") >= 0) {
                Qt.quit();
            } else {
                sourceDonnees.connectSource("/usr/bin/codebyr-mobile-sceau --espaces");
            }
        }
    }

    function ouvrirEspace(espId) {
        if (!/^[a-z][a-z0-9-]{0,19}$/.test(espId || "")) {
            return;
        }
        lanceur.connectSource("/usr/bin/codebyr-mobile-sceau --ouvrir " + espId);
    }

    function fermerEspace(espId) {
        if (!/^[a-z][a-z0-9-]{0,19}$/.test(espId || "")) {
            return;
        }
        lanceur.connectSource("/usr/bin/codebyr-mobile-sceau --fermer " + espId);
    }

    pageStack.initialPage: Kirigami.ScrollablePage {
        title: fenetre.textes.titre || "Sceau Codebyr"

        ColumnLayout {
            width: parent.width
            spacing: Kirigami.Units.largeSpacing

            // Voyant d'état intégré du poste (verifier-poste + redémarrage + backend).
            Kirigami.InlineMessage {
                Layout.fillWidth: true
                visible: Boolean(fenetre.resume.message)
                type: fenetre.resume.niveau === "critique"
                    ? Kirigami.MessageType.Error
                    : (fenetre.resume.niveau === "attention"
                        ? Kirigami.MessageType.Warning
                        : Kirigami.MessageType.Positive)
                text: (fenetre.resume.message || "") + (fenetre.resume.backend
                    ? " · " + fenetre.resume.backend : "")
            }

            // Raccourcis rapides tactiles (2 colonnes).
            GridLayout {
                Layout.fillWidth: true
                columns: 2
                rowSpacing: 8
                columnSpacing: 8

                Controls.Button {
                    Layout.fillWidth: true
                    implicitHeight: 52
                    text: fenetre.textes.ouvrir_jetable || "Ouvrir en Jetable"
                    onClicked: fenetre.ouvrirEspace("jetable")
                }
                Controls.Button {
                    Layout.fillWidth: true
                    implicitHeight: 52
                    text: fenetre.textes.multitache || "Applications ouvertes"
                    onClicked: lanceur.connectSource("/usr/bin/codebyr-mobile-multitache")
                }
                Controls.Button {
                    Layout.fillWidth: true
                    implicitHeight: 52
                    text: fenetre.textes.config || "Configuration Codebyr"
                    onClicked: lanceur.connectSource("/usr/bin/codebyr-mobile-config")
                }
                Controls.Button {
                    Layout.fillWidth: true
                    implicitHeight: 52
                    text: fenetre.textes.assistant || "Assistant de sécurité"
                    onClicked: lanceur.connectSource("/usr/bin/codebyr-mobile-assistant")
                }
            }

            Controls.Button {
                Layout.fillWidth: true
                implicitHeight: 48
                text: fenetre.textes.mode_invite || "Mode invité"
                onClicked: lanceur.connectSource("/usr/bin/codebyr-mobile-invite --basculer")
            }

            // Liste des Espaces avec couleur et bouton de fermeture si ouvert.
            Repeater {
                model: fenetre.espaces

                RowLayout {
                    required property var modelData
                    Layout.fillWidth: true
                    spacing: 8

                    Controls.Button {
                        Layout.fillWidth: true
                        implicitHeight: 68
                        onClicked: fenetre.ouvrirEspace(modelData.id)

                        background: Rectangle {
                            radius: 16
                            color: "#111D24"
                            border.width: 2
                            border.color: /^#[0-9A-Fa-f]{6}$/.test(modelData.couleur || "")
                                ? modelData.couleur : "#6E7E89"
                        }

                        contentItem: RowLayout {
                            spacing: 12
                            Rectangle {
                                Layout.preferredWidth: 14
                                Layout.preferredHeight: 14
                                radius: 7
                                color: /^#[0-9A-Fa-f]{6}$/.test(modelData.couleur || "")
                                    ? modelData.couleur : "#6E7E89"
                            }
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2
                                Controls.Label {
                                    text: modelData.nom
                                    font.bold: true
                                    font.pixelSize: 16
                                    color: "#E7EEF1"
                                }
                                Controls.Label {
                                    text: modelData.ephemere
                                        ? (fenetre.textes.jetable_desc || "Jetable · effacé à la fermeture")
                                        : (modelData.mode_reseau === "coupe"
                                            ? (fenetre.textes.hors_ligne_desc || "Hors-ligne · sans micro ni GPU")
                                            : (modelData.mode_reseau === "liste-blanche"
                                                ? (fenetre.textes.liste_blanche_desc || "Liste blanche · sans micro ni GPU")
                                                : (fenetre.textes.blinde_desc || "Blindé · compte séparé")))
                                    font.pixelSize: 12
                                    color: "#93A6B0"
                                }
                            }
                        }
                    }

                    Controls.Button {
                        visible: Boolean(modelData.ouvert)
                        implicitWidth: 76
                        implicitHeight: 68
                        text: fenetre.textes.fermer || "Fermer"
                        onClicked: fenetre.fermerEspace(modelData.id)
                    }
                }
            }
        }
    }
}
