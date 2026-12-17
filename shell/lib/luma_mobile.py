# -*- coding: utf-8 -*-
"""Codebyr OS Mobile — moteur Linux natif du lanceur Luma (portage LumaPhone).

Fournit au lanceur QML Plasma Mobile (org.codebyr.mobile.homescreen.luma) :
  - la persistance des réglages Luma (~/.config/codebyr/luma.json) ;
  - la découverte réelle des applications .desktop Linux et Flatpak arm64 ;
  - la résolution d'icônes (hicolor / breeze-dark / breeze / pixmaps) ;
  - le lancement détaché d'applications ou d'Espaces Codebyr isolés ;
  - les métriques système réelles (/proc/meminfo, disque, IP, Wi-Fi, CPU, volume) ;
  - la météo Open-Meteo strictement opt-in (zéro appel réseau non sollicité).
"""
import configparser
import json
import os
import re
import shlex
import shutil
import socket
import subprocess
import time
import urllib.parse
import urllib.request

from identite_mobile import couleur_sure
import registre


DOSSIER_CONFIG_DEFAUT = os.path.join(
    os.environ.get("XDG_CONFIG_HOME") or os.path.expanduser("~/.config"),
    "codebyr",
)
FICHIER_REGLAGES_DEFAUT = os.path.join(DOSSIER_CONFIG_DEFAUT, "luma.json")
FICHIER_METEO_CACHE = os.path.join(DOSSIER_CONFIG_DEFAUT, "luma-meteo.json")

DOSSIERS_APPLICATIONS = (
    os.path.expanduser("~/.local/share/applications"),
    "/var/lib/flatpak/exports/share/applications",
    "/usr/local/share/applications",
    "/usr/share/applications",
)

DOSSIERS_ICONES = (
    os.path.expanduser("~/.local/share/icons"),
    "/usr/share/icons/hicolor/scalable/apps",
    "/usr/share/icons/breeze-dark/apps/48",
    "/usr/share/icons/breeze-dark/apps/32",
    "/usr/share/icons/breeze-dark/apps/22",
    "/usr/share/icons/breeze/apps/48",
    "/usr/share/icons/breeze/apps/32",
    "/usr/share/icons/breeze/apps/22",
    "/usr/share/icons/hicolor/256x256/apps",
    "/usr/share/icons/hicolor/128x128/apps",
    "/usr/share/icons/hicolor/64x64/apps",
    "/usr/share/icons/hicolor/48x48/apps",
    "/usr/share/pixmaps",
)

DOCK_DEFAUT = [
    "org.kde.plasma.dialer.desktop",
    "org.kde.spacebar.desktop",
    "firefox-esr.desktop",
    "io.codebyr.MobileSceau.desktop",
    "org.kde.dolphin.desktop",
    "io.codebyr.MobileConfig.desktop",
]

REGLAGES_DEFAUT = {
    "language": "fr",
    "scenario": "PURE_DOCK",
    "motionWorld": "NONE",
    "motionPerformance": "STILL_FRAME",
    "themeId": "EDITORIAL_COPPER",
    "customAccentHex": "",
    "wallpaperSource": "PROCEDURAL_ART",
    "artworkId": "COPPER_DUSK",
    "localWallpaperPath": "",
    "wallpaperBrightness": 0.88,
    "wallpaperVignette": 0.45,
    "autoDimBrightWallpapers": True,
    "dailyArtworkRotation": False,
    "paintingAtelier": {
        "enabledOnHome": False,
        "frameMaterial": "NATURAL_OAK",
        "matStyle": "MUSEUM_MOUNT",
        "matTexture": "COTTON_PAPER",
        "lightDirection": "UPPER_LEFT",
        "showBrassPlaque": True,
        "plaqueText": "",
    },
    "dock": {
        "position": "BOTTOM",
        "surface": "FLOWING_GLASS",
        "shape": "ROUNDED",
        "iconCollection": "ORIGINAL",
        "iconPlate": "ORIGINAL",
        "iconShape": "ROUNDED_SQUARE",
        "focusEffect": "SCALE_LIFT",
        "iconScale": 1.0,
        "showLabels": True,
        "showTwoRows": False,
    },
    "clock": {
        "style": "EDITORIAL_SERIF",
        "use24Hour": True,
        "showSeconds": False,
        "showDate": True,
        "showGreeting": True,
        "secondaryTimeZoneOffset": -5,
        "secondaryCityLabel": "New York",
    },
    "screensaverStyle": "PAINTING_GALLERY",
    "showWeatherWidget": True,
    "showSystemMonitorWidget": False,
    "showQuickNoteWidget": False,
    "quickNoteText": "",
    "weatherEnabled": False,
    "weatherCity": "",
    "weatherLat": 48.8566,
    "weatherLon": 2.3522,
    "weatherUseFahrenheit": False,
    "pinnedDockIds": list(DOCK_DEFAUT),
    "hiddenIds": [],
    "customLabels": {},
    "recentIds": [],
    "folders": [],
}

