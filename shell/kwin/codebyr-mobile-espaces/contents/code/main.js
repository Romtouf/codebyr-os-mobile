// Codebyr OS Mobile — script KWin Wayland (anti-usurpation et zone réservée).
//
// RÈGLES DE SÉCURITÉ :
//  1. L'identité d'une fenêtre vient EXCLUSIVEMENT de `win.pid` (garanti par
//     le compositeur Wayland via SO_PEERCRED), résolu en UID noyau par le
//     service hôte `io.codebyr.MobileIdentite`. Ni `caption`, ni `resourceName`,
//     ni `resourceClass` ne sont utilisés pour déterminer l'Espace.
//  2. Aucune fenêtre appartenant à un Espace isolé ne peut passer en plein
//     écran (`fullScreen`) et recouvrir la barre système permanente Codebyr :
//     KWin ramène aussitôt `win.fullScreen = false`.

const SERVICE = "io.codebyr.MobileIdentite";
const OBJET = "/io/codebyr/MobileIdentite";
const INTERFACE = "io.codebyr.MobileIdentite";

const fenetresEspace = {};

function idFenetre(win) {
    if (!win) {
        return "";
    }
    return String(win.internalId || win.windowId || win.pid || "");
}

function appliquerGardePleinEcran(win, estEspace) {
    if (!win || !estEspace) {
        return;
    }
    if (win.fullScreen) {
        win.fullScreen = false;
    }
}

function inspecterFenetre(win, active) {
    if (!win) {
        return;
    }
    const pid = Number(win.pid || 0);
    const fid = idFenetre(win);
    if (pid <= 0) {
        if (active) {
            callDBus(SERVICE, OBJET, INTERFACE, "SignalerFenetreActive", 0, "");
        }
        return;
    }
    const methode = active ? "SignalerFenetreActive" : "IdentifierFenetre";
    const callback = function (etatJson) {
        try {
            const etat = JSON.parse(etatJson || "{}");
            const estEspace = Boolean(etat.est_espace);
            if (fid) {
                fenetresEspace[fid] = estEspace;
            }
            appliquerGardePleinEcran(win, estEspace);
        } catch (_e) {
            // En cas de réponse illisible, ne jamais relâcher un verrou actif.
        }
    };
    if (active) {
        callDBus(SERVICE, OBJET, INTERFACE, methode, pid, fid, callback);
    } else {
        callDBus(SERVICE, OBJET, INTERFACE, methode, pid, callback);
    }
}

function attacherFenetre(win) {
    if (!win) {
        return;
    }
    const fid = idFenetre(win);
    inspecterFenetre(win, win === workspace.activeWindow);
    if (win.fullScreenChanged) {
        win.fullScreenChanged.connect(function () {
            if (fenetresEspace[fid]) {
                appliquerGardePleinEcran(win, true);
            }
        });
    }
}

workspace.windowAdded.connect(attacherFenetre);

workspace.windowActivated.connect(function (win) {
    if (!win) {
        callDBus(SERVICE, OBJET, INTERFACE, "SignalerFenetreActive", 0, "");
        return;
    }
    inspecterFenetre(win, true);
});

workspace.windowRemoved.connect(function (win) {
    const fid = idFenetre(win);
    if (fid) {
        delete fenetresEspace[fid];
        callDBus(SERVICE, OBJET, INTERFACE, "FenetreFermee", fid);
    }
});

const dejaOuvertes = workspace.windowList ? workspace.windowList() : [];
for (let i = 0; i < dejaOuvertes.length; i++) {
    attacherFenetre(dejaOuvertes[i]);
}
