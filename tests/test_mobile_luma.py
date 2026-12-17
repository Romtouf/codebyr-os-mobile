# -*- coding: utf-8 -*-
"""Codebyr OS Mobile — tests du lanceur Luma Linux par défaut (backend, QML, Plasma 6)."""
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import unittest
import xml.etree.ElementTree as ET
from unittest import mock

from outils import LIB, RACINE  # noqa: F401

SHELL = os.path.join(RACINE, "shell")
SHELL_LIB = os.path.join(SHELL, "lib")
if SHELL_LIB not in sys.path:
    sys.path.insert(0, SHELL_LIB)

import luma_mobile  # noqa: E402

LUMA_PLASMOID = os.path.join(
    SHELL, "plasma", "plasmoids", "org.codebyr.mobile.homescreen.luma"
)
LUMA_UI = os.path.join(LUMA_PLASMOID, "contents", "ui")
LUMA_CLI = os.path.join(SHELL, "bin", "codebyr-luma")


class MoteurLinuxLuma(unittest.TestCase):
    """Persistance des réglages, découverte d'apps Linux, stats, sécurité et météo opt-in."""

    def test_reglages_defaut_et_patch_imbrique_persiste(self):
        with tempfile.TemporaryDirectory() as tmp:
            cfg = os.path.join(tmp, "luma.json")
            reg = luma_mobile.charger_reglages(cfg)
            self.assertEqual(reg["themeId"], "EDITORIAL_COPPER")
            self.assertEqual(reg["scenario"], "PURE_DOCK")
            self.assertEqual(reg["artworkId"], "COPPER_DUSK")
            self.assertEqual(reg["motionWorld"], "NONE")
            self.assertEqual(reg["motionPerformance"], "STILL_FRAME")
            self.assertEqual(reg["clock"]["style"], "EDITORIAL_SERIF")
            self.assertEqual(reg["dock"]["surface"], "FLOWING_GLASS")
            self.assertFalse(reg["weatherEnabled"])

            maj = luma_mobile.appliquer_patch_reglages(
                {"themeId": "MIDNIGHT_OLED", "dock": {"showTwoRows": True}}, cfg
            )
            self.assertEqual(maj["themeId"], "MIDNIGHT_OLED")
            self.assertTrue(maj["dock"]["showTwoRows"])
            self.assertEqual(maj["dock"]["surface"], "FLOWING_GLASS")

            relu = luma_mobile.charger_reglages(cfg)
            self.assertEqual(relu["themeId"], "MIDNIGHT_OLED")
            self.assertTrue(relu["dock"]["showTwoRows"])

    def test_decouverte_applications_desktop_et_dock(self):
        with tempfile.TemporaryDirectory() as tmp:
            apps_dir = os.path.join(tmp, "applications")
            icons_dir = os.path.join(tmp, "icons")
            os.makedirs(apps_dir)
            os.makedirs(icons_dir)
            icone_svg = os.path.join(icons_dir, "codebyr-logo.svg")
            open(icone_svg, "w", encoding="utf-8").close()

            with open(os.path.join(apps_dir, "io.codebyr.MobileSceau.desktop"), "w", encoding="utf-8") as f:
                f.write("[Desktop Entry]\nType=Application\nName=Codebyr Seal\nName[fr]=Sceau Codebyr\nExec=/usr/bin/codebyr-mobile-sceau %U\nIcon=codebyr-logo\n")
            with open(os.path.join(apps_dir, "cachee.desktop"), "w", encoding="utf-8") as f:
                f.write("[Desktop Entry]\nType=Application\nName=Cachee\nExec=/bin/true\nNoDisplay=true\n")
            with open(os.path.join(apps_dir, "vlc.desktop"), "w", encoding="utf-8") as f:
                f.write("[Desktop Entry]\nType=Application\nName=VLC\nExec=vlc %F\nCategories=AudioVideo;Video;\n")

            apps = luma_mobile.decouvrir_applications(
                dossiers=(apps_dir,), langue="fr", dossiers_icones=(icons_dir,)
            )
            ids = [a["id"] for a in apps]
            self.assertIn("io.codebyr.MobileSceau.desktop", ids)
            self.assertIn("vlc.desktop", ids)
            self.assertNotIn("cachee.desktop", ids)

            sceau = next(a for a in apps if a["id"] == "io.codebyr.MobileSceau.desktop")
            self.assertEqual(sceau["name"], "Sceau Codebyr")
            self.assertEqual(sceau["category"], "ESPACES")
            self.assertEqual(sceau["iconPath"], icone_svg)

            vlc = next(a for a in apps if a["id"] == "vlc.desktop")
            self.assertEqual(vlc["category"], "VIDEO")
            self.assertEqual(luma_mobile._nettoyer_exec(vlc["exec"]), ["vlc"])

            cfg = os.path.join(tmp, "luma.json")
            reg = luma_mobile.basculer_epingle_dock("vlc.desktop", cfg)
            dock = luma_mobile.construire_dock(apps, reg)
            self.assertIn("vlc.desktop", [d["id"] for d in dock])

    def test_validation_stricte_identifiants_lancement(self):
        self.assertFalse(luma_mobile.lancer_application("../etc/passwd")[0])
        self.assertFalse(luma_mobile.lancer_application("evil;rm -rf /")[0])
        self.assertFalse(luma_mobile.lancer_espace("../banque")[0])
        self.assertFalse(luma_mobile.lancer_espace("banque;id")[0])

    def test_stats_linux_et_meteo_zero_reseau_par_defaut(self):
        with tempfile.TemporaryDirectory() as tmp:
            meminfo = os.path.join(tmp, "meminfo")
            with open(meminfo, "w", encoding="utf-8") as f:
                f.write("MemTotal:       4096000 kB\nMemAvailable:   2048000 kB\n")
            therm = os.path.join(tmp, "thermal")
            os.makedirs(os.path.join(therm, "thermal_zone0"))
            with open(os.path.join(therm, "thermal_zone0", "temp"), "w", encoding="utf-8") as f:
                f.write("43500\n")

            stats = luma_mobile.lire_stats_systeme(
                proc_meminfo=meminfo, racine_disque=tmp, thermal_root=therm
            )
            self.assertEqual(stats["totalRamMb"], 4000)
            self.assertEqual(stats["usedRamMb"], 2000)
            self.assertEqual(stats["cpuTempC"], 43.5)

            with mock.patch("urllib.request.urlopen") as req:
                meteo = luma_mobile.lire_meteo(luma_mobile.REGLAGES_DEFAUT, forcer_reseau=True)
            req.assert_not_called()
            self.assertFalse(meteo["enabled"])

    def test_cli_codebyr_luma_etat_et_reglages(self):
        with open(LUMA_CLI, encoding="utf-8") as f:
            code_cli = f.read()
        self.assertIn('"/usr/share/codebyr"', code_cli, "codebyr-luma doit trouver registre.py")
        self.assertIn("--creer-espace", code_cli)
        self.assertIn("--fermer-espace", code_cli)

        env = dict(os.environ, CODEBYR_LIB=LIB, CODEBYR_MOBILE_LIB=SHELL_LIB)
        r = subprocess.run(
            [sys.executable, "-B", LUMA_CLI, "--reglages"],
            env=env, capture_output=True, text=True, timeout=20,
        )
        self.assertEqual(r.returncode, 0, r.stderr)
        data = json.loads(r.stdout)
        self.assertEqual(data["themeId"], "EDITORIAL_COPPER")
        self.assertEqual(data["scenario"], "PURE_DOCK")


