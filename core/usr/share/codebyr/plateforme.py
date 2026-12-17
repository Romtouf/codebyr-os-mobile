# -*- coding: utf-8 -*-
"""Abstraction matérielle et plateforme (bureau x86-64 / mobile arm64, mainline / Halium).

Module partagé, chargé depuis /usr/share/codebyr (voir CODEBYR_LIB).

Le cœur de Codebyr ne code en dur aucun SoC (MediaTek, Snapdragon), aucun
pilote graphique (Mali, Adreno, Mesa) ni aucune pile (mainline, Halium).
Toutes les différences matérielles vivent dans /etc/codebyr/backend.json,
livré par le paquet de backend correspondant.

Absent sur un poste de bureau classique : le profil « mainline » bureau
s'applique par défaut, à l'identique du comportement historique. Présent mais
invalide ou hors limites : échec fermé (ValueError), jamais de repli permissif.
"""
import copy
import json
import os
import re

FICHIER_BACKEND = "/etc/codebyr/backend.json"

TYPES_BACKEND = ("mainline", "halium")
FACTEURS_FORME = ("bureau", "mobile")
GESTIONNAIRES_SESSION = ("gdm", "sddm", "greetd")
PROFILS_SECCOMP = ("mainline", "halium-gpu", "halium-sans-gpu")
MODEMS = ("aucun", "modemmanager", "ofono")
PILES_AUDIO = ("pipewire", "pipewire-pulseaudio-hybris")

# Expressions strictes autorisées pour les périphériques matériels d'un Espace.
# Aucun périphérique de stockage, caméra, audio ou mémoire noyau ne peut être
# introduit par un profil de backend.
MOTIFS_CHEMINS_GPU = (
    re.compile(r"^/dev/dri(?:/renderD[0-9]{1,3})?\Z"),
    re.compile(r"^/dev/mali[0-9]{1,2}\Z"),
    re.compile(r"^/dev/kgsl-3d[0-9]\Z"),
    re.compile(r"^/dev/ion\Z"),
    re.compile(r"^/dev/dma_heap(?:/[a-zA-Z0-9_.-]{1,64})?\Z"),
)
MOTIFS_CHEMINS_BINDER = (
    re.compile(r"^/dev/(?:hw|vnd)?binder\Z"),
    re.compile(r"^/dev/binderfs(?:/[a-zA-Z0-9_.-]{1,64})?\Z"),
)

FORME_NOM = re.compile(r"^[a-z][a-z0-9-]{0,31}\Z")
FORME_BUREAU = re.compile(r"^[A-Za-z0-9:_-]{1,64}\Z")
FORME_MOTIF_NOEUD = re.compile(r"^[a-zA-Z0-9_.*+?()|\[\]\\{},:-]{1,64}\Z")

DEFAUT = {
    "schema": 1,
    "nom": "mainline",
    "type": "mainline",
    "facteur_forme": "bureau",
    "bureau": "GNOME",
    "gestionnaire_session": "gdm",
    "gpu": {
        "famille": "dri",
        "montages": ["/dev/dri"],
        "acl": [
            {"dossier": "/dev/dri", "motif": "renderD[0-9]{1,3}"},
        ],
        "sondes": ["/dev/dri"],
        "gid": None,
    },
    "binder": {
        "actif": False,
        "montages": [],
        "acl": [],
        "sondes": [],
        "gid": None,
    },
    "reseau": {
        "paranoid_gid": None,
    },
    "seccomp": {
        "profil_gpu": "mainline",
        "profil_sans_gpu": "mainline",
    },
    "modem": "aucun",
    "audio": "pipewire",
}


def _chemin_autorise(chemin, motifs):
    if not isinstance(chemin, str) or ".." in chemin.split("/"):
        return False
    return any(m.match(chemin) for m in motifs)


def _dossier_acl_autorise(dossier, motifs):
    if dossier == "/dev":
        return True
    return _chemin_autorise(dossier, motifs)


def _gid_valide(valeur):
    if valeur is None:
        return True
    return isinstance(valeur, int) and not isinstance(valeur, bool) and 1 <= valeur <= 65533