_CHAMPS_EXEC_DESKTOP = re.compile(r"%[fFuUdDnNickvm]")


def _fusionner_dict(base, surcharge):
    """Fusionne récursivement un dictionnaire de réglages utilisateur sur les défauts."""
    res = {}
    for k, v in base.items():
        if isinstance(v, dict):
            res[k] = _fusionner_dict(v, surcharge.get(k, {}) if isinstance(surcharge, dict) else {})
        elif isinstance(v, list):
            if isinstance(surcharge, dict) and isinstance(surcharge.get(k), list):
                res[k] = list(surcharge[k])
            else:
                res[k] = list(v)
        else:
            if isinstance(surcharge, dict) and k in surcharge and surcharge[k] is not None:
                res[k] = surcharge[k]
            else:
                res[k] = v
    return res


def charger_reglages(chemin=None):
    """Charge les réglages Luma depuis le disque en complétant avec les valeurs par défaut."""
    cible = chemin or FICHIER_REGLAGES_DEFAUT
    brut = {}
    if os.path.isfile(cible):
        try:
            with open(cible, encoding="utf-8") as f:
                data = json.load(f)
            if isinstance(data, dict):
                brut = data
        except (OSError, ValueError):
            brut = {}
    reglages = _fusionner_dict(REGLAGES_DEFAUT, brut)
    # Les fonds Luma restent strictement statiques (zéro boucle d'animation CPU).
    reglages["motionPerformance"] = "STILL_FRAME"
    # Détection initiale de la langue si le fichier n'existe pas encore.
    if not brut:
        lang = (os.environ.get("LANG") or os.environ.get("LC_ALL") or "fr").lower()
        if lang.startswith("en"):
            reglages["language"] = "en"
    return reglages


def enregistrer_reglages(reglages, chemin=None):
    """Enregistre les réglages Luma de manière atomique (droits 0600)."""
    cible = chemin or FICHIER_REGLAGES_DEFAUT
    propre = _fusionner_dict(REGLAGES_DEFAUT, reglages if isinstance(reglages, dict) else {})
    dossier = os.path.dirname(cible)
    os.makedirs(dossier, exist_ok=True)
    tmp = cible + ".tmp"
    fd = os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    with os.fdopen(fd, "w", encoding="utf-8") as f:
        json.dump(propre, f, ensure_ascii=False, indent=2)
        f.write("\n")
    os.replace(tmp, cible)
    return propre


def appliquer_patch_reglages(patch, chemin=None):
    """Applique un patch JSON partiel (clé ou section imbriquée) et persiste."""
    courant = charger_reglages(chemin)
    if not isinstance(patch, dict):
        return courant
    mis_a_jour = _fusionner_dict(courant, patch)
    return enregistrer_reglages(mis_a_jour, chemin)


def _resoudre_icone(nom_icone, dossiers=None):
    """Résout un nom d'icône FreeDesktop en chemin absolu SVG/PNG si trouvé."""
    if not nom_icone:
        return ""
    if os.path.isabs(nom_icone) and os.path.isfile(nom_icone):
        return nom_icone
    racines = dossiers if dossiers is not None else DOSSIERS_ICONES
    exts = ("", ".svg", ".png")
    for dossier in racines:
        if not os.path.isdir(dossier):
            continue
        for ext in exts:
            cand = os.path.join(dossier, nom_icone + ext)
            if os.path.isfile(cand):
                return cand
    return ""


