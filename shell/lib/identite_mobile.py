# -*- coding: utf-8 -*-
"""Identification infalsifiable de l'Espace d'une fenêtre sur Codebyr OS Mobile.

Règle absolue (anti-usurpation) :
  1. Le niveau principal repose uniquement sur l'UID réel du processus lu dans
     /proc/<pid>/status (le PID venant du compositeur KWin Wayland via
     SO_PEERCRED, jamais du titre ni d'une métadonnée de l'application).
     Si le nom de compte est « cbyr-<uid_bureau>-<esp_id> » (comptes.decomposer),
     l'identité est garantie par le noyau (verifie="uid").
  2. Pour le mode invité ou un Espace sans compte dédié, repli strict sur la
     filiation noyau (chaîne PPid dans /proc/<pid>/status) comparée aux
     marqueurs posés par l'hôte (pid-<n> + birth-<n>) dans $XDG_RUNTIME_DIR/codebyr.
  3. Jamais de lecture de /proc/<pid>/environ, du titre de fenêtre ni de
     app_id/WM_CLASS : tout cela est contrôlé par l'application isolée.
"""
import os
import re

import comptes
import registre

FORME_COULEUR = re.compile(r"^#[0-9A-Fa-f]{6}\Z")
COULEUR_REPLI = "#6E7681"
PROFONDEUR_MAX = 64


def couleur_sure(valeur):
    """Garantit un code hexadécimal #RRGGBB (aucune injection QML/CSS)."""
    if isinstance(valeur, str) and FORME_COULEUR.match(valeur):
        return valeur
    return COULEUR_REPLI


def lire_status_proc(pid, proc_racine="/proc"):
    """Lit (uid_reel, ppid) depuis /proc/<pid>/status, ou (None, None)."""
    if not isinstance(pid, int) or isinstance(pid, bool) or pid <= 0:
        return None, None
    chemin = os.path.join(proc_racine, str(pid), "status")
    uid_reel, ppid = None, None
    try:
        with open(chemin, encoding="utf-8", errors="replace") as f:
            for ligne in f:
                if ligne.startswith("Uid:"):
                    champs = ligne.split()
                    if len(champs) >= 2:
                        uid_reel = int(champs[1])
                elif ligne.startswith("PPid:"):
                    champs = ligne.split()
                    if len(champs) >= 2:
                        ppid = int(champs[1])
                if uid_reel is not None and ppid is not None:
                    break
    except (OSError, ValueError):
        return None, None
    return uid_reel, ppid


def lire_naissance_proc(pid, proc_racine="/proc"):
    """Date de naissance noyau (champ 22 de /proc/<pid>/stat), anti-réutilisation de PID."""
    if not isinstance(pid, int) or isinstance(pid, bool) or pid <= 0:
        return ""
    chemin = os.path.join(proc_racine, str(pid), "stat")
    try:
        with open(chemin, encoding="utf-8", errors="replace") as f:
            brut = f.read()
        apres = brut.rsplit(")", 1)[1].split()
        # Champ 22 de stat = index 19 après « (comm) ».
        return apres[19] if len(apres) > 19 else ""
    except (OSError, IndexError):
        return ""


def _nom_compte_pour_uid(uid):
    try:
        import pwd
        return pwd.getpwuid(uid).pw_name
    except (ImportError, KeyError):
        return None


def _identite_hote():
    return {
        "est_espace": False,
        "id": "",
        "nom": "",
        "couleur": "",
        "verifie": "hote",
        "blinde": False,
        "hors_ligne": False,
        "liste_blanche": False,
        "ephemere": False,
        "audio": True,
        "gpu": True,
    }


def _fiche_espace(esp_id, espaces_map, source_verif):
    esp = (espaces_map or {}).get(esp_id)
    if not isinstance(esp, dict):
        # Compte d'Espace valide au niveau noyau mais absent du registre :
        # on ne le traite JAMAIS comme une fenêtre hôte de confiance.
        return {
            "est_espace": True,
            "id": esp_id,
            "nom": esp_id,
            "couleur": COULEUR_REPLI,
            "verifie": source_verif,
            "blinde": True,
            "hors_ligne": False,
            "liste_blanche": False,
            "ephemere": False,
            "audio": False,
            "gpu": False,
        }
    reseau = esp.get("reseau") if isinstance(esp.get("reseau"), dict) else {}
    mode_reseau = reseau.get("mode", "libre")
    return {
        "est_espace": True,
        "id": esp_id,
        "nom": str(esp.get("nom") or esp_id),
        "couleur": couleur_sure(esp.get("couleur")),
        "verifie": source_verif,
        "blinde": esp.get("blindage") == "renforce",
        "hors_ligne": mode_reseau in ("coupe", "hors-ligne"),
        "liste_blanche": mode_reseau == "liste-blanche",
        "ephemere": bool(esp.get("ephemere")),
        "audio": esp.get("audio", True) is not False,
        "gpu": esp.get("gpu", True) is not False,
    }


