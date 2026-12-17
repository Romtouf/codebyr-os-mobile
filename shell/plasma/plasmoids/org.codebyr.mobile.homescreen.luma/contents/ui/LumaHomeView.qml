// Codebyr OS Mobile — écran d'accueil Luma Linux (portage fidèle de PhoneHomeScreen.kt).
// Glisser haut = Tiroir d'applications · Glisser bas = Centre de contrôle · Appui long = Options.
import QtQuick
import QtQuick.Layouts
import "LumaCatalog.js" as Catalog

Item {
    id: accueil

    property var settings: ({})
    property var palette: Catalog.resolvePalette("EDITORIAL_COPPER", "")
    property var dockApps: []
    property var spaces: []
    property var stats: ({ usedRamMb: 0, totalRamMb: 0, freeStorageGb: 0, ipAddress: "" })
    property var weather: ({ enabled: false, city: "", temperatureC: null, condition: "SUNNY" })
    property date maintenant: new Date()
    property real topInset: 28
    property real bottomInset: 22

    signal launchApp(var app)
    signal appContextMenu(var app)
    signal launchSpace(string spaceId)
    signal openAppDrawer()
    signal openSpacesDrawer()
    signal openGallery()
    signal openControlCenter()
    signal openStudio()
    signal switchScenario(string scenarioId)
    signal refreshWeather()

    readonly property bool estFr: !settings.language || settings.language === "fr"
    readonly property string sc: settings.scenario || "PURE_DOCK"
    readonly property bool estMachineTemps: Catalog.isTimeMachine(sc)
    readonly property var dockCfg: settings.dock || ({})
    readonly property var clockCfg: settings.clock || ({})
    readonly property var atelierCfg: settings.paintingAtelier || ({})

    function couleurDockFond() {
        var surf = dockCfg.surface || "FLOWING_GLASS";
        if (surf === "TRANSPARENT") { return "transparent"; }
        if (surf === "SOLID_DARK") { return "#EB12141A"; }
        if (surf === "SOLID_LIGHT") { return "#E6F4F1EC"; }
        if (surf === "WARM_WOOD") { return "#DF462A18"; }
        if (surf === "FROSTED_GLASS") { return Catalog.qmlAlpha(palette.surface, 0.88); }
        if (surf === "TRANSLUCENT_GLASS") { return Catalog.qmlAlpha(palette.surface, 0.62); }
        return Catalog.qmlAlpha(palette.surface, 0.78);
    }

    function iconeMeteo(cond) {
        if (cond === "CLEAR_NIGHT") { return "MOON"; }
        if (cond === "CLOUDY") { return "CLOUD"; }
        if (cond === "RAIN") { return "RAIN"; }
        if (cond === "STORM") { return "STORM"; }
        if (cond === "SNOW") { return "SNOW"; }
        if (cond === "FOG") { return "FOG"; }
        return "SUN";
    }

    // Geste vertical sur toute la surface : glisser haut = Apps, glisser bas = Centre de contrôle.
    MouseArea {
        id: zoneGestes
        anchors.fill: parent
        property real yDepart: 0
        onPressed: function (mouse) { yDepart = mouse.y; }
        onReleased: function (mouse) {
            var dy = mouse.y - yDepart;
            if (dy < -75) {
                accueil.openAppDrawer();
            } else if (dy > 75) {
                accueil.openControlCenter();
            }
        }
    }

    // Voile d'époque pour les 5 scénarios Machine à Temps (1960–2000).
    Rectangle {
        anchors.fill: parent
        visible: accueil.estMachineTemps
        opacity: 0.72
        gradient: Gradient {
            GradientStop {
                position: 0.0
                color: accueil.sc === "TIME_1960S" ? "#3E2618"
                    : (accueil.sc === "TIME_1970S" ? "#3B3D42"
                    : (accueil.sc === "TIME_1980S" ? "#12062B"
                    : (accueil.sc === "TIME_1990S" ? "#007B7F" : "#0B4F8A")))
            }
            GradientStop {
                position: 1.0
                color: accueil.sc === "TIME_1960S" ? "#1A0F09"
                    : (accueil.sc === "TIME_1970S" ? "#191A1D"
                    : (accueil.sc === "TIME_1980S" ? "#0D041E"
                    : (accueil.sc === "TIME_1990S" ? "#005B5E" : "#0E3E66")))
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: 18
        anchors.rightMargin: 18
        anchors.topMargin: Math.max(14, accueil.topInset + 8)
        anchors.bottomMargin: Math.max(12, accueil.bottomInset + 8)
        spacing: 10

        // 1. Zone haute : Sélecteur décennies (si Machine à Temps) + Horloge Luma + Météo/Bouclier + Moniteur.
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 10

            // Pilules Machine à Temps (60s–2000s).
            RowLayout {
                visible: accueil.estMachineTemps
                Layout.fillWidth: true
                spacing: 6

                Repeater {
                    model: [
                        { id: "TIME_1960S", lbl: "60s" },
                        { id: "TIME_1970S", lbl: "70s" },
                        { id: "TIME_1980S", lbl: "80s" },
                        { id: "TIME_1990S", lbl: "90s" },
                        { id: "TIME_2000S", lbl: "2000s" }
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool actif: accueil.sc === modelData.id
                        Layout.preferredHeight: 28
                        Layout.preferredWidth: lblEra.implicitWidth + 20
                        radius: 14
                        color: actif ? accueil.palette.accent : Qt.rgba(0, 0, 0, 0.42)
                        border.width: 1
                        border.color: accueil.palette.accent
                        Text {
                            id: lblEra
                            anchors.centerIn: parent
                            text: modelData.lbl
                            color: actif ? "#141210" : "#FFFFFF"
                            font.pixelSize: 12
                            font.bold: true
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: accueil.switchScenario(modelData.id)
                        }
                    }
                }
            }

            // Horloge Luma (Éditorial Serif par défaut).
            LumaClock {
                Layout.fillWidth: true
                clockStyle: accueil.sc === "ZEN_MINIMAL" ? "VERTICAL_ZEN" : (accueil.clockCfg.style || "EDITORIAL_SERIF")
                use24Hour: accueil.clockCfg.use24Hour !== false
                showSeconds: Boolean(accueil.clockCfg.showSeconds)
                showDate: accueil.clockCfg.showDate !== false
                showGreeting: accueil.clockCfg.showGreeting !== false
                estFr: accueil.estFr
                scaleFactor: accueil.sc === "HIGH_LEGIBILITY" ? 1.06 : 0.90
                palette: accueil.palette
                maintenant: accueil.maintenant
            }

            // Pilule Météo / Bouclier Codebyr (zéro réseau par défaut jusqu'à activation explicite).
            Rectangle {
                visible: accueil.settings.showWeatherWidget !== false
                Layout.fillWidth: true
                Layout.preferredHeight: 54
                radius: 16
                color: Catalog.qmlAlpha(accueil.palette.surface, 0.76)
                border.width: 1
                border.color: accueil.palette.border

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    spacing: 12

                    LumaIcon {
                        Layout.preferredWidth: 22
                        Layout.preferredHeight: 22
                        iconName: (accueil.weather && accueil.weather.enabled && accueil.weather.temperatureC !== null)
                            ? accueil.iconeMeteo(accueil.weather.condition) : "SHIELD"
                        tint: accueil.palette.accent
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Text {
                            text: (accueil.weather && accueil.weather.enabled && accueil.weather.temperatureC !== null)
                                ? (Math.round(accueil.weather.temperatureC) + "°C · " + (accueil.weather.city || "Open-Meteo"))
                                : Catalog.tr(accueil.estFr, "Bouclier Codebyr actif · Espaces isolés", "Codebyr Shield active · Isolated Spaces")
                            color: accueil.palette.onSurface
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                        Text {
                            text: (accueil.weather && accueil.weather.enabled && accueil.weather.temperatureC !== null)
                                ? Catalog.tr(accueil.estFr, "Appuyer pour actualiser la météo", "Tap to refresh weather")
                                : Catalog.tr(accueil.estFr, "Hors ligne par défaut · Toucher pour ouvrir le Sceau", "Offline by default · Tap to open Seal")
                            color: accueil.palette.muted
                            font.pixelSize: 11
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        if (accueil.weather && accueil.weather.enabled) {
                            accueil.refreshWeather();
                        } else {
                            accueil.openSpacesDrawer();
                        }
                    }
                }
            }

            // Pilule Moniteur Système Linux (RAM · Stockage · IP · Température CPU).
            Rectangle {
                visible: Boolean(accueil.settings.showSystemMonitorWidget) || accueil.sc === "COMPACT_BOX" || accueil.sc === "WIDGET_SHELF" || accueil.sc === "SPLIT_DASHBOARD"
                Layout.fillWidth: true
                Layout.preferredHeight: 36
                radius: 14
                color: Catalog.qmlAlpha(accueil.palette.surface, 0.72)
                border.width: 1
                border.color: accueil.palette.border

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 8
                    LumaIcon { Layout.preferredWidth: 16; Layout.preferredHeight: 16; iconName: "MONITOR"; tint: accueil.palette.accent }
                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        font.family: "monospace"
                        font.pixelSize: 11
                        color: accueil.palette.onSurface
                        text: {
                            var pct = accueil.stats.totalRamMb > 0 ? Math.round((accueil.stats.usedRamMb * 100) / accueil.stats.totalRamMb) : 0;
                            var s = "RAM " + pct + "% · " + accueil.stats.freeStorageGb + " Go";
                            if (accueil.stats.ipAddress) { s += " · " + accueil.stats.ipAddress; }
                            if (accueil.stats.cpuTempC !== null && accueil.stats.cpuTempC !== undefined) { s += " · " + Math.round(accueil.stats.cpuTempC) + "°C"; }
                            return s;
                        }
                    }
                }
            }

            // Mémo rapide Luma.
            Rectangle {
                visible: Boolean(accueil.settings.showQuickNoteWidget) && (accueil.settings.quickNoteText || "").length > 0
                Layout.fillWidth: true
                Layout.preferredHeight: noteLbl.implicitHeight + 18
                radius: 14
                color: Catalog.qmlAlpha(accueil.palette.surface, 0.75)
                border.width: 1
                border.color: accueil.palette.accent

                Text {
                    id: noteLbl
                    anchors.fill: parent
                    anchors.margins: 9
                    text: "« " + (accueil.settings.quickNoteText || "") + " »"
                    color: accueil.palette.onSurface
                    font.family: "serif"
                    font.pixelSize: 13
                    wrapMode: Text.WordWrap
                }
            }
        }

        // 2. Zone centrale : Atelier Tableau, Cadran Horloge, Étagères Noyer ou mur respirant + Espaces Codebyr.
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            // Scénario Galerie d'Art / Atelier Tableau encadré avec plaque laiton.
            Rectangle {
                visible: accueil.sc === "EXHIBIT_GALLERY" || Boolean(accueil.atelierCfg.enabledOnHome)
                anchors.centerIn: parent
                width: Math.min(parent.width - 16, 300)
                height: Math.min(parent.height - 10, 320)
                radius: 6
                color: "#3A281A"
                border.width: 8
                border.color: "#7A5536"

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 10
                    color: "#F3EDE2"

                    LumaBackdrop {
                        anchors.fill: parent
                        anchors.margins: 14
                        wallpaperSource: accueil.settings.wallpaperSource || "PROCEDURAL_ART"
                        artworkId: accueil.settings.artworkId || "COPPER_DUSK"
                        motionWorld: "NONE"
                        brightness: 1.0
                        vignette: 0.08
                        autoDim: false
                    }
                }

                Rectangle {
                    visible: accueil.atelierCfg.showBrassPlaque !== false
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 4
                    height: 20
                    width: plaqueTxt.implicitWidth + 18
                    radius: 3
                    color: "#C59B5F"
                    Text {
                        id: plaqueTxt
                        anchors.centerIn: parent
                        text: (accueil.atelierCfg.plaqueText && accueil.atelierCfg.plaqueText.length > 0)
                            ? accueil.atelierCfg.plaqueText
                            : Catalog.artworkTitle(accueil.settings.artworkId || "COPPER_DUSK", accueil.estFr)
                        color: "#1B140C"
                        font.family: "serif"
                        font.pixelSize: 10
                        font.bold: true
                    }
                }
            }

            // Scénario Cadran Horloge.
            LumaClock {
                visible: accueil.sc === "WATCH_DIAL"
                anchors.centerIn: parent
                clockStyle: "ANALOG_DIAL"
                showDate: false
                showGreeting: false
                scaleFactor: 1.85
                palette: accueil.palette
                maintenant: accueil.maintenant
            }

            // Ruban discret d'accès direct aux Espaces Codebyr en bas de l'espace central.
            Flickable {
                visible: !(accueil.sc === "EXHIBIT_GALLERY" || Boolean(accueil.atelierCfg.enabledOnHome)) && accueil.spaces.length > 0
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 36
                contentWidth: ligneEspaces.implicitWidth
                clip: true

                RowLayout {
                    id: ligneEspaces
                    spacing: 8

                    Repeater {
                        model: accueil.spaces
                        delegate: Rectangle {
                            required property var modelData
                            Layout.preferredHeight: 32
                            Layout.preferredWidth: contenuEsp.implicitWidth + 22
                            radius: 16
                            color: Catalog.qmlAlpha(accueil.palette.surface, 0.78)
                            border.width: 1
                            border.color: modelData.couleur || accueil.palette.border

                            RowLayout {
                                id: contenuEsp
                                anchors.centerIn: parent
                                spacing: 7
                                Rectangle {
                                    Layout.preferredWidth: 8
                                    Layout.preferredHeight: 8
                                    radius: 4
                                    color: modelData.couleur || accueil.palette.accent
                                }
                                Text {
                                    text: modelData.nom
                                    color: accueil.palette.onSurface
                                    font.pixelSize: 12
                                    font.weight: Font.Medium
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                onClicked: accueil.launchSpace(modelData.id)
                            }
                        }
                    }
                }
            }
        }

        // 3. Dock Luma flottant (Verre Fluide / Dépoli / Noyer / Atelier Icônes).
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: contenuDock.implicitHeight + 18
            radius: Catalog.dockRadius(accueil.dockCfg.shape || "ROUNDED")
            color: accueil.couleurDockFond()
            border.width: (accueil.dockCfg.surface || "FLOWING_GLASS") === "TRANSPARENT" ? 0 : 1
            border.color: accueil.palette.border

            ColumnLayout {
                id: contenuDock
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 6

                Flickable {
                    Layout.fillWidth: true
                    Layout.preferredHeight: (accueil.dockCfg.showLabels !== false) ? 84 : 62
                    contentWidth: Math.max(width, ligneDock1.implicitWidth)
                    clip: true

                    RowLayout {
                        id: ligneDock1
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6

                        Repeater {
                            model: (accueil.dockCfg.showTwoRows && accueil.dockApps.length > 4)
                                ? accueil.dockApps.slice(0, Math.ceil(accueil.dockApps.length / 2))
                                : accueil.dockApps

                            delegate: LumaIconCard {
                                required property var modelData
                                required property int index
                                app: modelData
                                palette: accueil.palette
                                iconCollection: accueil.dockCfg.iconCollection || "ORIGINAL"
                                iconShape: accueil.dockCfg.iconShape || "ROUNDED_SQUARE"
                                showLabel: accueil.dockCfg.showLabels !== false
                                tileSize: Math.round(52 * Math.max(0.8, Math.min(1.15, accueil.dockCfg.iconScale || 1.0)))
                                polaroid: accueil.sc === "PHOTO_DESK"
                                tiltAngle: ((index % 3) - 1) * 3.0
                                onClicked: accueil.launchApp(modelData)
                                onPressAndHold: accueil.appContextMenu(modelData)
                            }
                        }
                    }
                }

                Flickable {
                    visible: Boolean(accueil.dockCfg.showTwoRows) && accueil.dockApps.length > 4
                    Layout.fillWidth: true
                    Layout.preferredHeight: (accueil.dockCfg.showLabels !== false) ? 84 : 62
                    contentWidth: Math.max(width, ligneDock2.implicitWidth)
                    clip: true

                    RowLayout {
                        id: ligneDock2
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6

                        Repeater {
                            model: (accueil.dockCfg.showTwoRows && accueil.dockApps.length > 4)
                                ? accueil.dockApps.slice(Math.ceil(accueil.dockApps.length / 2))
                                : []

                            delegate: LumaIconCard {
                                required property var modelData
                                app: modelData
                                palette: accueil.palette
                                iconCollection: accueil.dockCfg.iconCollection || "ORIGINAL"
                                iconShape: accueil.dockCfg.iconShape || "ROUNDED_SQUARE"
                                showLabel: accueil.dockCfg.showLabels !== false
                                tileSize: Math.round(52 * Math.max(0.8, Math.min(1.15, accueil.dockCfg.iconScale || 1.0)))
                                onClicked: accueil.launchApp(modelData)
                                onPressAndHold: accueil.appContextMenu(modelData)
                            }
                        }
                    }
                }
            }
        }

        // 4. Barre d'actions rapides en pilule (Apps · Espaces · Galerie · Contrôle · Studio).
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 54
            radius: 27
            color: Catalog.qmlAlpha(accueil.palette.surface, 0.86)
            border.width: 1
            border.color: accueil.palette.border

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                spacing: 4

                Repeater {
                    model: [
                        { id: "apps", icon: "APPS", fr: "Apps", en: "Apps" },
                        { id: "spaces", icon: "SHIELD", fr: "Espaces", en: "Spaces" },
                        { id: "gallery", icon: "GALLERY", fr: "Galerie", en: "Gallery" },
                        { id: "control", icon: "CONTROL", fr: "Contrôle", en: "Control" },
                        { id: "studio", icon: "SETTINGS", fr: "Studio", en: "Studio" }
                    ]
                    delegate: Item {
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: 2
                            LumaIcon {
                                Layout.alignment: Qt.AlignHCenter
                                Layout.preferredWidth: 19
                                Layout.preferredHeight: 19
                                iconName: modelData.icon
                                tint: accueil.palette.accent
                            }
                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: accueil.estFr ? modelData.fr : modelData.en
                                color: accueil.palette.onSurface
                                font.pixelSize: 10
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                if (modelData.id === "apps") { accueil.openAppDrawer(); }
                                else if (modelData.id === "spaces") { accueil.openSpacesDrawer(); }
                                else if (modelData.id === "gallery") { accueil.openGallery(); }
                                else if (modelData.id === "control") { accueil.openControlCenter(); }
                                else if (modelData.id === "studio") { accueil.openStudio(); }
                            }
                        }
                    }
                }
            }
        }

        Text {
            Layout.alignment: Qt.AlignHCenter
            text: Catalog.tr(
                accueil.estFr,
                "▲ Glisser haut : Applications · ▼ Bas : Contrôle · Appui long : Options",
                "▲ Swipe up: Apps · ▼ Swipe down: Control · Long-press: Options"
            )
            color: accueil.palette.onBg
            opacity: 0.48
            font.pixelSize: 10
        }
    }
}
