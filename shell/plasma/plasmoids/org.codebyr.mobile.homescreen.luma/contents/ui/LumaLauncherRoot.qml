// Codebyr OS Mobile — racine interactive du lanceur Luma Linux (partagée Plasma Mobile + aperçu).
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasma5support as Plasma5Support
import "LumaCatalog.js" as Catalog

Item {
    id: racine

    property real topInset: 28
    property real bottomInset: 22

    property var settings: ({
        language: "fr",
        scenario: "PURE_DOCK",
        motionWorld: "NONE",
        motionPerformance: "STILL_FRAME",
        themeId: "EDITORIAL_COPPER",
        customAccentHex: "",
        wallpaperSource: "PROCEDURAL_ART",
        artworkId: "COPPER_DUSK",
        localWallpaperPath: "",
        wallpaperBrightness: 0.88,
        wallpaperVignette: 0.45,
        autoDimBrightWallpapers: true,
        showWeatherWidget: true,
        showSystemMonitorWidget: false,
        showQuickNoteWidget: false,
        quickNoteText: "",
        weatherEnabled: false,
        paintingAtelier: { enabledOnHome: false, showBrassPlaque: true, plaqueText: "" },
        dock: { surface: "FLOWING_GLASS", shape: "ROUNDED", iconCollection: "ORIGINAL", iconShape: "ROUNDED_SQUARE", iconScale: 1.0, showLabels: true, showTwoRows: false },
        clock: { style: "EDITORIAL_SERIF", use24Hour: true, showSeconds: false, showDate: true, showGreeting: true }
    })
    property var apps: []
    property var dockApps: []
    property var spaces: []
    property var stats: ({ usedRamMb: 0, totalRamMb: 0, freeStorageGb: 0, totalStorageGb: 0, networkName: "", ipAddress: "", volumePercent: 50, isMuted: false })
    property var weather: ({ enabled: false, city: "", temperatureC: null, condition: "SUNNY" })
    property date maintenant: new Date()

    property string overlayActif: "NONE" // NONE | APPS | CONTROL | STUDIO | GALLERY
    property var appMenuContext: null

    readonly property bool estFr: !settings.language || settings.language === "fr"
    readonly property var palette: Catalog.resolvePalette(settings.themeId || "EDITORIAL_COPPER", settings.customAccentHex || "")

    function fermerOverlays() {
        overlayActif = "NONE";
        appMenuContext = null;
    }

    function fusionnerLocal(base, patch) {
        var out = {};
        var k;
        for (k in base) { out[k] = base[k]; }
        for (k in patch) {
            if (patch[k] !== null && typeof patch[k] === "object" && !Array.isArray(patch[k]) && typeof out[k] === "object" && out[k] !== null) {
                out[k] = fusionnerLocal(out[k], patch[k]);
            } else {
                out[k] = patch[k];
            }
        }
        return out;
    }

    function appliquerPatch(patch) {
        // Mise à jour immédiate de l'aperçu en direct puis persistance via codebyr-luma.
        settings = fusionnerLocal(settings, patch);
        var json = JSON.stringify(patch).replace(new RegExp("'", "g"), "'\\''");
        sourceActions.connectSource("/usr/bin/codebyr-luma --patch '" + json + "'");
    }

    function lancerApp(app) {
        if (!app || !/^[A-Za-z0-9._-]+\.desktop$/.test(app.id || "")) { return; }
        sourceActions.connectSource("/usr/bin/codebyr-luma --lancer-app " + app.id);
    }

    function lancerEspace(espId) {
        if (!/^[a-z][a-z0-9-]{0,19}$/.test(espId || "")) { return; }
        sourceActions.connectSource("/usr/bin/codebyr-luma --lancer-espace " + espId);
    }

    function fermerEspace(espId) {
        if (!/^[a-z][a-z0-9-]{0,19}$/.test(espId || "")) { return; }
        sourceActions.connectSource("/usr/bin/codebyr-luma --fermer-espace " + espId);
    }

    function creerEspace(nom, couleur) {
        var n = (nom || "").replace(new RegExp("'", "g"), "'\\''");
        if (!n || !/^#[0-9A-Fa-f]{6}$/.test(couleur || "")) { return; }
        sourceActions.connectSource("/usr/bin/codebyr-luma --creer-espace '" + n + "' '" + couleur + "'");
    }

    function lancerDesktopId(desktopId) {
        if (!/^[A-Za-z0-9._-]+\.desktop$/.test(desktopId || "")) { return; }
        sourceActions.connectSource("/usr/bin/codebyr-luma --lancer-app " + desktopId);
    }

    function executerDetache(cmd) {
        if (!cmd) { return; }
        var propre = cmd.replace(new RegExp("'", "g"), "'\\''");
        sourceActions.connectSource("sh -c 'setsid -f " + propre + " >/dev/null 2>&1 || (" + propre + " >/dev/null 2>&1 &)'");
    }

    function epinglerApp(app) {
        if (!app || !/^[A-Za-z0-9._-]+\.desktop$/.test(app.id || "")) { return; }
        sourceActions.connectSource("/usr/bin/codebyr-luma --epingler " + app.id);
    }

    Plasma5Support.DataSource {
        id: sourceEtat
        engine: "executable"
        connectedSources: ["/usr/bin/codebyr-luma --etat"]
        onNewData: function (src, data) {
            var brut = (data["stdout"] || "").trim();
            disconnectSource(src);
            if (!brut) { return; }
            try {
                var obj = JSON.parse(brut);
                if (obj.settings) { racine.settings = obj.settings; }
                if (obj.apps) { racine.apps = obj.apps; }
                if (obj.dock) { racine.dockApps = obj.dock; }
                if (obj.spaces) { racine.spaces = obj.spaces; }
                if (obj.stats) { racine.stats = obj.stats; }
                if (obj.weather) { racine.weather = obj.weather; }
            } catch (_e) {
            }
        }
    }

    Plasma5Support.DataSource {
        id: sourceActions
        engine: "executable"
        connectedSources: []
        onNewData: function (src, data) {
            var brut = (data["stdout"] || "").trim();
            disconnectSource(src);
            if (src.indexOf("--epingler") >= 0 || src.indexOf("--reinitialiser") >= 0 ||
                src.indexOf("--creer-espace") >= 0 || src.indexOf("--fermer-espace") >= 0 ||
                src.indexOf("--lancer-espace") >= 0) {
                sourceEtat.connectSource("/usr/bin/codebyr-luma --etat");
            } else if (src.indexOf("--volume") >= 0 || src.indexOf("--stats") >= 0) {
                try {
                    var res = JSON.parse(brut);
                    if (res.stats) { racine.stats = res.stats; }
                    else if (res.totalRamMb !== undefined) { racine.stats = res; }
                } catch (_e) {}
            } else if (src.indexOf("--meteo") >= 0) {
                try { racine.weather = JSON.parse(brut); } catch (_e) {}
            }
        }
    }

    Timer {
        interval: (racine.settings.clock && racine.settings.clock.showSeconds) ? 1000 : 15000
        running: true
        repeat: true
        onTriggered: racine.maintenant = new Date()
    }

    Timer {
        interval: 15000
        running: Boolean(racine.settings.showSystemMonitorWidget) || racine.overlayActif === "CONTROL"
        repeat: true
        onTriggered: sourceActions.connectSource("/usr/bin/codebyr-luma --stats")
    }

    // 1. Couche de fond statique (24 œuvres + 12 ambiances Luma, 0 % CPU).
    LumaBackdrop {
        anchors.fill: parent
        wallpaperSource: racine.settings.wallpaperSource || "PROCEDURAL_ART"
        artworkId: racine.settings.artworkId || "COPPER_DUSK"
        localImagePath: racine.settings.localWallpaperPath || ""
        motionWorld: racine.settings.motionWorld || "NONE"
        motionPerformance: "STILL_FRAME"
        weatherCondition: (racine.weather && racine.weather.condition) || "SUNNY"
        accentColor: racine.palette.accent
        brightness: racine.settings.wallpaperBrightness !== undefined ? racine.settings.wallpaperBrightness : 0.88
        vignette: racine.settings.wallpaperVignette !== undefined ? racine.settings.wallpaperVignette : 0.45
        autoDim: racine.settings.autoDimBrightWallpapers !== false
    }

    // 2. Accueil tactile LumaPhone Linux.
    LumaHomeView {
        anchors.fill: parent
        settings: racine.settings
        palette: racine.palette
        dockApps: racine.dockApps
        spaces: racine.spaces
        stats: racine.stats
        weather: racine.weather
        maintenant: racine.maintenant
        topInset: racine.topInset
        bottomInset: racine.bottomInset

        onLaunchApp: function (app) { racine.lancerApp(app); }
        onAppContextMenu: function (app) { racine.appMenuContext = app; }
        onLaunchSpace: function (espId) { racine.lancerEspace(espId); }
        onOpenAppDrawer: {
            sourceEtat.connectSource("/usr/bin/codebyr-luma --etat");
            racine.overlayActif = "APPS";
        }
        onOpenSpacesDrawer: {
            sourceEtat.connectSource("/usr/bin/codebyr-luma --etat");
            racine.overlayActif = "SPACES";
        }
        onOpenGallery: racine.overlayActif = "GALLERY"
        onOpenControlCenter: {
            sourceActions.connectSource("/usr/bin/codebyr-luma --stats");
            racine.overlayActif = "CONTROL";
        }
        onOpenStudio: racine.overlayActif = "STUDIO"
        onSwitchScenario: function (scId) { racine.appliquerPatch({ scenario: scId }); }
        onRefreshWeather: sourceActions.connectSource("/usr/bin/codebyr-luma --meteo")
    }

    // 3. Tiroir d'applications Luma.
    LumaAppDrawer {
        anchors.fill: parent
        visible: racine.overlayActif === "APPS"
        apps: racine.apps
        settings: racine.settings
        palette: racine.palette
        topInset: racine.topInset
        bottomInset: racine.bottomInset
        onLaunchApp: function (app) { racine.lancerApp(app); }
        onAppContextMenu: function (app) { racine.appMenuContext = app; }
        onCloseRequested: racine.overlayActif = "NONE"
    }

    // 3b. Tiroir intégré des Espaces Codebyr (0 ms, création + ouverture + fermeture).
    LumaSpacesOverlay {
        anchors.fill: parent
        visible: racine.overlayActif === "SPACES"
        settings: racine.settings
        palette: racine.palette
        spaces: racine.spaces
        topInset: racine.topInset
        bottomInset: racine.bottomInset
        onLaunchSpace: function (espId) { racine.lancerEspace(espId); }
        onCloseSpace: function (espId) { racine.fermerEspace(espId); }
        onCreateSpace: function (nom, col) { racine.creerEspace(nom, col); }
        onLaunchDesktopApp: function (deskId) { racine.lancerDesktopId(deskId); }
        onRunCommand: function (cmd) { racine.executerDetache(cmd); }
        onCloseRequested: racine.overlayActif = "NONE"
    }

    // 4. Centre de contrôle Luma + Bouclier Codebyr.
    LumaControlCenter {
        anchors.fill: parent
        visible: racine.overlayActif === "CONTROL"
        settings: racine.settings
        palette: racine.palette
        spaces: racine.spaces
        stats: racine.stats
        bottomInset: racine.bottomInset
        onAdjustVolume: function (act) { sourceActions.connectSource("/usr/bin/codebyr-luma --volume " + act); }
        onLaunchSpace: function (espId) { racine.lancerEspace(espId); }
        onRunCommand: function (cmd) { racine.executerDetache(cmd); }
        onToggleLanguage: {
            var next = racine.estFr ? "en" : "fr";
            racine.appliquerPatch({ language: next });
            sourceEtat.connectSource("/usr/bin/codebyr-luma --etat");
        }
        onOpenGallery: racine.overlayActif = "GALLERY"
        onOpenStudio: racine.overlayActif = "STUDIO"
        onCloseRequested: racine.overlayActif = "NONE"
    }

    // 5. Studio Luma (aperçu en direct).
    LumaStudioDrawer {
        anchors.fill: parent
        visible: racine.overlayActif === "STUDIO"
        settings: racine.settings
        palette: racine.palette
        bottomInset: racine.bottomInset
        onUpdateSettings: function (patch) { racine.appliquerPatch(patch); }
        onResetDefaults: sourceActions.connectSource("/usr/bin/codebyr-luma --reinitialiser")
        onCloseRequested: racine.overlayActif = "NONE"
    }

    // 6. Galerie 24 œuvres & Mode Veille / Chevet OLED.
    LumaGalleryOverlay {
        anchors.fill: parent
        visible: racine.overlayActif === "GALLERY"
        settings: racine.settings
        palette: racine.palette
        maintenant: racine.maintenant
        topInset: racine.topInset
        bottomInset: racine.bottomInset
        onApplyArtwork: function (artId) { racine.appliquerPatch({ wallpaperSource: "PROCEDURAL_ART", artworkId: artId }); }
        onCloseRequested: racine.overlayActif = "NONE"
    }

    // 7. Menu contextuel d'appui long sur une application (Ouvrir, Dock, Jetable).
    Rectangle {
        anchors.fill: parent
        visible: racine.appMenuContext !== null
        color: Qt.rgba(0, 0, 0, 0.56)

        MouseArea { anchors.fill: parent; onClicked: racine.appMenuContext = null }

        Rectangle {
            anchors.centerIn: parent
            width: Math.min(parent.width - 48, 320)
            height: colCtx.implicitHeight + 32
            radius: 20
            color: racine.palette.surface
            border.width: 1.5
            border.color: racine.palette.accent

            ColumnLayout {
                id: colCtx
                anchors.fill: parent
                anchors.margins: 16
                spacing: 10

                Text {
                    text: racine.appMenuContext ? racine.appMenuContext.name : ""
                    color: racine.palette.onSurface
                    font.pixelSize: 16
                    font.bold: true
                }

                Rectangle {
                    Layout.fillWidth: true; Layout.preferredHeight: 44; radius: 12
                    color: racine.palette.accent
                    Text { anchors.centerIn: parent; text: Catalog.tr(racine.estFr, "Ouvrir", "Open"); color: "#141210"; font.pixelSize: 13; font.bold: true }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            racine.lancerApp(racine.appMenuContext);
                            racine.appMenuContext = null;
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true; Layout.preferredHeight: 44; radius: 12
                    color: racine.palette.elevated
                    border.width: 1; border.color: racine.palette.border
                    Text {
                        anchors.centerIn: parent
                        text: {
                            var pinned = (racine.settings.pinnedDockIds || []);
                            var dans = racine.appMenuContext && pinned.indexOf(racine.appMenuContext.id) >= 0;
                            return dans
                                ? Catalog.tr(racine.estFr, "Retirer du dock", "Unpin from Dock")
                                : Catalog.tr(racine.estFr, "Épingler au dock", "Pin to Dock");
                        }
                        color: racine.palette.onSurface
                        font.pixelSize: 13
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            racine.epinglerApp(racine.appMenuContext);
                            racine.appMenuContext = null;
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true; Layout.preferredHeight: 44; radius: 12
                    color: racine.palette.elevated
                    border.width: 1; border.color: "#E25551"
                    Text { anchors.centerIn: parent; text: Catalog.tr(racine.estFr, "Ouvrir en Jetable", "Open in Disposable"); color: "#FFB4AB"; font.pixelSize: 13 }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            racine.lancerEspace("jetable");
                            racine.appMenuContext = null;
                        }
                    }
                }
            }
        }
    }
}
