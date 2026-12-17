// Codebyr OS Mobile — multitâche en cartes horizontales colorées par Espace (façon Android).
import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as Plasma5Support

Kirigami.ApplicationWindow {
    id: fenetre
    title: textes.titre || "Applications ouvertes"
    width: 420
    height: 780
    visible: true

    property var cartes: []
    property var textes: ({})

    Plasma5Support.DataSource {
        id: source
        engine: "executable"
        connectedSources: [
            "/usr/bin/codebyr-mobile-multitache --cartes",
            "/usr/bin/codebyr-mobile-multitache --textes"
        ]
        onNewData: function (src, data) {
            var brut = (data["stdout"] || "").trim();
            disconnectSource(src);
            if (!brut) {
                return;
            }
            try {
                if (src.indexOf("--cartes") >= 0) {
                    fenetre.cartes = JSON.parse(brut);
                } else if (src.indexOf("--textes") >= 0) {
                    fenetre.textes = JSON.parse(brut);
                }
            } catch (_e) {
            }
        }
    }

    Plasma5Support.DataSource {
        id: action
        engine: "executable"
        connectedSources: []
        onNewData: function (src) {
            disconnectSource(src);
            source.connectSource("/usr/bin/codebyr-mobile-multitache --cartes");
        }
    }

    function fermerEspace(espId) {
        if (!/^[a-z][a-z0-9-]{0,19}$/.test(espId || "")) {
            return;
        }
        action.connectSource("/usr/bin/codebyr-mobile-multitache --fermer " + espId);
    }

    pageStack.initialPage: Kirigami.Page {
        title: fenetre.textes.titre || "Applications ouvertes"

        ListView {
            anchors.fill: parent
            orientation: ListView.Horizontal
            spacing: 16
            snapMode: ListView.SnapToItem
            model: fenetre.cartes

            delegate: Item {
                required property var modelData
                width: Math.min(300, fenetre.width - 72)
                height: ListView.view.height - 40
                y: 20

                Rectangle {
                    id: carte
                    anchors.fill: parent
                    radius: 22
                    color: "#111D24"
                    border.width: 3
                    border.color: /^#[0-9A-Fa-f]{6}$/.test(modelData.couleur || "")
                        ? modelData.couleur : "#223540"

                    // Glissement vers le haut pour fermer l'Espace (geste Android).
                    DragHandler {
                        target: carte
                        xAxis.enabled: false
                        yAxis.maximum: 0
                        onActiveChanged: {
                            if (!active && carte.y < -120 && modelData.est_espace) {
                                fenetre.fermerEspace(modelData.espace_id);
                            }
                            carte.y = 0;
                        }
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 12

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 40
                            radius: 10
                            color: /^#[0-9A-Fa-f]{6}$/.test(modelData.couleur || "")
                                ? modelData.couleur : "#484F58"

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 8
                                Controls.Label {
                                    text: modelData.espace_nom
                                    font.bold: true
                                    font.pixelSize: 15
                                    color: "#FFFFFF"
                                    Layout.fillWidth: true
                                }
                                Controls.Label {
                                    visible: modelData.verifie === "uid"
                                    text: "UID"
                                    font.bold: true
                                    font.pixelSize: 11
                                    color: "#FFFFFF"
                                }
                            }
                        }

                        Controls.Label {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            wrapMode: Text.WordWrap
                            color: "#93A6B0"
                            text: fenetre.textes.glisser_fermer || "Glisser vers le haut pour fermer l'Espace"
                        }

                        Controls.Button {
                            visible: Boolean(modelData.est_espace)
                            Layout.fillWidth: true
                            implicitHeight: 50
                            text: fenetre.textes.fermer_espace || "Fermer cet Espace"
                            onClicked: fenetre.fermerEspace(modelData.espace_id)
                        }
                    }
                }
            }

            Kirigami.PlaceholderMessage {
                anchors.centerIn: parent
                width: parent.width - 48
                visible: fenetre.cartes.length === 0
                text: fenetre.textes.vide || "Aucune fenêtre d'Espace ouverte."
            }
        }
    }
}