def _classer_categorie(app_id, categories_raw):
    """Classe une application Linux dans une catégorie LumaPhone."""
    if app_id.startswith("io.codebyr."):
        return "ESPACES"
    cats = {c.strip().lower() for c in (categories_raw or "").split(";") if c.strip()}
    if cats & {"game"}:
        return "GAMES"
    if cats & {"audiovideo", "video", "tv"}:
        return "VIDEO"
    if cats & {"audio", "music"}:
        return "MUSIC"
    if cats & {"settings", "system", "security"}:
        return "SYSTEM"
    return "TOOLS"


def _nettoyer_exec(exec_brut):
    """Retire les codes de champ FreeDesktop (%u, %F, etc.) d'une ligne Exec."""
    if not exec_brut:
        return []
    sans_codes = _CHAMPS_EXEC_DESKTOP.sub("", exec_brut).strip()
    try:
        return shlex.split(sans_codes)
    except ValueError:
        return sans_codes.split()


def decouvrir_applications(dossiers=None, langue="fr", dossiers_icones=None):
    """Découvre toutes les applications .desktop installées sur le système Linux."""
    racines = dossiers if dossiers is not None else DOSSIERS_APPLICATIONS
    trouvees = {}
    est_fr = str(langue or "fr").lower().startswith("fr")

    for dossier in racines:
        if not os.path.isdir(dossier):
            continue
        try:
            noms = sorted(os.listdir(dossier))
        except OSError:
            continue
        for nom in noms:
            if not nom.endswith(".desktop") or nom in trouvees:
                continue
            chemin = os.path.join(dossier, nom)
            if not os.path.isfile(chemin):
                continue
            parser = configparser.RawConfigParser(interpolation=None)
            try:
                parser.read(chemin, encoding="utf-8")
            except (OSError, configparser.Error):
                continue
            if not parser.has_section("Desktop Entry"):
                continue
            entree = parser["Desktop Entry"]
            if entree.get("Type", "").strip() != "Application":
                continue
            if entree.get("NoDisplay", "").strip().lower() == "true":
                continue
            if entree.get("Hidden", "").strip().lower() == "true":
                continue
            exec_cmd = entree.get("Exec", "").strip()
            if not exec_cmd:
                continue

            nom_fr = entree.get("Name[fr]", "").strip()
            nom_en = entree.get("Name", "").strip() or nom[:-8]
            libelle = (nom_fr or nom_en) if est_fr else nom_en
            icone_nom = entree.get("Icon", "").strip()
            icone_chemin = _resoudre_icone(icone_nom, dossiers_icones)
            categorie = _classer_categorie(nom, entree.get("Categories", ""))

            trouvees[nom] = {
                "id": nom,
                "name": libelle,
                "iconName": icone_nom,
                "iconPath": icone_chemin,
                "category": categorie,
                "exec": exec_cmd,
                "desktopPath": chemin,
                "isCodebyr": nom.startswith("io.codebyr."),
            }

    return sorted(trouvees.values(), key=lambda a: (0 if a["isCodebyr"] else 1, a["name"].lower()))


def construire_dock(applications, reglages):
    """Sélectionne les applications épinglées au dock en préservant l'ordre utilisateur."""
    par_id = {a["id"]: a for a in applications}
    cachees = set(reglages.get("hiddenIds") or [])
    epinglees = reglages.get("pinnedDockIds") or list(DOCK_DEFAUT)
    dock = []
    vus = set()
    for app_id in epinglees:
        if app_id in par_id and app_id not in cachees and app_id not in vus:
            dock.append(par_id[app_id])
            vus.add(app_id)
    if not dock:
        for app in applications:
            if app["id"] not in cachees:
                dock.append(app)
                if len(dock) >= 6:
                    break
    return dock