def _valider_bloc_peripheriques(bloc, nom_bloc, motifs):
    if not isinstance(bloc, dict):
        raise ValueError("bloc %s invalide" % nom_bloc)
    for cle in ("montages", "sondes"):
        chemins = bloc.get(cle)
        if not isinstance(chemins, list) or not all(_chemin_autorise(c, motifs) for c in chemins):
            raise ValueError("chemins %s.%s refusés" % (nom_bloc, cle))
    acls = bloc.get("acl")
    if not isinstance(acls, list):
        raise ValueError("acl %s invalide" % nom_bloc)
    for entree in acls:
        if not isinstance(entree, dict):
            raise ValueError("entrée acl %s invalide" % nom_bloc)
        dossier = entree.get("dossier")
        motif = entree.get("motif")
        if not _dossier_acl_autorise(dossier, motifs):
            raise ValueError("dossier acl %s refusé : %r" % (nom_bloc, dossier))
        if not isinstance(motif, str) or "/" in motif or ".." in motif or not FORME_MOTIF_NOEUD.match(motif):
            raise ValueError("motif acl %s refusé : %r" % (nom_bloc, motif))
        try:
            re.compile(r"^(?:%s)\Z" % motif)
        except re.error as exc:
            raise ValueError("expression acl %s invalide : %s" % (nom_bloc, exc)) from exc
    if not _gid_valide(bloc.get("gid")):
        raise ValueError("gid %s invalide : %r" % (nom_bloc, bloc.get("gid")))


def valider(donnees):
    """Valide un profil de backend et renvoie une copie normalisée.

    Toute anomalie lève ValueError (échec fermé : jamais de repli silencieux
    sur un profil corrompu).
    """
    if not isinstance(donnees, dict):
        raise ValueError("profil backend illisible")
    if donnees.get("schema") != 1:
        raise ValueError("version de schéma backend non prise en charge")
    nom = donnees.get("nom")
    if not isinstance(nom, str) or not FORME_NOM.match(nom):
        raise ValueError("nom de backend invalide : %r" % (nom,))
    type_ = donnees.get("type")
    if type_ not in TYPES_BACKEND:
        raise ValueError("type de backend inconnu : %r" % (type_,))
    facteur = donnees.get("facteur_forme")
    if facteur not in FACTEURS_FORME:
        raise ValueError("facteur de forme inconnu : %r" % (facteur,))
    bureau = donnees.get("bureau")
    if not isinstance(bureau, str) or not FORME_BUREAU.match(bureau):
        raise ValueError("nom de bureau invalide : %r" % (bureau,))
    session = donnees.get("gestionnaire_session")
    if session not in GESTIONNAIRES_SESSION:
        raise ValueError("gestionnaire de session inconnu : %r" % (session,))
    modem = donnees.get("modem", "aucun")
    if modem not in MODEMS:
        raise ValueError("backend modem inconnu : %r" % (modem,))
    audio = donnees.get("audio", "pipewire")
    if audio not in PILES_AUDIO:
        raise ValueError("pile audio inconnue : %r" % (audio,))

    gpu = donnees.get("gpu")
    _valider_bloc_peripheriques(gpu, "gpu", MOTIFS_CHEMINS_GPU)
    if not isinstance(gpu.get("famille"), str) or not FORME_NOM.match(gpu["famille"]):
        raise ValueError("famille GPU invalide")

    binder = donnees.get("binder")
    _valider_bloc_peripheriques(binder, "binder", MOTIFS_CHEMINS_BINDER)
    if not isinstance(binder.get("actif"), bool):
        raise ValueError("binder.actif doit être booléen")
    if type_ == "mainline" and (binder["actif"] or binder["montages"] or binder["acl"]):
        raise ValueError("un backend mainline ne peut pas activer Binder")

    reseau = donnees.get("reseau")
    if not isinstance(reseau, dict) or not _gid_valide(reseau.get("paranoid_gid")):
        raise ValueError("bloc réseau backend invalide")
    if type_ == "mainline" and reseau.get("paranoid_gid") is not None:
        raise ValueError("un backend mainline n'utilise pas paranoid_gid")

    seccomp = donnees.get("seccomp")
    if not isinstance(seccomp, dict):
        raise ValueError("bloc seccomp backend invalide")
    p_gpu = seccomp.get("profil_gpu")
    p_sans = seccomp.get("profil_sans_gpu")
    if p_gpu not in PROFILS_SECCOMP or p_sans not in PROFILS_SECCOMP:
        raise ValueError("profil seccomp backend inconnu")
    if type_ == "mainline" and (p_gpu != "mainline" or p_sans != "mainline"):
        raise ValueError("un backend mainline doit utiliser le profil seccomp mainline")
    if type_ == "halium" and p_sans != "halium-sans-gpu":
        raise ValueError("un backend Halium sans GPU doit imposer halium-sans-gpu")

    return copy.deepcopy(donnees)


