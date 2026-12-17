// Codebyr OS Mobile — Assistant de sécurité 100 % local (zéro réseau).
import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as Plasma5Support

Kirigami.ApplicationWindow {
    id: fenetre
    title: textes.titre || "Assistant de sécurité"
    width: 420
    height: 780
    visible: true

    property var etat: ({ bouclier: "", banque: "", backend: "" })
    property var questions: []
    property var textes: ({})
    property string filtre: ""

    Plasma5Support.DataSource {
        id: source
        engine: "executable"
        connectedSources: [
            "/usr/bin/codebyr-mobile-assistant --etat",
            "/usr/bin/codebyr-mobile-assistant --questions",
            "/usr/bin/codebyr-mobile-assistant --textes"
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
                } else if (src.indexOf("--questions") >= 0) {
                    fenetre.questions = JSON.parse(brut);
                } else if (src.indexOf("--textes") >= 0) {
                    fenetre.textes = JSON.parse(brut);
                }
            } catch (_e) {
            }
        }
    }

    function correspond(entree) {
        var q = (fenetre.filtre || "").trim().toLowerCase();
        if (!q) {
            return true;
        }
        return ((entree.question || "") + " " + (entree.reponse || "")).toLowerCase().indexOf(q) >= 0;
    }

    pageStack.initialPage: Kirigami.ScrollablePage {
        title: fenetre.textes.titre || "Assistant de sécurité"

        ColumnLayout {
            width: parent.width
            spacing: Kirigami.Units.largeSpacing

            Kirigami.InlineMessage {
                Layout.fillWidth: true
                visible: true
                type: Kirigami.MessageType.Information
                text: fenetre.textes.intro || "100 % local et hors ligne : aucune donnée ne quitte votre téléphone."
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: colEtat.implicitHeight + 24
                radius: 16
                color: "#111D24"
                border.width: 1
                border.color: "#223540"

                ColumnLayout {
                    id: colEtat
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 6
                    Controls.Label {
                        text: fenetre.textes.en_ce_moment || "En ce moment"
                        font.bold: true
                        color: "#E7EEF1"
                    }
                    Controls.Label {
                        text: fenetre.etat.bouclier || ""
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                        color: "#43C7DF"
                    }
                    Controls.Label {
                        text: fenetre.etat.banque || ""
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                        color: "#93A6B0"
                    }
                }
            }

            Controls.TextField {
                Layout.fillWidth: true
                placeholderText: fenetre.textes.recherche || "Rechercher une question sécurité…"
                onTextChanged: fenetre.filtre = text
            }

            Repeater {
                model: fenetre.questions
                Rectangle {
                    required property var modelData
                    visible: fenetre.correspond(modelData)
                    Layout.fillWidth: true
                    implicitHeight: colQ.implicitHeight + 24
                    radius: 14
                    color: "#111D24"
                    border.width: 1
                    border.color: "#223540"

                    ColumnLayout {
                        id: colQ
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 6
                        Controls.Label {
                            text: modelData.question
                            font.bold: true
                            wrapMode: Text.WordWrap
                            Layout.fillWidth: true
                            color: "#E7EEF1"
                        }
                        Controls.Label {
                            text: modelData.reponse
                            wrapMode: Text.WordWrap
                            Layout.fillWidth: true
                            color: "#93A6B0"
                        }
                    }
                }
            }
        }
    }
}
