# -*- coding: utf-8 -*-
"""Logique métier de Configuration Codebyr Mobile (100 % parité Desktop).

Couvre :
  · gestion des Espaces (création, suppression, compte séparé, Blindage,
    réseau libre / liste blanche / coupé, micro, GPU, Flatpak aarch64) ;
  · configuration Banque (liste vérifiée banques.py, domaine personnalisé,
    domaines bloqués) ;
  · instantanés locaux, export/import et sauvegarde chiffrée GPG (sauvegarde.py) ;
  · vérifications tactiles (verifier-isolation, verifier-poste, redémarrage) ;
  · ergonomie Android (gestes vs 3 boutons classiques, clavier AZERTY/QWERTY)
    et gestion des supports USB-C OTG / SD de confiance.
"""
import os
import re

import autotest
import bac_a_sable
import banques
import chemins
import compte_dedie
import comptes
import plateforme
import registre
import sauvegarde
import supports
from traduction import _

FORME_COULEUR = re.compile(r"^#[0-9A-Fa-f]{6}\Z")
MODES_RESEAU = ("libre", "liste-blanche", "coupe")
MODES_NAVIGATION = ("gestes", "boutons")
CLAVIERS = ("fr", "en")
PLASMAMOBILERC_UTILISATEUR = os.path.expanduser("~/.config/plasmamobilerc")


def lire_mode_navigation(chemin_rc=PLASMAMOBILERC_UTILISATEUR):
    """Lit le mode de navigation Android (« gestes » par défaut, ou « boutons »)."""
    try:
        with open(chemin_rc, encoding="utf-8") as f:
            for ligne in f:
                propre = ligne.strip()
                if propre.startswith("navigationPanelEnabled="):
                    val = propre.split("=", 1)[1].strip().lower()
                    return "boutons" if val == "true" else "gestes"
    except OSError:
        pass
    return "gestes"


def regler_mode_navigation(mode, chemin_rc=PLASMAMOBILERC_UTILISATEUR):
    """Bascule entre la barre de gestes Android et les 3 boutons classiques."""
    if mode not in MODES_NAVIGATION:
        raise ValueError("mode de navigation inconnu : %r" % (mode,))
    valeur = "true" if mode == "boutons" else "false"
    lignes = []
    if os.path.isfile(chemin_rc):
        with open(chemin_rc, encoding="utf-8") as f:
            lignes = f.read().splitlines()
    trouve = False
    dans_general = False
    sortie = []
    for ligne in lignes:
        strip = ligne.strip()
        if strip.startswith("[") and strip.endswith("]"):
            if dans_general and not trouve:
                sortie.append("navigationPanelEnabled=%s" % valeur)
                trouve = True
            dans_general = (strip == "[General]")
            sortie.append(ligne)
        elif dans_general and strip.startswith("navigationPanelEnabled="):
            sortie.append("navigationPanelEnabled=%s" % valeur)
            trouve = True
        else:
            sortie.append(ligne)
    if not trouve:
        if not dans_general:
            sortie.append("[General]")
        sortie.append("navigationPanelEnabled=%s" % valeur)
    os.makedirs(os.path.dirname(chemin_rc), exist_ok=True)
    with open(chemin_rc, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(sortie) + "\n")
    return mode


def domaines_banque():
    """Domaines actuellement autorisés dans l'Espace Banque."""
    esp = registre.espaces().get("banque") or {}
    res = esp.get("reseau") or {}
    return [d.removeprefix("*.") for d in (res.get("domaines") or [])
            if isinstance(d, str) and not d.startswith("*.")]


def ajouter_domaine_banque(saisi):
    """Ajoute un domaine (et ses sous-domaines) à la liste blanche de Banque."""
    dom = registre.normaliser_domaine(saisi)
    if not dom:
        return False, _("Adresse de site invalide (exemple : labanquepostale.fr).")
    esp = registre.espaces().get("banque") or {}
    res = dict(esp.get("reseau") or {"mode": "liste-blanche", "domaines": []})
    courants = list(res.get("domaines") or [])
    for motif in (dom, "*." + dom):
        if motif not in courants:
            courants.append(motif)
    res["mode"] = "liste-blanche"
    res["domaines"] = courants
    registre.modifier_espace("banque", {"reseau": res})
    return True, dom


def retirer_domaine_banque(domaine):
    dom = registre.normaliser_domaine(domaine)
    if not dom:
        return False
    esp = registre.espaces().get("banque") or {}
    res = dict(esp.get("reseau") or {"mode": "liste-blanche", "domaines": []})
    cibles = {dom, "*." + dom}
    courants = [d for d in (res.get("domaines") or []) if d not in cibles]
    res["mode"] = "liste-blanche"
    res["domaines"] = courants
    registre.modifier_espace("banque", {"reseau": res})
    return True


def domaines_bloques(esp_id="banque"):
    """Lit les derniers domaines refusés par codebyr-net-proxy pour un Espace."""
    if not comptes.espace_valide(esp_id):
        return []
    journal = os.path.join(chemins.DONNEES, esp_id, "domaines-refuses.txt")
    try:
        with open(journal, encoding="utf-8", errors="replace") as f:
            vus = []
            for ligne in f:
                dom = registre.normaliser_domaine(ligne.strip())
                if dom and dom not in vus:
                    vus.append(dom)
            return vus[-20:]
    except OSError:
        return []