def charger(chemin=None):
    """Lit et valide le profil matériel actif ; défaut bureau mainline si absent."""
    cible = chemin or os.environ.get("CODEBYR_BACKEND") or FICHIER_BACKEND
    if not os.path.exists(cible):
        return copy.deepcopy(DEFAUT)
    with open(cible, encoding="utf-8") as f:
        donnees = json.load(f)
    return valider(donnees)


def est_mobile(profil=None):
    profil = charger() if profil is None else profil
    return profil["facteur_forme"] == "mobile"


def type_backend(profil=None):
    profil = charger() if profil is None else profil
    return profil["type"]


def nom_backend(profil=None):
    profil = charger() if profil is None else profil
    return profil["nom"]


def bureau_actif(profil=None):
    profil = charger() if profil is None else profil
    return profil["bureau"]


def gestionnaire_session(profil=None):
    profil = charger() if profil is None else profil
    return profil["gestionnaire_session"]


def montages_gpu(profil=None):
    """Chemins de périphériques à monter dans le bac à sable quand gpu=True.

    Inclut Binder uniquement sur un backend Halium actif, et jamais quand
    gpu=False (Banque, Coffre, Jetable).
    """
    profil = charger() if profil is None else profil
    chemins = list(profil["gpu"]["montages"])
    if profil["binder"]["actif"]:
        chemins += list(profil["binder"]["montages"])
    return chemins


def chemins_sonde_gpu(profil=None):
    """Chemins vérifiés par la sonde d'isolation (doivent tous être absents si gpu=False)."""
    profil = charger() if profil is None else profil
    vus = []
    for chemin in list(profil["gpu"]["sondes"]) + list(profil["binder"]["sondes"]):
        if chemin not in vus:
            vus.append(chemin)
    return vus


def regles_acl_gpu(profil=None):
    """Règles (dossier, motif) des nœuds graphiques/Binder pouvant recevoir une ACL."""
    profil = charger() if profil is None else profil
    entrees = list(profil["gpu"]["acl"])
    if profil["binder"]["actif"]:
        entrees += list(profil["binder"]["acl"])
    return [(e["dossier"], e["motif"]) for e in entrees]


def profil_seccomp(gpu=True, profil=None):
    """Nom du profil seccomp à passer à filtre_syscalls.py."""
    profil = charger() if profil is None else profil
    return profil["seccomp"]["profil_gpu"] if gpu else profil["seccomp"]["profil_sans_gpu"]


def groupes_supplementaires(carte=False, reseau=True, profil=None):
    """GID supplémentaires minimaux à transmettre à setpriv pour un Espace.

    Sur mainline et bureau : toujours vide (--clear-groups).
    Sur Halium :
      · reseau=True peut nécessiter aid_inet (CONFIG_ANDROID_PARANOID_NETWORK),
        jamais accordé aux Espaces hors-ligne (Coffre, pièce jointe) ;
      · carte=True peut nécessiter aid_graphics / binder, jamais accordé
        sans GPU (Banque, Coffre, Jetable).
    """
    profil = charger() if profil is None else profil
    gids = []
    if reseau and profil["reseau"].get("paranoid_gid") is not None:
        gids.append(profil["reseau"]["paranoid_gid"])
    if carte:
        if profil["gpu"].get("gid") is not None:
            gids.append(profil["gpu"]["gid"])
        if profil["binder"]["actif"] and profil["binder"].get("gid") is not None:
            gids.append(profil["binder"]["gid"])
    return tuple(sorted(set(gids)))
