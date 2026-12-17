// Codebyr OS Mobile — tiroir d'applications tactile Luma (portage d'AppDrawerScreen.kt).
import QtQuick
import QtQuick.Layouts
import "LumaCatalog.js" as Catalog

Rectangle {
    id: tiroir
    property var apps: []
    property var settings: ({})
    property var palette: Catalog.resolvePalette("EDITORIAL_COPPER", "")
    property real topInset: 28
    property real bottomInset: 22

    property string selectedCategory: "ALL"
    property string searchQuery: ""

    signal launchApp(var app)
    signal appContextMenu(var app)
    signal closeRequested()

    readonly property bool estFr: !settings.language || settings.language === "fr"
    readonly property var dockCfg: settings.dock || ({})

    color: Catalog.qmlAlpha(palette.bg, 0.94)

    function appsFiltrees() {
        var pinned = settings.pinnedDockIds || [];
        var q = (searchQuery || "").trim().toLowerCase();
        var res = [];
        for (var i = 0; i < apps.length; i++) {
            var a = apps[i];
            if (selectedCategory === "FAVORITES" && pinned.indexOf(a.id) < 0) { continue; }
            if (selectedCategory !== "ALL" && selectedCategory !== "FAVORITES" && a.category !== selectedCategory) { continue; }
            if (q.length > 0 && a.name.toLowerCase().indexOf(q) < 0 && a.id.toLowerCase().indexOf(q) < 0) { continue; }
            res.push(a);
        }
        return res;
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        anchors.topMargin: Math.max(14, tiroir.topInset + 8)
        anchors.bottomMargin: Math.max(12, tiroir.bottomInset + 8)
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            LumaIcon { Layout.preferredWidth: 22; Layout.preferredHeight: 22; iconName: "APPS"; tint: tiroir.palette.accent }
            Text {
                Layout.fillWidth: true
                text: Catalog.tr(tiroir.estFr, "Applications", "All Apps") + " (" + tiroir.appsFiltrees().length + ")"
                color: tiroir.palette.onBg
                font.pixelSize: 20
                font.bold: true
            }
            Rectangle {
                Layout.preferredHeight: 34
                Layout.preferredWidth: fermerTxt.implicitWidth + 24
                radius: 17
                color: tiroir.palette.elevated
                border.width: 1
                border.color: tiroir.palette.border
                Text { id: fermerTxt; anchors.centerIn: parent; text: Catalog.tr(tiroir.estFr, "Fermer", "Close"); color: tiroir.palette.onSurface; font.pixelSize: 12 }
                MouseArea { anchors.fill: parent; onClicked: tiroir.closeRequested() }
            }
        }

        // Champ recherche tactile.
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 46
            radius: 14
            color: tiroir.palette.surface
            border.width: champRech.activeFocus ? 1.5 : 1
            border.color: champRech.activeFocus ? tiroir.palette.accent : tiroir.palette.border

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 8
                LumaIcon { Layout.preferredWidth: 18; Layout.preferredHeight: 18; iconName: "SEARCH"; tint: tiroir.palette.muted }
                TextInput {
                    id: champRech
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    verticalAlignment: TextInput.AlignVCenter
                    color: tiroir.palette.onSurface
                    font.pixelSize: 14
                    onTextChanged: tiroir.searchQuery = text
                    Text {
                        anchors.fill: parent
                        verticalAlignment: Text.AlignVCenter
                        visible: champRech.text.length === 0
                        text: Catalog.tr(tiroir.estFr, "Rechercher une application…", "Search apps…")
                        color: tiroir.palette.muted
                        font.pixelSize: 14
                    }
                }
            }
        }

        // Pilules catégories + Espaces Codebyr.
        Flickable {
            Layout.fillWidth: true
            Layout.preferredHeight: 36
            contentWidth: ligneCats.implicitWidth
            clip: true

            RowLayout {
                id: ligneCats
                spacing: 8
                Repeater {
                    model: [
                        { id: "ALL", fr: "Toutes", en: "All" },
                        { id: "FAVORITES", fr: "Dock", en: "Pinned" },
                        { id: "ESPACES", fr: "Codebyr", en: "Codebyr" },
                        { id: "TOOLS", fr: "Outils", en: "Tools" },
                        { id: "VIDEO", fr: "Vidéo", en: "Video" },
                        { id: "MUSIC", fr: "Musique", en: "Music" },
                        { id: "GAMES", fr: "Jeux", en: "Games" },
                        { id: "SYSTEM", fr: "Système", en: "System" }
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool sel: tiroir.selectedCategory === modelData.id
                        Layout.preferredHeight: 32
                        Layout.preferredWidth: catTxt.implicitWidth + 24
                        radius: 16
                        color: sel ? tiroir.palette.accent : tiroir.palette.elevated
                        border.width: 1
                        border.color: sel ? tiroir.palette.accent : tiroir.palette.border
                        Text {
                            id: catTxt
                            anchors.centerIn: parent
                            text: tiroir.estFr ? modelData.fr : modelData.en
                            color: sel ? "#141210" : tiroir.palette.onSurface
                            font.pixelSize: 12
                            font.weight: sel ? Font.DemiBold : Font.Normal
                        }
                        MouseArea { anchors.fill: parent; onClicked: tiroir.selectedCategory = modelData.id }
                    }
                }
            }
        }

        // Grille tactile 4 colonnes.
        GridView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            cellWidth: Math.max(82, Math.floor(width / 4))
            cellHeight: 96
            model: tiroir.appsFiltrees()

            delegate: Item {
                required property var modelData
                width: GridView.view.cellWidth
                height: GridView.view.cellHeight
                LumaIconCard {
                    anchors.centerIn: parent
                    app: modelData
                    palette: tiroir.palette
                    iconCollection: tiroir.dockCfg.iconCollection || "ORIGINAL"
                    iconShape: tiroir.dockCfg.iconShape || "ROUNDED_SQUARE"
                    showLabel: true
                    tileSize: 54
                    onClicked: {
                        tiroir.launchApp(modelData);
                        tiroir.closeRequested();
                    }
                    onPressAndHold: tiroir.appContextMenu(modelData)
                }
            }
        }
    }
}
