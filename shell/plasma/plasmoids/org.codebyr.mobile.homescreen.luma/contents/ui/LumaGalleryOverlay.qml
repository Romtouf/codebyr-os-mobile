// Codebyr OS Mobile — Galerie 24 œuvres & Mode Veille / Chevet OLED Luma.
import QtQuick
import QtQuick.Layouts
import "LumaCatalog.js" as Catalog

Rectangle {
    id: galerie
    property var settings: ({})
    property var palette: Catalog.resolvePalette("EDITORIAL_COPPER", "")
    property date maintenant: new Date()
    property real topInset: 28
    property real bottomInset: 22

    property int indexOeuvre: 0
    property string modeVeille: "PAINTING_GALLERY"

    signal applyArtwork(string artworkId)
    signal closeRequested()

    readonly property bool estFr: !settings.language || settings.language === "fr"
    readonly property var oeuvreCourante: Catalog.ARTWORKS[indexOeuvre % Catalog.ARTWORKS.length]

    color: modeVeille === "OLED_CLOCK" ? "#000000" : "#0B0D12"

    Component.onCompleted: {
        var cur = settings.artworkId || "COPPER_DUSK";
        for (var i = 0; i < Catalog.ARTWORKS.length; i++) {
            if (Catalog.ARTWORKS[i].id === cur) {
                indexOeuvre = i;
                break;
            }
        }
    }

    LumaBackdrop {
        anchors.fill: parent
        visible: galerie.modeVeille === "BIG_CLOCK"
        wallpaperSource: "PROCEDURAL_ART"
        artworkId: galerie.oeuvreCourante.id
        motionWorld: galerie.settings.motionWorld || "AURORA"
        motionPerformance: galerie.settings.motionPerformance || "ECO_30FPS"
        accentColor: galerie.palette.accent
        brightness: 0.78
        vignette: 0.50
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: 18
        anchors.rightMargin: 18
        anchors.topMargin: Math.max(14, galerie.topInset + 8)
        anchors.bottomMargin: Math.max(14, galerie.bottomInset + 8)
        spacing: 14

        // En-tête + choix du mode veille.
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: [
                    { id: "PAINTING_GALLERY", fr: "Tableau", en: "Gallery" },
                    { id: "BIG_CLOCK", fr: "Horloge", en: "Clock" },
                    { id: "OLED_CLOCK", fr: "Chevet OLED", en: "OLED Night" }
                ]
                delegate: Rectangle {
                    required property var modelData
                    readonly property bool sel: galerie.modeVeille === modelData.id
                    Layout.preferredHeight: 32
                    Layout.fillWidth: true
                    radius: 16
                    color: sel ? galerie.palette.accent : galerie.palette.elevated
                    Text { anchors.centerIn: parent; text: galerie.estFr ? modelData.fr : modelData.en; color: sel ? "#141210" : galerie.palette.onSurface; font.pixelSize: 11; font.bold: sel }
                    MouseArea { anchors.fill: parent; onClicked: galerie.modeVeille = modelData.id }
                }
            }
            Rectangle {
                Layout.preferredWidth: 32; Layout.preferredHeight: 32; radius: 16
                color: galerie.palette.elevated
                LumaIcon { anchors.centerIn: parent; width: 16; height: 16; iconName: "CLOSE"; tint: galerie.palette.onSurface }
                MouseArea { anchors.fill: parent; onClicked: galerie.closeRequested() }
            }
        }

        // Zone centrale : Tableau encadré ou Grande Horloge / Chevet OLED.
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            Rectangle {
                visible: galerie.modeVeille === "PAINTING_GALLERY"
                anchors.centerIn: parent
                width: Math.min(parent.width - 12, 360)
                height: Math.min(parent.height - 16, 480)
                radius: 8
                color: "#3A281A"
                border.width: 10
                border.color: "#7A5536"

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 12
                    color: "#F3EDE2"

                    LumaBackdrop {
                        anchors.fill: parent
                        anchors.margins: 16
                        wallpaperSource: "PROCEDURAL_ART"
                        artworkId: galerie.oeuvreCourante.id
                        motionWorld: "NONE"
                        brightness: 1.0
                        vignette: 0.06
                        autoDim: false
                    }
                }

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 6
                    height: 24
                    width: titrePlaque.implicitWidth + 24
                    radius: 4
                    color: "#C59B5F"
                    Text {
                        id: titrePlaque
                        anchors.centerIn: parent
                        text: (galerie.estFr ? galerie.oeuvreCourante.fr : galerie.oeuvreCourante.en) + " · " + (galerie.indexOeuvre + 1) + "/24"
                        color: "#1B140C"
                        font.family: "serif"
                        font.pixelSize: 11
                        font.bold: true
                    }
                }
            }

            LumaClock {
                visible: galerie.modeVeille === "BIG_CLOCK" || galerie.modeVeille === "OLED_CLOCK"
                anchors.centerIn: parent
                clockStyle: galerie.modeVeille === "OLED_CLOCK" ? "VERTICAL_ZEN" : "EDITORIAL_SERIF"
                scaleFactor: 1.35
                palette: galerie.modeVeille === "OLED_CLOCK"
                    ? ({ onBg: "#E8A87C", onSurface: "#E8A87C", surface: "#000000", muted: "#8D5533", accent: "#E8A87C", border: "#33E8A87C" })
                    : galerie.palette
                estFr: galerie.estFr
                maintenant: galerie.maintenant
            }
        }

        // Contrôles ◀ Appliquer ▶
        RowLayout {
            visible: galerie.modeVeille !== "OLED_CLOCK"
            Layout.fillWidth: true
            spacing: 10

            Rectangle {
                Layout.preferredWidth: 50; Layout.preferredHeight: 46; radius: 23
                color: galerie.palette.elevated
                border.width: 1; border.color: galerie.palette.border
                LumaIcon { anchors.centerIn: parent; width: 20; height: 20; iconName: "ARROW_LEFT"; tint: galerie.palette.onSurface }
                MouseArea {
                    anchors.fill: parent
                    onClicked: galerie.indexOeuvre = (galerie.indexOeuvre - 1 + Catalog.ARTWORKS.length) % Catalog.ARTWORKS.length
                }
            }

            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: 46; radius: 23
                color: galerie.palette.accent
                Text {
                    anchors.centerIn: parent
                    text: Catalog.tr(galerie.estFr, "Appliquer en fond d'écran", "Set as Wallpaper")
                    color: "#141210"
                    font.pixelSize: 13
                    font.bold: true
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        galerie.applyArtwork(galerie.oeuvreCourante.id);
                        galerie.closeRequested();
                    }
                }
            }

            Rectangle {
                Layout.preferredWidth: 50; Layout.preferredHeight: 46; radius: 23
                color: galerie.palette.elevated
                border.width: 1; border.color: galerie.palette.border
                LumaIcon { anchors.centerIn: parent; width: 20; height: 20; iconName: "ARROW_RIGHT"; tint: galerie.palette.onSurface }
                MouseArea {
                    anchors.fill: parent
                    onClicked: galerie.indexOeuvre = (galerie.indexOeuvre + 1) % Catalog.ARTWORKS.length
                }
            }
        }
    }
}
