// Codebyr OS Mobile — script d'initialisation Plasma Mobile (ergonomie Android).
// Installé dans /usr/share/plasma/shells/org.kde.plasma.mobileshell/contents/updates/
// Applique le fond d'écran vertical Codebyr, règle Folio façon Android et insère
// le bandeau d'Espace dans le panneau haut.

const FOND_CODEBYR = "/usr/share/backgrounds/codebyr/codebyr-mobile-sombre.svg";

const bureaux = desktops();
for (let i = 0; i < bureaux.length; i++) {
    const bureau = bureaux[i];
    bureau.wallpaperPlugin = "org.kde.image";
    bureau.currentConfigGroup = ["Wallpaper", "org.kde.image", "General"];
    bureau.writeConfig("Image", FOND_CODEBYR);
    bureau.writeConfig("FillMode", 2);

    bureau.currentConfigGroup = ["General"];
    bureau.writeConfig("showFavoritesBarBackground", true);
    bureau.writeConfig("showFavoritesAppLabels", false);
    bureau.writeConfig("showPagesAppLabels", true);
    bureau.writeConfig("showWallpaperBlur", true);
}

const panneaux = panels();
for (let i = 0; i < panneaux.length; i++) {
    const panneau = panneaux[i];
    if (panneau.location !== "top") {
        continue;
    }
    const existants = panneau.widgetIds;
    let present = false;
    for (let j = 0; j < existants.length; j++) {
        const w = panneau.widgetById(existants[j]);
        if (w && w.type === "org.codebyr.mobile.bandeau") {
            present = true;
            break;
        }
    }
    if (!present) {
        panneau.addWidget("org.codebyr.mobile.bandeau");
    }
}