def _resoudre_par_filiation(pid, rundir, proc_racine="/proc"):
    """Repli filiation noyau (mode invité ou Espace sans compte séparé).

    Remonte PPid et exige la concordance exacte avec pid-<n> et birth-<n>
    écrits par l'hôte dans $XDG_RUNTIME_DIR/codebyr.
    """
    if not rundir or not os.path.isdir(rundir):
        return None
    courant = pid
    vus = set()
    for _ in range(PROFONDEUR_MAX):
        if not courant or courant <= 1 or courant in vus:
            break
        vus.add(courant)
        marqueur = os.path.join(rundir, "pid-%d" % courant)
        naissance_fichier = os.path.join(rundir, "birth-%d" % courant)
        if os.path.isfile(marqueur) and os.path.isfile(naissance_fichier):
            try:
                with open(naissance_fichier, encoding="ascii") as f:
                    attendu = f.read().strip()
                reel = lire_naissance_proc(courant, proc_racine)
                if attendu and reel == attendu:
                    with open(marqueur, encoding="utf-8") as f:
                        esp_id = f.read().strip()
                    if comptes.espace_valide(esp_id):
                        return esp_id
            except OSError:
                pass
        _uid, ppid = lire_status_proc(courant, proc_racine)
        courant = ppid
    return None


def resoudre_pid(pid, uid_bureau=None, espaces_map=None, rundir=None,
                 proc_racine="/proc", lecteur_status=None, lecteur_compte=None):
    """Résout l'identité vérifiée de l'Espace portant le processus `pid`.

    Toutes les entrées externes peuvent être injectées pour des tests purs.
    """
    if not isinstance(pid, int) or isinstance(pid, bool) or pid <= 0:
        return _identite_hote()

    if uid_bureau is None and hasattr(os, "getuid"):
        uid_bureau = os.getuid()
    if espaces_map is None:
        espaces_map = registre.espaces()

    lire_stat = lecteur_status or (lambda p: lire_status_proc(p, proc_racine))
    lire_nom = lecteur_compte or _nom_compte_pour_uid

    uid_proc, _ppid = lire_stat(pid)
    if uid_proc is None:
        return _identite_hote()

    # 1) Niveau principal : identité Unix garantie par le noyau.
    nom_compte = lire_nom(uid_proc)
    decompose = comptes.decomposer(nom_compte) if nom_compte else None
    if decompose is not None:
        uid_proprietaire, esp_id = decompose
        if uid_bureau is None or uid_proprietaire == uid_bureau:
            return _fiche_espace(esp_id, espaces_map, "uid")
        # Compte d'Espace d'un autre utilisateur : jamais classé « hôte ».
        return _fiche_espace(esp_id, {}, "uid-autre")

    # 2) Repli filiation (mode invité ou Espace configuré sans compte séparé).
    if uid_bureau is not None and uid_proc == uid_bureau:
        if rundir is None:
            base = os.environ.get("XDG_RUNTIME_DIR") or ("/run/user/%d" % uid_bureau)
            rundir = os.path.join(base, "codebyr")
        esp_id = _resoudre_par_filiation(pid, rundir, proc_racine)
        if esp_id:
            return _fiche_espace(esp_id, espaces_map, "filiation")

    return _identite_hote()


def appelant_autorise(uid_appelant, uid_bureau, lecteur_compte=None):
    """Seule la session hôte peut interroger ou notifier le démon d'identité.

    Un compte d'Espace ne peut ni falsifier l'Espace actif ni sonder les autres.
    """
    if not isinstance(uid_appelant, int) or isinstance(uid_appelant, bool):
        return False
    lire_nom = lecteur_compte or _nom_compte_pour_uid
    nom = lire_nom(uid_appelant)
    if nom and comptes.est_compte_d_espace(nom):
        return False
    return uid_appelant == uid_bureau
