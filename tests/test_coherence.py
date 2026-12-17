# -*- coding: utf-8 -*-
"""Cohérence du dépôt autonome Codebyr OS Mobile."""
import json
import os
import re
import unittest

from outils import RACINE

IGNORES = {".git", "dist", "build", "archives", ".ruff_cache", "__pycache__", "node_modules"}
URL = re.compile(r"https?://([A-Za-z0-9.-]+)")
DOMAINE_CODEBYR = re.compile(r"(^|\.)codebyr\.[a-z]+$")
ENTETE = re.compile(r"^## (\d+\.\d+\.\d+) — (.+)$", re.MULTILINE)


def _sources():
    for racine, dossiers, fichiers in os.walk(RACINE):
        dossiers[:] = [d for d in dossiers if d not in IGNORES]
        for nom in fichiers:
            chemin = os.path.join(racine, nom)
            try:
                with open(chemin, encoding="utf-8") as f:
                    yield chemin, f.read()
            except (UnicodeDecodeError, OSError):
                continue


def _lire(*morceaux):
    with open(os.path.join(RACINE, *morceaux), encoding="utf-8") as f:
        return f.read()


class LesAdresses(unittest.TestCase):

    def test_aucune_adresse_codebyr_hors_de_codebyr_dev(self):
        fautives = []
        for chemin, texte in _sources():
            for hote in URL.findall(texte):
                hote = hote.lower().rstrip(".")
                if DOMAINE_CODEBYR.search(hote) and not (
                        hote == "codebyr.dev" or hote.endswith(".codebyr.dev")):
                    fautives.append("%s : %s" % (os.path.relpath(chemin, RACINE), hote))
        self.assertEqual(fautives, [])

    def test_l_identite_du_systeme_designe_codebyr_mobile(self):
        construction = _lire("packaging", "build-mobile-deb.sh")
        for cle in ("HOME_URL", "SUPPORT_URL", "BUG_REPORT_URL"):
            ligne = re.search(r'^%s="([^"]+)"$' % cle, construction, re.MULTILINE)
            self.assertIsNotNone(ligne, cle)
            self.assertTrue(
                ligne.group(1).startswith((
                    "https://os.codebyr.dev/",
                    "https://github.com/Romtouf/codebyr-os-mobile/",
                )),
                ligne.group(1),
            )


class LaDocumentation(unittest.TestCase):

    VIVANTS = ("README.md", "CONTRIBUTING.md", os.path.join("docs", "architecture.md"))

    def test_le_manifeste_annonce_est_celui_du_bouclier(self):
        manifeste = json.loads(_lire("core", "usr", "share", "codebyr",
                                     "antiphishing", "manifest.json"))
        for chemin in self.VIVANTS:
            for version in re.findall(r"\b(?:Manifest V|MV)(\d)\b", _lire(chemin)):
                self.assertEqual(int(version), manifeste["manifest_version"],
                                 "%s annonce Manifest V%s" % (chemin, version))

    def test_aucune_image_locale_cassee_dans_le_readme(self):
        readme = _lire("README.md")
        images = re.findall(r'!\[[^\]]*\]\(([^)\s]+)\)|<img src="([^"]+)"', readme)
        chemins = [a or b for a, b in images if not (a or b).startswith("http")]
        manquantes = [c for c in chemins if not os.path.isfile(os.path.join(RACINE, c))]
        self.assertEqual(manquantes, [])


class LaVersionAnnoncee(unittest.TestCase):

    def test_version_est_la_derniere_entree_du_journal(self):
        version = _lire("VERSION").strip()
        entrees = ENTETE.findall(_lire("CHANGELOG.md"))
        self.assertTrue(entrees, "aucune entrée « ## x.y.z — … » dans CHANGELOG.md")
        self.assertEqual(entrees[0][0], version)


if __name__ == "__main__":
    unittest.main()