class ContainmentPlasmaMobileEtCatalogueLuma(unittest.TestCase):
    """Containment natif Plasma Mobile 6, défaut à l'installation et intégrité QML/JS."""

    def test_metadata_containment_plasma6_et_defaut_installation(self):
        with open(os.path.join(LUMA_PLASMOID, "metadata.json"), encoding="utf-8") as f:
            meta = json.load(f)
        self.assertEqual(meta["KPackageStructure"], "Plasma/Applet")
        self.assertEqual(meta["KPlugin"]["Id"], "org.codebyr.mobile.homescreen.luma")
        self.assertEqual(meta["X-Plasma-ContainmentType"], "Desktop")
        self.assertEqual(meta["X-Plasma-API-Minimum-Version"], "6.0")

        with open(os.path.join(SHELL, "plasma", "mobileshell-defaults"), encoding="utf-8") as f:
            defaults = f.read()
        self.assertIn("Containment=org.codebyr.mobile.homescreen.luma", defaults)
        self.assertIn("name=breeze-dark", defaults)

        with open(os.path.join(RACINE, "packaging", "codebyr-mobile-shell.preinst"), encoding="utf-8") as f:
            self.assertIn("dpkg-divert", f.read())
        with open(os.path.join(RACINE, "packaging", "codebyr-mobile-shell.postrm"), encoding="utf-8") as f:
            self.assertIn("dpkg-divert", f.read())
        with open(os.path.join(RACINE, "packaging", "build-mobile-deb.sh"), encoding="utf-8") as f:
            deb = f.read()
        self.assertIn("org.codebyr.mobile.homescreen.luma", deb)
        self.assertIn("mobileshell-defaults", deb)
        self.assertIn("luma-copper-dusk.svg", deb)

        ET.parse(os.path.join(RACINE, "branding", "wallpapers", "luma-copper-dusk.svg"))

    @unittest.skipUnless(shutil.which("node"), "Node.js requis")
    def test_catalogue_luma_complet_32_themes_24_oeuvres_24_scenarios_12_mondes(self):
        with open(os.path.join(LUMA_UI, "LumaCatalog.js"), encoding="utf-8") as f:
            code = f.read().replace(".pragma library", "")
        banc = code + """
console.log(JSON.stringify({
    themes: THEMES.length,
    accents: ACCENTS.length,
    scenarios: SCENARIOS.length,
    artworks: ARTWORKS.length,
    worlds: MOTION_WORLDS.length,
    clocks: CLOCK_STYLES.length,
    surfaces: DOCK_SURFACES.length,
    shapes: DOCK_SHAPES.length,
    icons: ICON_COLLECTIONS.length,
    defaut: resolvePalette('EDITORIAL_COPPER', ''),
    alpha: qmlAlpha('#171A22', 0.8),
    css: cssColor('#33F6E3D2')
}));
"""
        r = subprocess.run(["node", "-e", banc], capture_output=True, text=True, timeout=20)
        self.assertEqual(r.returncode, 0, r.stderr)
        res = json.loads(r.stdout)
        self.assertEqual(res["themes"], 32)
        self.assertEqual(res["accents"], 18)
        self.assertEqual(res["scenarios"], 24)
        self.assertEqual(res["artworks"], 24)
        self.assertEqual(res["worlds"], 13)  # NONE + 12 mondes animés
        self.assertEqual(res["clocks"], 8)
        self.assertEqual(res["surfaces"], 7)
        self.assertEqual(res["shapes"], 5)
        self.assertEqual(res["icons"], 10)
        self.assertEqual(res["defaut"]["accent"], "#E8A87C")
        self.assertTrue(res["alpha"].startswith("#"))
        self.assertEqual(len(res["alpha"]), 9)
        self.assertTrue(res["css"].startswith("rgba("))

    def test_tous_les_fichiers_qml_luma_equilibres_et_sans_rgba_sur_chaine(self):
        requis = [
            "main.qml", "LumaLauncherRoot.qml", "LumaStandalone.qml",
            "LumaHomeView.qml", "LumaBackdrop.qml", "LumaClock.qml",
            "LumaIcon.qml", "LumaIconCard.qml", "LumaAppDrawer.qml",
            "LumaSpacesOverlay.qml",
            "LumaControlCenter.qml", "LumaStudioDrawer.qml", "LumaGalleryOverlay.qml",
        ]
        for nom in requis:
            chemin = os.path.join(LUMA_UI, nom)
            self.assertTrue(os.path.isfile(chemin), nom)
            with open(chemin, encoding="utf-8") as f:
                brut = f.read()
            self.assertNotIn("palette.surface.r", brut, nom)
            self.assertNotIn("palette.bg.r", brut, nom)
            propre = re.sub(r'"(?:\\.|[^"\\])*"|\'(?:\\.|[^\'\\])*\'|//[^\n]*', "", brut)
            self.assertEqual(propre.count("{"), propre.count("}"), nom)
            self.assertEqual(propre.count("("), propre.count(")"), nom)
            self.assertEqual(propre.count("["), propre.count("]"), nom)
        with open(os.path.join(LUMA_UI, "LumaBackdrop.qml"), encoding="utf-8") as f:
            backdrop = f.read()
        self.assertNotIn("Timer {", backdrop, "le fond Luma doit rester strictement statique")
        self.assertIn("readonly property bool doitAnimer: false", backdrop)

    def test_qml_qt6_quicksettings_plasma63_et_ram_qemu_8192(self):
        with open(os.path.join(RACINE, "core", "packages.list"), encoding="utf-8") as f:
            self.assertIn("qml-qt6", f.read().splitlines())
        with open(os.path.join(SHELL, "etc", "xdg", "plasmamobilerc"), encoding="utf-8") as f:
            pm = f.read()
        self.assertIn("wizardFinished=true", pm)
        self.assertIn("wizardRun=true", pm)
        with open(os.path.join(RACINE, "devices", "qemu-arm64", "device.json"), encoding="utf-8") as f:
            dev = json.load(f)
        self.assertEqual(dev["materiel"]["ram_mo"], 8192)
        for tuile in ("espaces", "jetable", "micro", "invite"):
            p = os.path.join(SHELL, "plasma", "quicksettings",
                             f"org.codebyr.mobile.quicksetting.{tuile}",
                             "contents", "ui", "main.qml")
            with open(p, encoding="utf-8") as f:
                code = f.read()
            self.assertIn("org.kde.plasma.private.mobileshell.quicksettingsplugin", code, tuile)
            self.assertNotIn("org.kde.plasma.quicksetting 1.0", code, tuile)


if __name__ == "__main__":
    unittest.main()
