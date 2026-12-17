// Codebyr OS Mobile — Configuration Codebyr tactile (Espaces, Banque, Sauvegarde, Vérifier).
import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as Plasma5Support

Kirigami.ApplicationWindow {
    id: fenetre
    title: textes.titre || "Configuration Codebyr"
    width: 420
    height: 780
    visible: true

    property var etat: ({ espaces: [], banques_proposees: [], domaines_banque: [], domaines_bloques: [], instantanes: [], supports_confiance: [], navigation: "gestes" })
    property var textes: ({})
    property var rapportVerif: null
    property int onglet: 0

    Plasma5Support.DataSource {
        id: source
        engine: "executable"
        connectedSources: [
            "/usr/bin/codebyr-mobile-config --etat",
            "/usr/bin/codebyr-mobile-config --textes"
        ]
        onNewData: function (src, data) {
            var brut = (data["stdout"] || "").trim();
            disconnectSource(src);
            if (!brut) {
                return;
            }
            try {
                if (src.indexOf("--etat") >= 0) {
                    fenetre.etat = JSON.parse(brut);
                } else if (src.indexOf("--textes") >= 0) {
                    fenetre.textes = JSON.parse(brut);
                } else if (src.indexOf("--verifier-") >= 0) {
                    fenetre.rapportVerif = JSON.parse(brut);
                } else {
                    source.connectSource("/usr/bin/codebyr-mobile-config --etat");
                }
            } catch (_e) {
            }
        }
    }

    function executer(commande) {
        source.connectSource(commande);
    }

    pageStack.initialPage: Kirigami.ScrollablePage {
        title: fenetre.textes.titre || "Configuration Codebyr"

        ColumnLayout {
            width: parent.width
            spacing: Kirigami.Units.largeSpacing

            Controls.TabBar {
                Layout.fillWidth: true
                currentIndex: fenetre.onglet
                onCurrentIndexChanged: fenetre.onglet = currentIndex
                Controls.TabButton { text: fenetre.textes.onglet_espaces || "Espaces" }
                Controls.TabButton { text: fenetre.textes.onglet_banque || "Banque" }
                Controls.TabButton { text: fenetre.textes.onglet_sauvegarde || "Sauvegarde" }
                Controls.TabButton { text: fenetre.textes.onglet_verifier || "Vérifier" }
            }

            // Onglet 0 : Espaces (compte séparé, réseau, micro, GPU, Flatpak).
            ColumnLayout {
                visible: fenetre.onglet === 0
                Layout.fillWidth: true
                spacing: 10

                Repeater {
                    model: fenetre.etat.espaces || []
                    Rectangle {
                        required property var modelData
                        Layout.fillWidth: true
                        implicitHeight: colEsp.implicitHeight + 24
                        radius: 14
                        color: "#1B222C"
                        border.width: 2
                        border.color: /^#[0-9A-Fa-f]{6}$/.test(modelData.couleur || "")
                            ? modelData.couleur : "#6E7681"

                        ColumnLayout {
                            id: colEsp
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 6

                            Controls.Label {
                                text: modelData.nom
                                font.bold: true
                                font.pixelSize: 16
                                color: "#F0F6FC"
                            }
                            Controls.Label {
                                text: "Compte : " + (modelData.compte || "bureau")
                                    + " · Réseau : " + ((modelData.reseau && modelData.reseau.mode) || "libre")
                                    + " · Micro : " + (modelData.audio === false ? "coupé" : "actif")
                                    + " · GPU : " + (modelData.gpu === false ? "coupé" : "actif")
                                wrapMode: Text.WordWrap
                                Layout.fillWidth: true
                                color: "#9BA3AE"
                            }
                        }
                    }
                }

                Kirigami.InlineMessage {
                    Layout.fillWidth: true
                    visible: Boolean(fenetre.etat.limite_flatpak)
                    type: Kirigami.MessageType.Information
                    text: fenetre.etat.limite_flatpak || ""
                }
            }

            // Onglet 1 : Banque & anti-hameçonnage.
            ColumnLayout {
                visible: fenetre.onglet === 1
                Layout.fillWidth: true
                spacing: 10

                Controls.Label {
                    text: (fenetre.textes.ajouter_banque || "Ajouter ma banque") + " :"
                    font.bold: true
                }

                RowLayout {
                    Layout.fillWidth: true
                    Controls.TextField {
                        id: champBanque
                        Layout.fillWidth: true
                        placeholderText: "ex. labanquepostale.fr"
                    }
                    Controls.Button {
                        text: "+"
                        implicitWidth: 52
                        onClicked: {
                            var d = (champBanque.text || "").trim();
                            if (/^[a-zA-Z0-9.-]+$/.test(d)) {
                                fenetre.executer("/usr/bin/codebyr-mobile-config --banque-ajouter " + d);
                                champBanque.text = "";
                            }
                        }
                    }
                }

                Repeater {
                    model: fenetre.etat.domaines_banque || []
                    RowLayout {
                        required property string modelData
                        Layout.fillWidth: true
                        Controls.Label { text: modelData; Layout.fillWidth: true }
                        Controls.Button {
                            text: "✕"
                            onClicked: fenetre.executer("/usr/bin/codebyr-mobile-config --banque-retirer " + modelData)
                        }
                    }
                }
            }

            // Onglet 2 : Instantanés & Sauvegarde chiffrée (Espace portable).
            ColumnLayout {
                visible: fenetre.onglet === 2
                Layout.fillWidth: true
                spacing: 10

                Repeater {
                    model: fenetre.etat.espaces || []
                    Controls.Button {
                        required property var modelData
                        visible: !modelData.ephemere
                        Layout.fillWidth: true
                        implicitHeight: 52
                        text: (fenetre.textes.creer_instantane || "Créer un instantané") + " · " + modelData.nom
                        onClicked: fenetre.executer("/usr/bin/codebyr-mobile-config --exporter " + modelData.id)
                    }
                }

                Repeater {
                    model: fenetre.etat.instantanes || []
                    Controls.Label {
                        required property var modelData
                        text: (modelData.chiffre ? "🔒 " : "📦 ") + modelData.nom
                        Layout.fillWidth: true
                        elide: Text.ElideMiddle
                    }
                }
            }

            // Onglet 3 : Vérifier plutôt que croire & Ergonomie Android.
            ColumnLayout {
                visible: fenetre.onglet === 3
                Layout.fillWidth: true
                spacing: 10

                Controls.Button {
                    Layout.fillWidth: true
                    implicitHeight: 54
                    text: fenetre.textes.verifier_isolation || "Lancer la vérification d'isolation"
                    onClicked: fenetre.executer("/usr/bin/codebyr-mobile-config --verifier-isolation")
                }

                Controls.Button {
                    Layout.fillWidth: true
                    implicitHeight: 54
                    text: fenetre.textes.verifier_poste || "Vérifier l'état du téléphone"
                    onClicked: fenetre.executer("/usr/bin/codebyr-mobile-config --verifier-poste")
                }

                Kirigami.InlineMessage {
                    Layout.fillWidth: true
                    visible: fenetre.rapportVerif !== null
                    type: (fenetre.rapportVerif && fenetre.rapportVerif.ok)
                        ? Kirigami.MessageType.Positive : Kirigami.MessageType.Error
                    text: (fenetre.rapportVerif && fenetre.rapportVerif.ok)
                        ? "Tous les contrôles sont conformes."
                        : "Au moins un contrôle a échoué — consultez le détail."
                }

                RowLayout {
                    Layout.fillWidth: true
                    Controls.Button {
                        Layout.fillWidth: true
                        implicitHeight: 48
                        checked: fenetre.etat.navigation === "gestes"
                        text: fenetre.textes.mode_gestes || "Gestes Android"
                        onClicked: fenetre.executer("/usr/bin/codebyr-mobile-config --navigation gestes")
                    }
                    Controls.Button {
                        Layout.fillWidth: true
                        implicitHeight: 48
                        checked: fenetre.etat.navigation === "boutons"
                        text: fenetre.textes.mode_boutons || "3 boutons"
                        onClicked: fenetre.executer("/usr/bin/codebyr-mobile-config --navigation boutons")
                    }
                }
            }
        }
    }
}
