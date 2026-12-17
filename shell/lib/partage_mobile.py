# -*- coding: utf-8 -*-
"""Partage Jetable, marquage d'origine et cloche USB-C OTG / carte SD sur mobile.

Réutilise intégralement provenance.py et supports.py (parité v1.22.0) en
étendant les racines amovibles aux points de montage mobiles (/mnt/sdcard,
/run/udisks2 en plus de /media et /run/media).
"""
import urllib.parse

import provenance
import supports

RACINES_MOBILES = supports.RACINES + ("/mnt", "/run/udisks2")


def nettoyer_cible(cible):
    """Normalise une URI file:// ou un lien reçu depuis le menu de partage mobile."""
    texte = (cible or "").strip()
    if texte.startswith("file://"):
        return urllib.parse.unquote(texte[7:])
    return texte


def est_url(cible):
    texte = (cible or "").strip().lower()
    return texte.startswith(("http://", "https://"))


def decider_ouverture(cible, espace_courant=None, fichier_confiance=None,
                      montages=None, dossier_uuid=supports.PAR_UUID,
                      racines=RACINES_MOBILES, origine_fn=None):
    """Décision pure d'ouverture : normal, jetable_lien, jetable_support ou jetable_provenance."""
    propre = nettoyer_cible(cible)
    if not propre:
        return {"action": "invalide", "cible": ""}
    if est_url(propre):
        return {"action": "jetable_lien", "cible": propre}

    support = supports.decrire(propre, montages=montages,
                               dossier_uuid=dossier_uuid, racines=racines)
    if support is not None:
        confiance = supports.lire_confiance(fichier_confiance)
        etat_sup = supports.etat(True, support.get("uuid"), confiance)
        if etat_sup == supports.INCONNU:
            return {
                "action": "jetable_support",
                "raison": "support_inconnu",
                "cible": propre,
                "uuid": support.get("uuid"),
                "point": support.get("point"),
            }

    lire_orig = origine_fn or provenance.origine
    orig = lire_orig(propre)
    if provenance.doit_isoler(orig, espace_courant):
        return {
            "action": "jetable_provenance",
            "raison": "origine_etrangere",
            "cible": propre,
            "origine": orig,
        }

    return {
        "action": "normal",
        "cible": propre,
        "origine": orig,
        "support_confiance": support is not None,
    }


def adopter_fichier(chemin, espace_courant):
    """Validation tactile explicite « Ce fichier m'appartient »."""
    if not provenance.identifiant_valide(espace_courant):
        return False
    return provenance.adopter(nettoyer_cible(chemin), espace_courant)


def gerer_confiance_support(chemin, accorder=True, fichier_confiance=None,
                            montages=None, dossier_uuid=supports.PAR_UUID,
                            racines=RACINES_MOBILES):
    """Ajoute ou retire un support USB-C OTG / carte SD (par UUID) de la liste de confiance."""
    support = supports.decrire(nettoyer_cible(chemin), montages=montages,
                               dossier_uuid=dossier_uuid, racines=racines)
    if not support or not support.get("uuid"):
        return False, None
    uuid = support["uuid"]
    if accorder:
        return supports.faire_confiance(uuid, fichier_confiance), uuid
    return supports.retirer_confiance(uuid, fichier_confiance), uuid