def _fenetres_espaces_ouvertes():
    """Lit les Espaces actuellement ouverts depuis le service d'identité hôte."""
    base = os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}" if hasattr(os, "getuid") else ""
    if not base:
        return set()
    chemin = os.path.join(base, "codebyr", "fenetres-ouvertes.json")
    try:
        with open(chemin, encoding="utf-8") as f:
            data = json.load(f)
        if isinstance(data, dict):
            return {v.get("id") for v in data.values() if isinstance(v, dict) and v.get("id")}
    except (OSError, ValueError):
        pass
    return set()


def lister_espaces_luma():
    """Retourne les Espaces Codebyr configurés avec leur couleur validée."""
    resultat = []
    ouverts = _fenetres_espaces_ouvertes()
    try:
        espaces = registre.espaces()
    except Exception:
        espaces = {}
    for esp_id, cfg in espaces.items():
        reseau = cfg.get("reseau") or {}
        resultat.append({
            "id": esp_id,
            "nom": cfg.get("nom", esp_id),
            "couleur": couleur_sure(cfg.get("couleur")),
            "ephemere": bool(cfg.get("ephemere")),
            "mode_reseau": reseau.get("mode", "libre"),
            "audio": cfg.get("audio", True) is not False,
            "gpu": cfg.get("gpu", True) is not False,
            "ouvert": esp_id in ouverts,
        })
    return resultat


def lancer_application(app_id, dossiers=None):
    """Lance une application .desktop de façon détachée sans jamais passer par un shell."""
    if not app_id or not re.fullmatch(r"[A-Za-z0-9._-]+\.desktop", app_id):
        return False, "identifiant d'application invalide"
    apps = {a["id"]: a for a in decouvrir_applications(dossiers=dossiers)}
    app = apps.get(app_id)
    if not app:
        return False, "application introuvable"
    argv = _nettoyer_exec(app["exec"])
    if not argv:
        return False, "commande vide"
    try:
        subprocess.Popen(
            argv,
            stdin=subprocess.DEVNULL,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            start_new_session=True,
        )
        return True, app["name"]
    except OSError as exc:
        return False, str(exc)


def lancer_espace(espace_id):
    """Ouvre un Espace Codebyr isolé via codebyr-space launch (fail-closed)."""
    if not espace_id or not re.fullmatch(r"[a-z][a-z0-9-]{0,19}", espace_id):
        return False, "identifiant d'Espace invalide"
    binaire = shutil.which("codebyr-space") or "/usr/bin/codebyr-space"
    try:
        subprocess.Popen(
            [binaire, "launch", espace_id],
            stdin=subprocess.DEVNULL,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            start_new_session=True,
        )
        return True, espace_id
    except OSError as exc:
        return False, str(exc)


def fermer_espace(espace_id):
    """Ferme un Espace Codebyr ouvert via codebyr-space close."""
    if not espace_id or not re.fullmatch(r"[a-z][a-z0-9-]{0,19}", espace_id):
        return False, "identifiant d'Espace invalide"
    binaire = shutil.which("codebyr-space") or "/usr/bin/codebyr-space"
    try:
        r = subprocess.run([binaire, "close", espace_id], capture_output=True, text=True, timeout=15)
        return r.returncode == 0, (r.stdout or r.stderr or espace_id).strip()
    except (OSError, subprocess.SubprocessError) as exc:
        return False, str(exc)


def creer_espace(nom, couleur):
    """Crée un Espace personnalisé Codebyr (nom + couleur #RRGGBB)."""
    nom = (nom or "").strip()
    if not nom or len(nom) > 32:
        return False, "nom d'Espace invalide"
    if not re.fullmatch(r"#[0-9A-Fa-f]{6}", couleur or ""):
        return False, "couleur invalide (#RRGGBB attendu)"
    binaire = shutil.which("codebyr-space") or "/usr/bin/codebyr-space"
    try:
        r = subprocess.run([binaire, "create", nom, couleur], capture_output=True, text=True, timeout=15)
        return r.returncode == 0, (r.stdout or r.stderr or nom).strip()
    except (OSError, subprocess.SubprocessError) as exc:
        return False, str(exc)


