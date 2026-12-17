// Codebyr OS Mobile — Studio Luma avec aperçu en direct (portage de SettingsDrawer.kt).
import QtQuick
import QtQuick.Layouts
import "LumaCatalog.js" as Catalog

Rectangle {
    id: studio
    property var settings: ({})
    property var palette: Catalog.resolvePalette("EDITORIAL_COPPER", "")
    property real bottomInset: 22

    property string activeTab: "SCENARIOS"

    signal updateSettings(var patch)
    signal resetDefaults()
    signal closeRequested()

    readonly property bool estFr: !settings.language || settings.language === "fr"
    readonly property var dockCfg: settings.dock || ({})
    readonly property var clockCfg: settings.clock || ({})
    readonly property var atelierCfg: settings.paintingAtelier || ({})

    color: "transparent"

    // Zone supérieure transparente : laisse voir l'accueil se transformer en direct !
    MouseArea {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: parent.height * 0.42
        onClicked: studio.closeRequested()
    }

    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: parent.height * 0.58
        radius: 26
        color: Catalog.qmlAlpha(studio.palette.surface, 0.96)
        border.width: 1.5
        border.color: studio.palette.accent

        MouseArea { anchors.fill: parent }

        ColumnLayout {
            anchors.fill: parent
            anchors.leftMargin: 16
            anchors.rightMargin: 16
            anchors.topMargin: 14
            anchors.bottomMargin: Math.max(12, studio.bottomInset + 6)
            spacing: 10

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                LumaIcon { Layout.preferredWidth: 20; Layout.preferredHeight: 20; iconName: "SETTINGS"; tint: studio.palette.accent }
                Text {
                    Layout.fillWidth: true
                    text: Catalog.tr(studio.estFr, "Studio Luma · Aperçu direct", "Luma Studio · Live Preview")
                    color: studio.palette.onSurface
                    font.pixelSize: 17
                    font.bold: true
                }
                Rectangle {
                    Layout.preferredHeight: 30
                    Layout.preferredWidth: 30
                    radius: 15
                    color: studio.palette.elevated
                    border.width: 1
                    border.color: studio.palette.border
                    LumaIcon { anchors.centerIn: parent; width: 15; height: 15; iconName: "CLOSE"; tint: studio.palette.onSurface }
                    MouseArea { anchors.fill: parent; onClicked: studio.closeRequested() }
                }
            }

            // Onglets horizontaux.
            Flickable {
                Layout.fillWidth: true
                Layout.preferredHeight: 34
                contentWidth: rowTabs.implicitWidth
                clip: true

                RowLayout {
                    id: rowTabs
                    spacing: 6
                    Repeater {
                        model: [
                            { id: "SCENARIOS", fr: "Scénarios", en: "Scenarios" },
                            { id: "THEMES", fr: "32 Thèmes", en: "32 Themes" },
                            { id: "ARTWORKS", fr: "24 Œuvres", en: "24 Artworks" },
                            { id: "WORLDS", fr: "Mondes", en: "Worlds" },
                            { id: "DOCK", fr: "Dock", en: "Dock" },
                            { id: "ICONS", fr: "Icônes", en: "Icons" },
                            { id: "CLOCK", fr: "Horloges", en: "Clocks" },
                            { id: "WIDGETS", fr: "Widgets", en: "Widgets" }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool sel: studio.activeTab === modelData.id
                            Layout.preferredHeight: 30
                            Layout.preferredWidth: tabLbl.implicitWidth + 20
                            radius: 15
                            color: sel ? studio.palette.accent : studio.palette.elevated
                            border.width: 1
                            border.color: sel ? studio.palette.accent : studio.palette.border
                            Text {
                                id: tabLbl
                                anchors.centerIn: parent
                                text: studio.estFr ? modelData.fr : modelData.en
                                color: sel ? "#141210" : studio.palette.onSurface
                                font.pixelSize: 12
                                font.weight: sel ? Font.DemiBold : Font.Normal
                            }
                            MouseArea { anchors.fill: parent; onClicked: studio.activeTab = modelData.id }
                        }
                    }
                }
            }

            // Contenu défilant de l'onglet actif.
            Flickable {
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentHeight: zoneOptions.implicitHeight + 12
                clip: true

                ColumnLayout {
                    id: zoneOptions
                    width: parent.width
                    spacing: 10

                    // 1. SCENARIOS (24)
                    GridLayout {
                        visible: studio.activeTab === "SCENARIOS"
                        Layout.fillWidth: true
                        columns: 2
                        rowSpacing: 8
                        columnSpacing: 8
                        Repeater {
                            model: Catalog.SCENARIOS
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool sel: (studio.settings.scenario || "PURE_DOCK") === modelData.id
                                Layout.fillWidth: true
                                Layout.preferredHeight: 46
                                radius: 12
                                color: sel ? studio.palette.accent : studio.palette.elevated
                                border.width: 1
                                border.color: sel ? studio.palette.accent : studio.palette.border
                                Text {
                                    anchors.centerIn: parent
                                    width: parent.width - 14
                                    text: studio.estFr ? modelData.fr : modelData.en
                                    color: sel ? "#141210" : studio.palette.onSurface
                                    font.pixelSize: 12
                                    font.weight: sel ? Font.Bold : Font.Normal
                                    elide: Text.ElideRight
                                    horizontalAlignment: Text.AlignHCenter
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: studio.updateSettings({ scenario: modelData.id })
                                }
                            }
                        }
                    }

                    // 2. THEMES (32) + ACCENTS (18)
                    ColumnLayout {
                        visible: studio.activeTab === "THEMES"
                        Layout.fillWidth: true
                        spacing: 10

                        Text {
                            text: Catalog.tr(studio.estFr, "Accents personnalisés (18)", "Custom Accents (18)")
                            color: studio.palette.muted
                            font.pixelSize: 11
                        }
                        Flickable {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 34
                            contentWidth: rowAcc.implicitWidth
                            clip: true
                            RowLayout {
                                id: rowAcc
                                spacing: 8
                                Rectangle {
                                    Layout.preferredWidth: 52; Layout.preferredHeight: 28; radius: 14
                                    color: studio.palette.elevated
                                    border.width: !(studio.settings.customAccentHex) ? 2 : 1
                                    border.color: studio.palette.accent
                                    Text { anchors.centerIn: parent; text: "Auto"; color: studio.palette.onSurface; font.pixelSize: 11 }
                                    MouseArea { anchors.fill: parent; onClicked: studio.updateSettings({ customAccentHex: "" }) }
                                }
                                Repeater {
                                    model: Catalog.ACCENTS
                                    delegate: Rectangle {
                                        required property var modelData
                                        Layout.preferredWidth: 28; Layout.preferredHeight: 28; radius: 14
                                        color: modelData.hex
                                        border.width: studio.settings.customAccentHex === modelData.hex ? 2.5 : 1
                                        border.color: "#FFFFFF"
                                        MouseArea { anchors.fill: parent; onClicked: studio.updateSettings({ customAccentHex: modelData.hex }) }
                                    }
                                }
                            }
                        }

                        GridLayout {
                            Layout.fillWidth: true
                            columns: 2
                            rowSpacing: 8
                            columnSpacing: 8
                            Repeater {
                                model: Catalog.THEMES
                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool sel: (studio.settings.themeId || "EDITORIAL_COPPER") === modelData.id
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 44
                                    radius: 12
                                    color: modelData.surface
                                    border.width: sel ? 2 : 1
                                    border.color: sel ? modelData.accent : modelData.border
                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 10
                                        spacing: 8
                                        Rectangle { Layout.preferredWidth: 12; Layout.preferredHeight: 12; radius: 6; color: modelData.accent }
                                        Text {
                                            Layout.fillWidth: true
                                            text: studio.estFr ? modelData.fr : modelData.en
                                            color: modelData.onSurface
                                            font.pixelSize: 11
                                            font.weight: sel ? Font.Bold : Font.Normal
                                            elide: Text.ElideRight
                                        }
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        onClicked: studio.updateSettings({ themeId: modelData.id, customAccentHex: "" })
                                    }
                                }
                            }
                        }
                    }

                    // 3. ARTWORKS (24) + Sources spéciales
                    ColumnLayout {
                        visible: studio.activeTab === "ARTWORKS"
                        Layout.fillWidth: true
                        spacing: 10

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Repeater {
                                model: [
                                    { id: "PROCEDURAL_ART", fr: "24 Œuvres", en: "24 Artworks" },
                                    { id: "DAYLIGHT_CYCLE", fr: "Cycle Solaire", en: "Daylight" },
                                    { id: "SOLID_OLED", fr: "OLED Noir", en: "OLED Black" }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool sel: (studio.settings.wallpaperSource || "PROCEDURAL_ART") === modelData.id
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 36
                                    radius: 12
                                    color: sel ? studio.palette.accent : studio.palette.elevated
                                    Text { anchors.centerIn: parent; text: studio.estFr ? modelData.fr : modelData.en; color: sel ? "#141210" : studio.palette.onSurface; font.pixelSize: 11; font.bold: sel }
                                    MouseArea { anchors.fill: parent; onClicked: studio.updateSettings({ wallpaperSource: modelData.id }) }
                                }
                            }
                        }

                        GridLayout {
                            Layout.fillWidth: true
                            columns: 2
                            rowSpacing: 8
                            columnSpacing: 8
                            Repeater {
                                model: Catalog.ARTWORKS
                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool sel: (studio.settings.artworkId || "COPPER_DUSK") === modelData.id
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 42
                                    radius: 12
                                    color: sel ? studio.palette.accent : studio.palette.elevated
                                    border.width: 1
                                    border.color: sel ? studio.palette.accent : studio.palette.border
                                    Text {
                                        anchors.centerIn: parent
                                        width: parent.width - 14
                                        text: studio.estFr ? modelData.fr : modelData.en
                                        color: sel ? "#141210" : studio.palette.onSurface
                                        font.pixelSize: 12
                                        elide: Text.ElideRight
                                        horizontalAlignment: Text.AlignHCenter
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        onClicked: studio.updateSettings({ wallpaperSource: "PROCEDURAL_ART", artworkId: modelData.id })
                                    }
                                }
                            }
                        }
                    }

                    // 4. MOTION WORLDS (12) + Performance
                    ColumnLayout {
                        visible: studio.activeTab === "WORLDS"
                        Layout.fillWidth: true
                        spacing: 10

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Repeater {
                                model: [
                                    { id: "ALWAYS_PLAY", fr: "Fluide", en: "Smooth" },
                                    { id: "ECO_30FPS", fr: "Éco", en: "Eco" },
                                    { id: "STILL_FRAME", fr: "Fixe 0%", en: "Still 0%" }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool sel: (studio.settings.motionPerformance || "ECO_30FPS") === modelData.id
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 34
                                    radius: 12
                                    color: sel ? studio.palette.accent : studio.palette.elevated
                                    Text { anchors.centerIn: parent; text: studio.estFr ? modelData.fr : modelData.en; color: sel ? "#141210" : studio.palette.onSurface; font.pixelSize: 11; font.bold: sel }
                                    MouseArea { anchors.fill: parent; onClicked: studio.updateSettings({ motionPerformance: modelData.id }) }
                                }
                            }
                        }

                        GridLayout {
                            Layout.fillWidth: true
                            columns: 2
                            rowSpacing: 8
                            columnSpacing: 8
                            Repeater {
                                model: Catalog.MOTION_WORLDS
                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool sel: (studio.settings.motionWorld || "AURORA") === modelData.id
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 42
                                    radius: 12
                                    color: sel ? studio.palette.accent : studio.palette.elevated
                                    border.width: 1
                                    border.color: sel ? studio.palette.accent : studio.palette.border
                                    Text { anchors.centerIn: parent; text: studio.estFr ? modelData.fr : modelData.en; color: sel ? "#141210" : studio.palette.onSurface; font.pixelSize: 12 }
                                    MouseArea { anchors.fill: parent; onClicked: studio.updateSettings({ motionWorld: modelData.id }) }
                                }
                            }
                        }
                    }

                    // 5. DOCK (7 surfaces + 5 formes + 2 rangées + libellés)
                    ColumnLayout {
                        visible: studio.activeTab === "DOCK"
                        Layout.fillWidth: true
                        spacing: 10

                        GridLayout {
                            Layout.fillWidth: true; columns: 2; rowSpacing: 8; columnSpacing: 8
                            Repeater {
                                model: Catalog.DOCK_SURFACES
                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool sel: (studio.dockCfg.surface || "FLOWING_GLASS") === modelData.id
                                    Layout.fillWidth: true; Layout.preferredHeight: 40; radius: 12
                                    color: sel ? studio.palette.accent : studio.palette.elevated
                                    Text { anchors.centerIn: parent; text: studio.estFr ? modelData.fr : modelData.en; color: sel ? "#141210" : studio.palette.onSurface; font.pixelSize: 12 }
                                    MouseArea { anchors.fill: parent; onClicked: studio.updateSettings({ dock: { surface: modelData.id } }) }
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true; spacing: 6
                            Repeater {
                                model: Catalog.DOCK_SHAPES
                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool sel: (studio.dockCfg.shape || "ROUNDED") === modelData.id
                                    Layout.fillWidth: true; Layout.preferredHeight: 34; radius: 10
                                    color: sel ? studio.palette.accent : studio.palette.elevated
                                    Text { anchors.centerIn: parent; text: studio.estFr ? modelData.fr : modelData.en; color: sel ? "#141210" : studio.palette.onSurface; font.pixelSize: 10 }
                                    MouseArea { anchors.fill: parent; onClicked: studio.updateSettings({ dock: { shape: modelData.id } }) }
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true; spacing: 8
                            Rectangle {
                                Layout.fillWidth: true; Layout.preferredHeight: 40; radius: 12
                                color: studio.dockCfg.showLabels !== false ? studio.palette.accent : studio.palette.elevated
                                Text { anchors.centerIn: parent; text: Catalog.tr(studio.estFr, "Noms sous icônes", "App Labels"); color: studio.dockCfg.showLabels !== false ? "#141210" : studio.palette.onSurface; font.pixelSize: 12 }
                                MouseArea { anchors.fill: parent; onClicked: studio.updateSettings({ dock: { showLabels: studio.dockCfg.showLabels === false } }) }
                            }
                            Rectangle {
                                Layout.fillWidth: true; Layout.preferredHeight: 40; radius: 12
                                color: Boolean(studio.dockCfg.showTwoRows) ? studio.palette.accent : studio.palette.elevated
                                Text { anchors.centerIn: parent; text: Catalog.tr(studio.estFr, "Dock 2 rangées", "2-Row Dock"); color: Boolean(studio.dockCfg.showTwoRows) ? "#141210" : studio.palette.onSurface; font.pixelSize: 12 }
                                MouseArea { anchors.fill: parent; onClicked: studio.updateSettings({ dock: { showTwoRows: !Boolean(studio.dockCfg.showTwoRows) } }) }
                            }
                        }
                    }

                    // 6. ICON ATELIER (10 collections + 6 formes)
                    ColumnLayout {
                        visible: studio.activeTab === "ICONS"
                        Layout.fillWidth: true
                        spacing: 10

                        GridLayout {
                            Layout.fillWidth: true; columns: 2; rowSpacing: 8; columnSpacing: 8
                            Repeater {
                                model: Catalog.ICON_COLLECTIONS
                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool sel: (studio.dockCfg.iconCollection || "ORIGINAL") === modelData.id
                                    Layout.fillWidth: true; Layout.preferredHeight: 40; radius: 12
                                    color: sel ? studio.palette.accent : studio.palette.elevated
                                    Text { anchors.centerIn: parent; text: studio.estFr ? modelData.fr : modelData.en; color: sel ? "#141210" : studio.palette.onSurface; font.pixelSize: 12 }
                                    MouseArea { anchors.fill: parent; onClicked: studio.updateSettings({ dock: { iconCollection: modelData.id } }) }
                                }
                            }
                        }

                        GridLayout {
                            Layout.fillWidth: true; columns: 3; rowSpacing: 6; columnSpacing: 6
                            Repeater {
                                model: Catalog.ICON_SHAPES
                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool sel: (studio.dockCfg.iconShape || "ROUNDED_SQUARE") === modelData.id
                                    Layout.fillWidth: true; Layout.preferredHeight: 34; radius: 10
                                    color: sel ? studio.palette.accent : studio.palette.elevated
                                    Text { anchors.centerIn: parent; text: studio.estFr ? modelData.fr : modelData.en; color: sel ? "#141210" : studio.palette.onSurface; font.pixelSize: 11 }
                                    MouseArea { anchors.fill: parent; onClicked: studio.updateSettings({ dock: { iconShape: modelData.id } }) }
                                }
                            }
                        }
                    }

                    // 7. CLOCK STYLES (8)
                    GridLayout {
                        visible: studio.activeTab === "CLOCK"
                        Layout.fillWidth: true
                        columns: 2
                        rowSpacing: 8
                        columnSpacing: 8
                        Repeater {
                            model: Catalog.CLOCK_STYLES
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool sel: (studio.clockCfg.style || "EDITORIAL_SERIF") === modelData.id
                                Layout.fillWidth: true; Layout.preferredHeight: 44; radius: 12
                                color: sel ? studio.palette.accent : studio.palette.elevated
                                Text { anchors.centerIn: parent; text: studio.estFr ? modelData.fr : modelData.en; color: sel ? "#141210" : studio.palette.onSurface; font.pixelSize: 12 }
                                MouseArea { anchors.fill: parent; onClicked: studio.updateSettings({ clock: { style: modelData.id } }) }
                            }
                        }
                    }

                    // 8. WIDGETS & RÉINITIALISATION
                    ColumnLayout {
                        visible: studio.activeTab === "WIDGETS"
                        Layout.fillWidth: true
                        spacing: 8

                        Repeater {
                            model: [
                                { k: "atelier", fr: "Cadre Tableau Musée sur l'accueil", en: "Museum Painting Frame on Home", on: Boolean(studio.atelierCfg.enabledOnHome) },
                                { k: "monitor", fr: "Moniteur RAM / Stockage / IP", en: "RAM / Storage / IP Monitor", on: Boolean(studio.settings.showSystemMonitorWidget) },
                                { k: "weatherCard", fr: "Carte Bouclier / Météo", en: "Shield / Weather Card", on: studio.settings.showWeatherWidget !== false },
                                { k: "weatherNet", fr: "Météo Open-Meteo en ligne (opt-in)", en: "Online Open-Meteo Weather (opt-in)", on: Boolean(studio.settings.weatherEnabled) }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                Layout.fillWidth: true; Layout.preferredHeight: 44; radius: 12
                                color: modelData.on ? studio.palette.accent : studio.palette.elevated
                                Text {
                                    anchors.centerIn: parent
                                    text: (studio.estFr ? modelData.fr : modelData.en) + (modelData.on ? " ✓" : "")
                                    color: modelData.on ? "#141210" : studio.palette.onSurface
                                    font.pixelSize: 12
                                    font.weight: modelData.on ? Font.DemiBold : Font.Normal
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: {
                                        if (modelData.k === "atelier") { studio.updateSettings({ paintingAtelier: { enabledOnHome: !modelData.on } }); }
                                        else if (modelData.k === "monitor") { studio.updateSettings({ showSystemMonitorWidget: !modelData.on }); }
                                        else if (modelData.k === "weatherCard") { studio.updateSettings({ showWeatherWidget: !modelData.on }); }
                                        else if (modelData.k === "weatherNet") { studio.updateSettings({ weatherEnabled: !modelData.on }); }
                                    }
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true; Layout.preferredHeight: 42; radius: 12
                            color: studio.palette.bg
                            border.width: 1; border.color: "#E25551"
                            Text { anchors.centerIn: parent; text: Catalog.tr(studio.estFr, "Réinitialiser le design Luma par défaut", "Reset Luma Defaults"); color: "#FFB4AB"; font.pixelSize: 12 }
                            MouseArea { anchors.fill: parent; onClicked: studio.resetDefaults() }
                        }
                    }
                }
            }
        }
    }
}
