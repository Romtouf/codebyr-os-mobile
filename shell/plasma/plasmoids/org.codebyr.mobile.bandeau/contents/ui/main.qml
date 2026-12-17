// Codebyr OS Mobile — bandeau d'Espace permanent (couche système de confiance).
//
// Affiche la pastille et le liseré couleur de l'Espace actif, lus uniquement
// depuis le service d'identité hôte (codebyr-shell-identite, vérifié par UID
// noyau). Aucune application isolée ne peut modifier ni recouvrir cette zone.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.plasma5support as Plasma5Support

PlasmoidItem {
    id: racine

    property bool estEspace: false
    property string espaceId: ""
    property string espaceNom: ""
    property string espaceCouleur: "#4E8FEF"
    property bool blinde: false
    property bool horsLigne: false
    property bool listeBlanche: false
    property bool audioActif: true
    property string modeVerif: "hote"

    readonly property color couleurValide: /^#[0-9A-Fa-f]{6}$/.test(espaceCouleur)
        ? espaceCouleur : "#6E7681"

    preferredRepresentation: compactRepresentation

    Plasma5Support.DataSource {
        id: lecteurEtat
        engine: "executable"
        connectedSources: ["sh -c 'cat \"${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/codebyr/espace-actif.json\" 2>/dev/null || printf \"{}\"'"]
        interval: 2000
        onNewData: function (source, data) {
            var brut = (data["stdout"] || "").trim();
            if (!brut) {
                return;
            }
            try {
                var etat = JSON.parse(brut);
                racine.estEspace = Boolean(etat.est_espace);
                racine.espaceId = String(etat.id || "");
                racine.espaceNom = String(etat.nom || "");
                racine.espaceCouleur = String(etat.couleur || "#6E7681");
                racine.blinde = Boolean(etat.blinde);
                racine.horsLigne = Boolean(etat.hors_ligne);
                racine.listeBlanche = Boolean(etat.liste_blanche);
                racine.audioActif = etat.audio !== false;
                racine.modeVerif = String(etat.verifie || "hote");
            } catch (_e) {
                // Conserver le dernier état sûr.
            }
        }
    }

    Plasma5Support.DataSource {
        id: lanceurSceau
        engine: "executable"
        connectedSources: []
        onNewData: function (source) {
            disconnectSource(source);
        }
    }

    compactRepresentation: Item {
        id: bandeau
        implicitHeight: 32
        implicitWidth: Math.max(140, contenu.implicitWidth + 24)
        Layout.fillWidth: true

        Rectangle {
            anchors.fill: parent
            color: racine.estEspace ? Qt.rgba(racine.couleurValide.r,
                                              racine.couleurValide.g,
                                              racine.couleurValide.b, 0.24)
                                    : "transparent"
        }

        // Fin liseré permanent en bas de la barre système : signature visuelle de l'Espace.
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: racine.estEspace ? 4 : 0
            color: racine.couleurValide
        }

        RowLayout {
            id: contenu
            anchors.centerIn: parent
            spacing: 6

            Rectangle {
                Layout.preferredWidth: 10
                Layout.preferredHeight: 10
                radius: 5
                color: racine.estEspace ? racine.couleurValide : "#43C7DF"
            }

            Text {
                text: racine.estEspace ? racine.espaceNom : "Codebyr"
                color: "#E7EEF1"
                font.bold: true
                font.pixelSize: 13
            }

            Text {
                visible: racine.estEspace && racine.horsLigne
                text: "HORS-LIGNE"
                color: "#FFB4AB"
                font.bold: true
                font.pixelSize: 10
            }

            Text {
                visible: racine.estEspace && racine.listeBlanche
                text: "FILTRÉ"
                color: "#A7F3D0"
                font.bold: true
                font.pixelSize: 10
            }

            Text {
                visible: racine.estEspace && !racine.audioActif
                text: "MICRO COUPÉ"
                color: "#FDE68A"
                font.bold: true
                font.pixelSize: 10
            }
        }

        MouseArea {
            anchors.fill: parent
            onClicked: lanceurSceau.connectSource("sh -c 'setsid -f /usr/bin/codebyr-mobile-sceau >/dev/null 2>&1 || (/usr/bin/codebyr-mobile-sceau >/dev/null 2>&1 &)'")
        }
    }
}