def basculer_epingle_dock(app_id, chemin=None):
    """Épingle ou retire une application du dock Luma."""
    if not app_id or not re.fullmatch(r"[A-Za-z0-9._-]+\.desktop", app_id):
        return charger_reglages(chemin)
    reg = charger_reglages(chemin)
    dock = list(reg.get("pinnedDockIds") or [])
    if app_id in dock:
        dock.remove(app_id)
    else:
        dock.append(app_id)
    reg["pinnedDockIds"] = dock
    return enregistrer_reglages(reg, chemin)


def lire_stats_systeme(proc_meminfo="/proc/meminfo", racine_disque="/", thermal_root="/sys/class/thermal"):
    """Lit les métriques système Linux réelles (RAM, stockage, IP, Wi-Fi, CPU, volume)."""
    total_mb = 0
    used_mb = 0
    if os.path.isfile(proc_meminfo):
        try:
            vals = {}
            with open(proc_meminfo, encoding="utf-8") as f:
                for ligne in f:
                    if ":" in ligne:
                        k, v = ligne.split(":", 1)
                        morceaux = v.strip().split()
                        if morceaux and morceaux[0].isdigit():
                            vals[k.strip()] = int(morceaux[0])
            tot_kb = vals.get("MemTotal", 0)
            avail_kb = vals.get("MemAvailable", vals.get("MemFree", 0))
            total_mb = tot_kb // 1024
            used_mb = max(0, (tot_kb - avail_kb) // 1024)
        except OSError:
            pass

    free_gb = 0.0
    total_gb = 0.0
    try:
        usage = shutil.disk_usage(racine_disque)
        free_gb = round(usage.free / (1024 ** 3), 1)
        total_gb = round(usage.total / (1024 ** 3), 1)
    except OSError:
        pass

    cpu_temp = None
    if os.path.isdir(thermal_root):
        try:
            for entree in sorted(os.listdir(thermal_root)):
                if not entree.startswith("thermal_zone"):
                    continue
                chemin_t = os.path.join(thermal_root, entree, "temp")
                if os.path.isfile(chemin_t):
                    with open(chemin_t, encoding="utf-8") as f_temp:
                        brut = f_temp.read().strip()
                    if brut.lstrip("-").isdigit():
                        val = int(brut)
                        cpu_temp = round(val / 1000.0, 1) if val > 200 else float(val)
                        break
        except OSError:
            pass

    ip_addr = ""
    try:
        with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as s:
            s.settimeout(0.2)
            s.connect(("192.0.2.1", 80))
            ip_addr = s.getsockname()[0]
    except OSError:
        ip_addr = ""

    reseau_nom = ""
    if shutil.which("nmcli"):
        try:
            r = subprocess.run(
                ["nmcli", "-t", "-f", "ACTIVE,SSID", "dev", "wifi"],
                capture_output=True, text=True, timeout=2,
            )
            for ligne in r.stdout.splitlines():
                if ligne.startswith("yes:") or ligne.startswith("oui:"):
                    reseau_nom = ligne.split(":", 1)[1].strip()
                    break
        except (OSError, subprocess.SubprocessError):
            pass

    volume_pct = 50
    muet = False
    if shutil.which("wpctl"):
        try:
            r = subprocess.run(
                ["wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@"],
                capture_output=True, text=True, timeout=2,
            )
            m = re.search(r"Volume:\s*([0-9.]+)", r.stdout)
            if m:
                volume_pct = min(100, max(0, int(round(float(m.group(1)) * 100))))
            muet = "[MUTED]" in r.stdout
        except (OSError, subprocess.SubprocessError, ValueError):
            pass

    return {
        "usedRamMb": used_mb,
        "totalRamMb": total_mb,
        "freeStorageGb": free_gb,
        "totalStorageGb": total_gb,
        "ipAddress": ip_addr,
        "networkName": reseau_nom or ("Connecté" if ip_addr else "Hors ligne"),
        "cpuTempC": cpu_temp,
        "volumePercent": volume_pct,
        "isMuted": muet,
    }


def regler_volume(action):
    """Ajuste le volume système via PipeWire wpctl (haut, bas, muet)."""
    if not shutil.which("wpctl"):
        return False
    cmd = {
        "plus": ["wpctl", "set-volume", "-l", "1.0", "@DEFAULT_AUDIO_SINK@", "10%+"],
        "moins": ["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", "10%-"],
        "muet": ["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"],
    }.get(action)
    if not cmd:
        return False
    try:
        return subprocess.run(cmd, capture_output=True, timeout=2).returncode == 0
    except (OSError, subprocess.SubprocessError):
        return False


def _wmo_vers_condition(code, est_jour=True):
    """Traduit un code météo WMO Open-Meteo en condition Luma."""
    if code in (0, 1):
        return "SUNNY" if est_jour else "CLEAR_NIGHT"
    if code in (2, 3):
        return "CLOUDY"
    if code in (45, 48):
        return "FOG"
    if code in (51, 53, 55, 56, 57, 61, 63, 65, 66, 67, 80, 81, 82):
        return "RAIN"
    if code in (71, 73, 75, 77, 85, 86):
        return "SNOW"
    if code in (95, 96, 99):
        return "STORM"
    return "CLOUDY"


def lire_meteo(reglages, forcer_reseau=False, chemin_cache=None):
    """Lit le cache météo local ; ne contacte Open-Meteo que si l'utilisateur l'a activé."""
    cache = chemin_cache or FICHIER_METEO_CACHE
    etat_defaut = {
        "enabled": bool(reglages.get("weatherEnabled")),
        "city": reglages.get("weatherCity") or "",
        "temperatureC": None,
        "condition": "SUNNY",
        "humidity": 0,
        "windKmh": 0,
        "updatedAt": 0,
    }
    if not reglages.get("weatherEnabled"):
        return etat_defaut

    if os.path.isfile(cache) and not forcer_reseau:
        try:
            with open(cache, encoding="utf-8") as f:
                data = json.load(f)
            if time.time() - float(data.get("updatedAt", 0)) < 1800:
                return data
        except (OSError, ValueError):
            pass

    if not forcer_reseau:
        return etat_defaut

    lat = float(reglages.get("weatherLat", 48.8566))
    lon = float(reglages.get("weatherLon", 2.3522))
    url = (
        "https://api.open-meteo.com/v1/forecast?"
        + urllib.parse.urlencode({
            "latitude": f"{lat:.4f}",
            "longitude": f"{lon:.4f}",
            "current": "temperature_2m,relative_humidity_2m,weather_code,wind_speed_10m,is_day",
            "timezone": "auto",
        })
    )
    try:
        req = urllib.request.Request(url, headers={"User-Agent": "CodebyrLumaMobile/1.0"})
        with urllib.request.urlopen(req, timeout=5) as resp:
            payload = json.loads(resp.read().decode("utf-8"))
        cur = payload.get("current") or {}
        etat = {
            "enabled": True,
            "city": reglages.get("weatherCity") or "Open-Meteo",
            "temperatureC": cur.get("temperature_2m"),
            "condition": _wmo_vers_condition(int(cur.get("weather_code", 0)), bool(cur.get("is_day", 1))),
            "humidity": int(cur.get("relative_humidity_2m", 0)),
            "windKmh": round(float(cur.get("wind_speed_10m", 0)), 1),
            "updatedAt": int(time.time()),
        }
        os.makedirs(os.path.dirname(cache), exist_ok=True)
        with open(cache, "w", encoding="utf-8") as f:
            json.dump(etat, f, ensure_ascii=False)
        return etat
    except Exception:
        return etat_defaut


def etat_complet_luma(chemin_reglages=None, dossiers_apps=None, dossiers_icones=None):
    """Agrège réglages, applications, dock, Espaces Codebyr, stats et météo en un seul JSON."""
    reglages = charger_reglages(chemin_reglages)
    apps = decouvrir_applications(
        dossiers=dossiers_apps,
        langue=reglages.get("language", "fr"),
        dossiers_icones=dossiers_icones,
    )
    dock = construire_dock(apps, reglages)
    return {
        "settings": reglages,
        "apps": apps,
        "dock": dock,
        "spaces": lister_espaces_luma(),
        "stats": lire_stats_systeme(),
        "weather": lire_meteo(reglages, forcer_reseau=False),
    }
