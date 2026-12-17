// Codebyr OS Mobile — Assistant de premier démarrage et Tour de bienvenue tactile.
import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as Plasma5Support

Kirigami.ApplicationWindow {
    id: fenetre
    title: donnees.titre || "Bienvenue dans Codebyr OS Mobile"
    width: 420
    height: 780
    visible: true

    property var donnees: ({ etapes: [], espaces: [], banques: [] })
    property int index: 0

    Plasma5Support.DataSource {
        id: source
        engine: "executable"
        connectedSources: ["/usr/bin/codebyr-mobile-bienvenue --donnees"]
        onNewData: function (src, data) {
            var brut = (data["stdout"] || "").trim();
            disconnectSource(src);
            try {
                if (src.indexOf("--donnees") >= 0) {
                    fenetre.donnees = JSON.parse(brut || "{}");
                }
            } catch (_e) {
            }
        }
    }

    pageStack.initialPage: Kirigami.Page {
        title: fenetre.donnees.titre || "Bienvenue"

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 18
            spacing: 16

            Controls.SwipeView {
                id: carrousel
                Layout.fillWidth: true
                Layout.fillHeight: true
                currentIndex: fenetre.index
                onCurrentIndexChanged: fenetre.index = currentIndex

                Repeater {
                    model: fenetre.donnees.etapes || []
                    Item {
                        required property var modelData
                        ColumnLayout {
                            anchors.centerIn: parent
                            width: parent.width - 24
                            spacing: 14

                            Controls.Label {
                                text: modelData.titre
                                font.bold: true
                                font.pixelSize: 22
                                wrapMode: Text.WordWrap
                                horizontalAlignment: Text.AlignHCenter
                                Layout.fillWidth: true
                            }

                            Repeater {
                                model: modelData.corps || []
                                Controls.Label {
                                    required property string modelData
                                    text: modelData
                                    wrapMode: Text.WordWrap
                                    horizontalAlignment: Text.AlignHCenter
                                    Layout.fillWidth: true
                                    color: "#93A6B0"
                                }
                            }

                            // Légende des 6 Espaces colorés sur l'étape dédiée.
                            ColumnLayout {
                                visible: modelData.id === "espaces"
                                Layout.alignment: Qt.AlignHCenter
                                spacing: 8
                                Repeater {
                                    model: fenetre.donnees.espaces || []
                                    RowLayout {
                                        required property var modelData
                                        spacing: 10
                                        Rectangle {
                                            Layout.preferredWidth: 14
                                            Layout.preferredHeight: 14
                                            radius: 7
                                            color: modelData.couleur
                                        }
                                        Controls.Label { text: modelData.nom }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Controls.PageIndicator {
                count: carrousel.count
                currentIndex: carrousel.currentIndex
                Layout.alignment: Qt.AlignHCenter
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                Controls.Button {
                    visible: fenetre.index > 0
                    Layout.fillWidth: true
                    implicitHeight: 52
                    text: fenetre.donnees.precedent || "Précédent"
                    onClicked: fenetre.index = Math.max(0, fenetre.index - 1)
                }

                Controls.Button {
                    Layout.fillWidth: true
                    implicitHeight: 52
                    text: (fenetre.index >= carrousel.count - 1)
                        ? (fenetre.donnees.commencer || "Commencer")
                        : (fenetre.donnees.suivant || "Suivant")
                    onClicked: {
                        if (fenetre.index >= carrousel.count - 1) {
                            Qt.quit();
                        } else {
                            fenetre.index = fenetre.index + 1;
                        }
                    }
                }
            }
        }
    }
}
