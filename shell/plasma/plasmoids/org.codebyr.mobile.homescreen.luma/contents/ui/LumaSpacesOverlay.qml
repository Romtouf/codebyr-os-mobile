// Codebyr OS Mobile — tiroir tactile intégré des Espaces Codebyr dans le lanceur Luma.
import QtQuick
import QtQuick.Layouts
import "LumaCatalog.js" as Catalog

Rectangle {
    id: vueEspaces
    property var settings: ({})
    property var palette: Catalog.resolvePalette("EDITORIAL_COPPER", "")
    property var spaces: []
    property real topInset: 28
    property real bottomInset: 22

    property bool modeCreation: false
    property string nouveauNom: ""
    property string nouvelleCouleur: "#2FA36B"

    signal launchSpace(string spaceId)
    signal closeSpace(string spaceId)
    signal createSpace(string nom, string couleur)
    signal launchDesktopApp(string desktopId)
    signal runCommand(string cmd)
    signal closeRequested()

    readonly property bool estFr: !settings.language || settings.language === "fr"

    color: Catalog.qmlAlpha(palette.bg, 0.95)

    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        anchors.topMargin: Math.max(14, vueEspaces.topInset + 8)
        anchors.bottomMargin: Math.max(12, vueEspaces.bottomInset + 8)
        spacing: 12

        // En-tête Sceau Codebyr.
        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            LumaIcon { Layout.preferredWidth: 22; Layout.preferredHeight: 22; iconName: "SHIELD"; tint: vueEspaces.palette.accent }
            Text {
                Layout.fillWidth: true
                text: Catalog.tr(vueEspaces.estFr, "Espaces Codebyr", "Codebyr Spaces") + " (" + vueEspaces.spaces.length + ")"
                color: vueEspaces.palette.onBg
                font.pixelSize: 20
                font.bold: true
            }
            Rectangle {
                Layout.preferredHeight: 34
                Layout.preferredWidth: btnCreerTxt.implicitWidth + 20
                radius: 17
                color: vueEspaces.modeCreation ? vueEspaces.palette.accent : vueEspaces.palette.elevated
                border.width: 1
                border.color: vueEspaces.palette.accent
                Text {
                    id: btnCreerTxt
                    anchors.centerIn: parent
                    text: vueEspaces.modeCreation ? "✕" : ("+ " + Catalog.tr(vueEspaces.estFr, "Nouveau", "New"))
                    color: vueEspaces.modeCreation ? "#141210" : vueEspaces.palette.onSurface
                    font.pixelSize: 12
                    font.bold: true
                }
                MouseArea { anchors.fill: parent; onClicked: vueEspaces.modeCreation = !vueEspaces.modeCreation }
            }
            Rectangle {
                Layout.preferredHeight: 34
                Layout.preferredWidth: 34
                radius: 17
                color: vueEspaces.palette.elevated
                border.width: 1
                border.color: vueEspaces.palette.border
                LumaIcon { anchors.centerIn: parent; width: 16; height: 16; iconName: "CLOSE"; tint: vueEspaces.palette.onSurface }
                MouseArea { anchors.fill: parent; onClicked: vueEspaces.closeRequested() }
            }
        }

        // Création d'un Espace personnalisé (nom + couleur).
        Rectangle {
            visible: vueEspaces.modeCreation
            Layout.fillWidth: true
            Layout.preferredHeight: colCreer.implicitHeight + 24
            radius: 16
            color: vueEspaces.palette.surface
            border.width: 1
            border.color: vueEspaces.palette.accent

            ColumnLayout {
                id: colCreer
                anchors.fill: parent
                anchors.margins: 12
                spacing: 10

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 42
                    radius: 12
                    color: vueEspaces.palette.bg
                    border.width: 1
                    border.color: vueEspaces.palette.border
                    TextInput {
                        id: champNomEspace
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        verticalAlignment: TextInput.AlignVCenter
                        color: vueEspaces.palette.onSurface
                        font.pixelSize: 14
                        onTextChanged: vueEspaces.nouveauNom = text
                        Text {
                            anchors.fill: parent
                            verticalAlignment: Text.AlignVCenter
                            visible: champNomEspace.text.length === 0
                            text: Catalog.tr(vueEspaces.estFr, "Nom du nouvel Espace (ex. Projets)", "New Space name")
                            color: vueEspaces.palette.muted
                            font.pixelSize: 13
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Repeater {
                        model: ["#4E8FEF", "#8F6CF0", "#2FA36B", "#E65CAE", "#BF7600", "#E25551", "#2DD4BF", "#E8A87C"]
                        delegate: Rectangle {
                            required property string modelData
                            Layout.preferredWidth: 28
                            Layout.preferredHeight: 28
                            radius: 14
                            color: modelData
                            border.width: vueEspaces.nouvelleCouleur === modelData ? 2.5 : 1
                            border.color: "#FFFFFF"
                            MouseArea { anchors.fill: parent; onClicked: vueEspaces.nouvelleCouleur = modelData }
                        }
                    }
                    Item { Layout.fillWidth: true }
                    Rectangle {
                        Layout.preferredHeight: 34
                        Layout.preferredWidth: 82
                        radius: 12
                        color: vueEspaces.palette.accent
                        Text { anchors.centerIn: parent; text: Catalog.tr(vueEspaces.estFr, "Créer", "Create"); color: "#141210"; font.pixelSize: 12; font.bold: true }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                var n = (vueEspaces.nouveauNom || "").trim();
                                if (n.length > 0) {
                                    vueEspaces.createSpace(n, vueEspaces.nouvelleCouleur);
                                    champNomEspace.text = "";
                                    vueEspaces.modeCreation = false;
                                }
                            }
                        }
                    }
                }
            }
        }

        // Actions rapides du Sceau Codebyr.
        GridLayout {
            Layout.fillWidth: true
            columns: 2
            rowSpacing: 8
            columnSpacing: 8

            Repeater {
                model: [
                    { act: "jetable", fr: "Ouvrir en Jetable", en: "Open Disposable", col: "#E25551" },
                    { act: "config", fr: "Configuration Codebyr", en: "Codebyr Settings", col: vueEspaces.palette.accent },
                    { act: "assistant", fr: "Assistant sécurité", en: "Security Assistant", col: "#8F6CF0" },
                    { act: "invite", fr: "Mode invité", en: "Guest Mode", col: "#BF7600" }
                ]
                delegate: Rectangle {
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredHeight: 44
                    radius: 14
                    color: vueEspaces.palette.surface
                    border.width: 1
                    border.color: modelData.col
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 8
                        Rectangle { Layout.preferredWidth: 8; Layout.preferredHeight: 8; radius: 4; color: modelData.col }
                        Text {
                            Layout.fillWidth: true
                            text: vueEspaces.estFr ? modelData.fr : modelData.en
                            color: vueEspaces.palette.onSurface
                            font.pixelSize: 12
                            font.weight: Font.Medium
                            elide: Text.ElideRight
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            if (modelData.act === "jetable") { vueEspaces.launchSpace("jetable"); }
                            else if (modelData.act === "config") { vueEspaces.launchDesktopApp("io.codebyr.MobileConfig.desktop"); }
                            else if (modelData.act === "assistant") { vueEspaces.launchDesktopApp("io.codebyr.MobileAssistant.desktop"); }
                            else if (modelData.act === "invite") { vueEspaces.runCommand("/usr/bin/codebyr-mobile-invite --basculer"); }
                            vueEspaces.closeRequested();
                        }
                    }
                }
            }
        }

        // Liste complète des Espaces isolés.
        Flickable {
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentHeight: colListe.implicitHeight + 12
            clip: true

            ColumnLayout {
                id: colListe
                width: parent.width
                spacing: 10

                Repeater {
                    model: vueEspaces.spaces
                    delegate: RowLayout {
                        required property var modelData
                        Layout.fillWidth: true
                        spacing: 8

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 68
                            radius: 16
                            color: vueEspaces.palette.surface
                            border.width: 2
                            border.color: modelData.couleur || vueEspaces.palette.border

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 14
                                anchors.rightMargin: 14
                                spacing: 12

                                Rectangle {
                                    Layout.preferredWidth: 14
                                    Layout.preferredHeight: 14
                                    radius: 7
                                    color: modelData.couleur || vueEspaces.palette.accent
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Text {
                                        text: modelData.nom + (modelData.ouvert ? (" · " + Catalog.tr(vueEspaces.estFr, "ouvert", "open")) : "")
                                        color: vueEspaces.palette.onSurface
                                        font.pixelSize: 15
                                        font.bold: true
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }
                                    Text {
                                        color: vueEspaces.palette.muted
                                        font.pixelSize: 11
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                        text: modelData.ephemere
                                            ? Catalog.tr(vueEspaces.estFr, "Jetable · effacé à la fermeture · sans micro ni GPU", "Disposable · wiped on close · no mic/GPU")
                                            : (modelData.mode_reseau === "coupe"
                                                ? Catalog.tr(vueEspaces.estFr, "Hors-ligne · sans micro ni GPU · compte séparé", "Offline · no mic/GPU · dedicated user")
                                                : (modelData.mode_reseau === "liste-blanche"
                                                    ? Catalog.tr(vueEspaces.estFr, "Liste blanche bancaire · sans micro ni GPU", "Bank allowlist · no mic/GPU")
                                                    : Catalog.tr(vueEspaces.estFr, "Blindé · bac à sable + compte Unix séparé", "Shielded · sandbox + dedicated Unix user")))
                                    }
                                }

                                Text {
                                    text: Catalog.tr(vueEspaces.estFr, "Ouvrir ›", "Open ›")
                                    color: modelData.couleur || vueEspaces.palette.accent
                                    font.pixelSize: 12
                                    font.bold: true
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                onClicked: {
                                    vueEspaces.launchSpace(modelData.id);
                                    vueEspaces.closeRequested();
                                }
                            }
                        }

                        Rectangle {
                            visible: Boolean(modelData.ouvert)
                            Layout.preferredWidth: 68
                            Layout.preferredHeight: 68
                            radius: 16
                            color: vueEspaces.palette.elevated
                            border.width: 1
                            border.color: "#E25551"
                            Text {
                                anchors.centerIn: parent
                                text: Catalog.tr(vueEspaces.estFr, "Fermer", "Close")
                                color: "#FFB4AB"
                                font.pixelSize: 11
                                font.bold: true
                            }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: vueEspaces.closeSpace(modelData.id)
                            }
                        }
                    }
                }
            }
        }
    }
}