def creer_espace_personnalise(nom, couleur):
    """Crée un Espace personnalisé sous compte séparé et Blindage par défaut."""
    nom = (nom or "").strip()
    if not nom or len(nom) > 32:
        return False, _("Le nom de l'Espace doit compter entre 1 et 32 caractères.")
    if not FORME_COULEUR.match(couleur or ""):
        return False, _("Couleur invalide (code hexadécimal #RRGGBB attendu).")
    esp_id = registre.identifiant_libre(nom)
    registre.ajouter_espace({
        "id": esp_id,
        "nom": nom,
        "couleur": couleur,
        "app": "org.kde.dolphin.desktop",
        "ephemere": False,
        "compte": "dedie",
        "blindage": "renforce",
        "plafonds": {"memoire": "50%", "taches": 2048},
    })
    return True, esp_id


def modifier_reglage_espace(esp_id, cle, valeur):
    """Modifie un réglage d'Espace validé (compte, blindage, audio, gpu, reseau)."""
    espaces = registre.espaces()
    if esp_id not in espaces:
        return False, _("Espace inconnu.")
    if cle == "compte":
        if compte_dedie.session_invitee():
            return False, _("Session invitée : réglage de compte séparé indisponible.")
        if valeur not in ("dedie", "bureau"):
            return False, _("Valeur de compte invalide.")
        registre.modifier_espace(esp_id, {"compte": valeur})
    elif cle == "blindage":
        if valeur not in ("renforce", "standard"):
            return False, _("Valeur de blindage invalide.")
        registre.modifier_espace(esp_id, {"blindage": valeur})
    elif cle in ("audio", "gpu"):
        registre.modifier_espace(esp_id, {cle: bool(valeur)})
    elif cle == "mode_reseau":
        if valeur not in MODES_RESEAU:
            return False, _("Mode réseau inconnu.")
        esp = espaces[esp_id]
        ancien = esp.get("reseau") if isinstance(esp.get("reseau"), dict) else {}
        nouveau = {"mode": valeur}
        if valeur == "liste-blanche":
            nouveau["domaines"] = list(ancien.get("domaines") or [])
        registre.modifier_espace(esp_id, {"reseau": nouveau})
    else:
        return False, _("Réglage inconnu.")
    return True, ""


def lister_instantanes(dossier=None):
    """Liste les instantanés locaux (.tar.gz) et sauvegardes chiffrées (.tar.gz.gpg)."""
    racine = dossier or chemins.SAUVEGARDES
    if not os.path.isdir(racine):
        return []
    trouves = []
    for nom in sorted(os.listdir(racine), reverse=True):
        complet = os.path.join(racine, nom)
        if not os.path.isfile(complet):
            continue
        if nom.endswith(sauvegarde.SUFFIXE):
            trouves.append({"nom": nom, "chemin": complet, "chiffre": True,
                            "espace": sauvegarde.espace_du_fichier(complet) or ""})
        elif nom.endswith(".tar.gz"):
            trouves.append({"nom": nom, "chemin": complet, "chiffre": False,
                            "espace": nom.split("-", 1)[0]})
    return trouves


def etat_complet():
    """Vue JSON complète consommée par Config.qml (sans ouvrir de terminal)."""
    try:
        profil = plateforme.charger()
        backend = {"nom": profil["nom"], "type": profil["type"], "valide": True}
    except (OSError, ValueError) as exc:
        backend = {"nom": "invalide", "type": "inconnu", "valide": False, "erreur": str(exc)}
    return {
        "espaces": registre.charger().get("espaces", []),
        "banques_proposees": [{"nom": n, "domaines": d} for n, d in banques.charger()],
        "domaines_banque": domaines_banque(),
        "domaines_bloques": domaines_bloques("banque"),
        "instantanes": lister_instantanes(),
        "supports_confiance": sorted(supports.lire_confiance()),
        "navigation": lire_mode_navigation(),
        "session_invitee": compte_dedie.session_invitee(),
        "backend": backend,
        "redemarrage_attendu": os.path.exists(autotest.REDEMARRAGE),
        "isolation": {
            "userns": bac_a_sable.user_ns_dispo(),
            "apparmor": bac_a_sable.apparmor_actif(),
        },
        "limite_flatpak": _(
            "Sous compte séparé, les applications Flatpak démarrent dans leur "
            "propre installation dédiée, mais le portail des documents (FUSE) "
            "reste volontairement bloqué par no-new-privs."
        ),
    }


def textes_ui():
    return {
        "titre": _("Configuration Codebyr"),
        "onglet_espaces": _("Espaces"),
        "onglet_banque": _("Banque"),
        "onglet_sauvegarde": _("Instantanés & Sauvegarde"),
        "onglet_verifier": _("Vérifier & Système"),
        "creer_espace": _("Créer un Espace personnalisé"),
        "ajouter_banque": _("Ajouter ma banque"),
        "sites_bloques": _("Sites bloqués dans Banque"),
        "creer_instantane": _("Créer un instantané"),
        "sauvegarde_chiffree": _("Sauvegarde chiffrée (USB-C / interne)"),
        "verifier_isolation": _("Lancer la vérification d'isolation"),
        "verifier_poste": _("Vérifier l'état du téléphone"),
        "mode_gestes": _("Gestes Android (recommandé)"),
        "mode_boutons": _("Barre à 3 boutons classiques"),
        "supports_usb": _("Supports USB-C OTG / SD de confiance"),
        "phrase_minimale": _("Phrase de passe chiffrée (12 caractères minimum)"),
    }
