# -*- coding: utf-8 -*-
"""Assistant de sécurité 100 % local pour Codebyr OS Mobile.

Hors ligne par construction, zéro donnée sortante : répond en clair aux
situations du quotidien sur smartphone et rapporte l'état RÉEL du bouclier.
"""
import glob
import os

import autotest
import plateforme
import registre
from traduction import _, n_


def _domaines_banque():
    for esp in registre.charger().get("espaces", []):
        res = esp.get("reseau") or {}
        if res.get("mode") == "liste-blanche":
            return [d.removeprefix("*.") for d in (res.get("domaines") or [])
                    if isinstance(d, str) and not d.startswith("*.")]
    return []


def _espaces_ouverts():
    base = os.environ.get("XDG_RUNTIME_DIR") or (
        "/run/user/%d" % os.getuid() if hasattr(os, "getuid") else ""
    )
    rundir = os.path.join(base, "codebyr")
    ids = set()
    for chemin in glob.glob(os.path.join(rundir, "pid-*")):
        try:
            with open(chemin, encoding="utf-8") as f:
                val = f.read().strip()
                if val:
                    ids.add(val)
        except OSError:
            pass
    return sorted(ids)


def questions_reponses():
    """Base de connaissances 100 % locale, adaptée à l'ergonomie smartphone."""
    return [
        {
            "categorie": "comprendre",
            "question": _("Qu'est-ce qu'un Espace sur Codebyr OS Mobile ?"),
            "reponse": _(
                "Un Espace est un compartiment isolé sous son propre compte Unix "
                "et son propre bac à sable. La barre colorée permanente tout en "
                "haut de l'écran et les cartes colorées du multitâche vous "
                "indiquent toujours, sans falsification possible, dans quel "
                "Espace vous vous trouvez."
            ),
        },
        {
            "categorie": "comprendre",
            "question": _("Pourquoi certains sites sont bloqués dans l'Espace Banque ?"),
            "reponse": _(
                "Le navigateur de l'Espace Banque n'autorise que les domaines "
                "bancaires que vous avez déclarés. Tout autre lien — y compris "
                "un piège reçu par SMS ou courriel — est bloqué hors du "
                "navigateur par le filtre réseau."
            ),
        },
        {
            "categorie": "comprendre",
            "question": _("À quoi sert l'Espace Jetable sur téléphone ?"),
            "reponse": _(
                "Il s'efface intégralement dès sa fermeture. Utilisez « Ouvrir "
                "en Jetable » depuis le menu de partage ou le volet rapide pour "
                "tout lien ou fichier douteux ; les pièces jointes et documents "
                "issus d'une clé USB-C OTG ou carte SD inconnue s'y ouvrent "
                "automatiquement sans réseau."
            ),
        },
        {
            "categorie": "comprendre",
            "question": _("Est-ce que Codebyr OS Mobile me rend invulnérable ?"),
            "reponse": _(
                "Non. Les Espaces réduisent fortement l'impact d'un piège grâce "
                "au noyau Linux (comptes séparés, bubblewrap, seccomp, Landlock), "
                "mais ne sont pas des machines virtuelles matérielles : une "
                "faille grave du noyau reste hors de portée. Vérifiez toujours "
                "l'adresse des sites et méfiez-vous des pièces jointes."
            ),
        },
        {
            "categorie": "reagir",
            "question": _("Un écran rouge dit « site suspect » — que faire ?"),
            "reponse": _(
                "C'est le bouclier anti-hameçonnage de Codebyr OS. Le site imite "
                "votre banque (y compris par lettres similaires d'un autre "
                "alphabet). Ne saisissez jamais vos codes et fermez l'onglet. "
                "Utilisez toujours l'Espace Banque pour vos opérations."
            ),
        },
        {
            "categorie": "reagir",
            "question": _("Un fichier d'un autre Espace ou d'une clé USB-C s'ouvre en Jetable — pourquoi ?"),
            "reponse": _(
                "Codebyr garde l'origine de chaque fichier et place sous cloche "
                "tout support USB-C OTG ou carte SD inconnu. Après examen sans "
                "risque, utilisez « Ce fichier m'appartient » ou « Faire "
                "confiance à ce support » si vous en êtes sûr."
            ),
        },
        {
            "categorie": "reagir",
            "question": _("Je pense avoir été piégé dans un Espace — que faire ?"),
            "reponse": _(
                "Le problème reste confiné à cet Espace. 1) Glissez sa carte vers "
                "le haut dans le multitâche ou fermez-le depuis le Sceau. "
                "2) Ouvrez Configuration Codebyr → Instantanés & Sauvegarde pour "
                "revenir à un instantané antérieur ou purger cet Espace."
            ),
        },
        {
            "categorie": "reagir",
            "question": _("Je prête mon téléphone — comment protéger mes données ?"),
            "reponse": _(
                "Abaissez le volet supérieur et touchez « Mode invité » (ou "
                "choisissez Invité sur l'écran de verrouillage). La personne "
                "dispose d'une session vierge sans mot de passe ; vos fichiers "
                "restent privés (0700) et sa session est effacée au retour."
            ),
        },
    ]


def rechercher(requete):
    """Recherche locale par mots-clés (insensible à la casse, zéro réseau)."""
    termes = [t for t in (requete or "").lower().split() if t]
    entrees = questions_reponses()
    if not termes:
        return entrees
    return [e for e in entrees
            if all(t in (e["question"] + " " + e["reponse"]).lower() for t in termes)]


def etat_en_ce_moment():
    """Synthèse réelle de l'état de sécurité du téléphone."""
    doms = _domaines_banque()
    ouverts = _espaces_ouverts()
    try:
        profil = plateforme.charger()
        nom_backend = "%s (%s)" % (profil["nom"], profil["type"])
    except (OSError, ValueError):
        nom_backend = _("invalide")
    if doms:
        bouclier = n_(
            "Actif : surveille 1 domaine bancaire dans vos Espaces de navigation.",
            "Actif : surveille {n} domaines bancaires dans vos Espaces de navigation.",
            len(doms),
        ).format(n=len(doms))
        banque = _("Restreint à : {sites}.").format(sites=", ".join(doms))
    else:
        bouclier = _("En attente : déclarez votre banque dans Configuration Codebyr.")
        banque = _("Fermé par sécurité tant qu'aucune banque n'est déclarée.")
    return {
        "bouclier": bouclier,
        "banque": banque,
        "espaces_ouverts": ouverts,
        "backend": nom_backend,
        "redemarrage": os.path.exists(autotest.REDEMARRAGE),
    }


def textes_ui():
    return {
        "titre": _("Assistant de sécurité"),
        "intro": _("100 % local et hors ligne : aucune donnée ne quitte votre téléphone."),
        "recherche": _("Rechercher une question sécurité…"),
        "en_ce_moment": _("En ce moment"),
        "comprendre": _("Comprendre Codebyr OS Mobile"),
        "reagir": _("Réagir au quotidien"),
    }
