# -*- coding: utf-8 -*-
"""Tests du Jalon 5 — profils Snapdragon (mainline & Halium), build multi-cibles et documentation."""
import json
import pathlib
import sys
import unittest

RACINE = pathlib.Path(__file__).resolve().parent.parent
LIB = RACINE / "core" / "usr" / "share" / "codebyr"
SCRIPTS = RACINE / "scripts"
for chemin in (LIB, SCRIPTS):
    if str(chemin) not in sys.path:
        sys.path.insert(0, str(chemin))

import analyser_audit  # noqa: E402
import plateforme  # noqa: E402

BACKENDS = RACINE / "backends"
DEVICES = RACINE / "devices"


class TestProfilsSnapdragon(unittest.TestCase):
    def test_quatre_backends_valides_et_empaquetes(self):
        build_deb = (RACINE / "packaging" / "build-mobile-deb.sh").read_text(encoding="utf-8")
        for nom in ("mainline", "mainline-snapdragon", "halium-mediatek", "halium-snapdragon"):
            donnees = json.loads((BACKENDS / nom / "backend.json").read_text(encoding="utf-8"))
            profil = plateforme.valider(donnees)
            self.assertEqual(profil["nom"], nom)
            self.assertTrue(plateforme.est_mobile(profil))
            self.assertTrue((BACKENDS / nom / "packages.list").is_file())
            self.assertIn(f'construire_backend "{nom}"', build_deb)

    def test_mainline_snapdragon_garde_surface_strictement_mainline(self):
        profil = plateforme.valider(
            json.loads((BACKENDS / "mainline-snapdragon" / "backend.json").read_text(encoding="utf-8"))
        )
        self.assertEqual(profil["type"], "mainline")
        self.assertEqual(profil["gpu"]["famille"], "dri")
        self.assertFalse(profil["binder"]["actif"])
        self.assertIsNone(profil["reseau"]["paranoid_gid"])
        self.assertEqual(plateforme.profil_seccomp(True, profil), "mainline")
        self.assertEqual(plateforme.profil_seccomp(False, profil), "mainline")
        self.assertEqual(plateforme.groupes_supplementaires(True, True, profil), ())

        pkgs = (BACKENDS / "mainline-snapdragon" / "packages.list").read_text(encoding="utf-8")
        for req in ("mesa-vulkan-drivers", "modemmanager", "rmtfs", "tqftpserv", "pd-mapper", "qrtr-tools", "unl0kr"):
            self.assertIn(req, pkgs)

    def test_halium_snapdragon_complet_et_verrouille_0660(self):
        dossier = BACKENDS / "halium-snapdragon"
        udev = (dossier / "udev-99-codebyr-adreno.rules").read_text(encoding="utf-8")
        regles = "\n".join(l for l in udev.splitlines() if l.strip() and not l.lstrip().startswith("#"))
        self.assertNotIn("0666", regles)
        self.assertIn('KERNEL=="kgsl-3d[0-9]*"', regles)
        self.assertIn('KERNEL=="ion"', regles)
        self.assertIn('GROUP="1003"', regles)
        self.assertIn('MODE="0660"', regles)

        sysusers = (dossier / "sysusers-halium-android.conf").read_text(encoding="utf-8")
        self.assertIn("g aid_graphics 1003", sysusers)
        self.assertIn("g aid_inet 3003", sysusers)

        sess = (dossier / "session-halium-wayland.sh").read_text(encoding="utf-8")
        self.assertTrue(sess.startswith("#!/bin/sh\n"))
        self.assertNotIn("--xwayland", sess)
        self.assertIn("kwin_wayland", sess)
        self.assertIn("exit 1", sess)

        self.assertTrue((dossier / "halium-packages.list").is_file())
        self.assertTrue((dossier / "apparmor-codebyr-uid.local").is_file())

    def test_appareils_oneplus_sdm845_et_modele_halium_honnetes(self):
        for codename, dtb in (
            ("oneplus-enchilada", "qcom/sdm845-oneplus-enchilada.dtb"),
            ("oneplus-fajita", "qcom/sdm845-oneplus-fajita.dtb"),
        ):
            d = json.loads((DEVICES / codename / "device.json").read_text(encoding="utf-8"))
            self.assertEqual(d["codename"], codename)
            self.assertEqual(d["backend"], "mainline-snapdragon")
            self.assertEqual(d["architecture"], "arm64")
            self.assertEqual(d["statut"], "structure-et-compilable")
            self.assertEqual(d["noyau"]["dtb"], dtb)
            self.assertIn("apparmor=1", d["noyau"]["cmdline"])
            self.assertTrue((DEVICES / codename / "packages.list").is_file())
            self.assertTrue((DEVICES / codename / "build-bootimg.sh").is_file())

        modele = json.loads((DEVICES / "snapdragon-halium-modele" / "device.json").read_text(encoding="utf-8"))
        self.assertEqual(modele["backend"], "halium-snapdragon")
        self.assertEqual(modele["statut"], "structure-et-compilable")
        frag = (RACINE / modele["noyau"]["defconfig_fragment"]).read_text(encoding="utf-8")
        for opt in analyser_audit.OBLIGATOIRES:
            self.assertIn(f"{opt}=y", frag, f"{opt} absent du fragment Snapdragon Halium")

    def test_bootimg_sdm845_jamais_de_flash_automatique(self):
        script = (DEVICES / "oneplus-enchilada" / "build-bootimg.sh").read_text(encoding="utf-8")
        lignes_actives = "\n".join(l for l in script.splitlines() if l.strip() and not l.lstrip().startswith("#"))
        self.assertNotIn("fastboot flash", lignes_actives)
        self.assertIn("mkbootimg", lignes_actives)
        self.assertIn("sha256sum", lignes_actives)


class TestBuildMultiCiblesEtDocumentation(unittest.TestCase):
    def test_tous_les_devices_pointent_vers_un_backend_existant(self):
        trouves = sorted(DEVICES.glob("*/device.json"))
        self.assertGreaterEqual(len(trouves), 5)
        for p in trouves:
            d = json.loads(p.read_text(encoding="utf-8"))
            self.assertEqual(d["codename"], p.parent.name)
            self.assertEqual(d["architecture"], "arm64")
            self.assertTrue(
                (BACKENDS / d["backend"] / "backend.json").is_file(),
                f"Backend inexistant {d['backend']} pour {d['codename']}",
            )
            self.assertIn(
                d["statut"],
                ("reference-emulee", "pret-pour-banc-physique", "structure-et-compilable", "verifie-materiel"),
            )

    def test_build_all_reproductible_et_signable(self):
        script = (SCRIPTS / "build-all.sh").read_text(encoding="utf-8")
        for element in ("SOURCE_DATE_EPOCH", "SHA256SUMS", "CODEBYR_GPG_KEY", "BUILD_INFO.json", "--dry-run", "--list", "LC_ALL=C sort"):
            self.assertIn(element, script)

    def test_documentation_portage_securite_et_decisions(self):
        guide = (RACINE / "docs" / "porter-un-appareil.md").read_text(encoding="utf-8")
        for terme in ("audit-materiel.sh", "analyser_audit.py", "mainline-snapdragon", "halium-mediatek", "halium-snapdragon", "verifier-isolation", "structure-et-compilable", "verifie-materiel"):
            self.assertIn(terme, guide)

        sec = (RACINE / "SECURITY.md").read_text(encoding="utf-8")
        for terme in ("oneplus-enchilada", "oneplus-fajita", "snapdragon-halium-modele", "Structuré et compilable", "unl0kr", "suspend-to-RAM", "Téléphonie", "/dev/kgsl-3d0"):
            self.assertIn(terme, sec)

        dec = (RACINE / "docs" / "decisions.md").read_text(encoding="utf-8")
        for terme in ("mainline-snapdragon", "build-all.sh", "Arbitrages mobiles retenus", "porter-un-appareil.md"):
            self.assertIn(terme, dec)

    def test_coeur_independant_des_noms_snapdragon(self):
        dossiers = [
            RACINE / "core",
            RACINE / "shell",
        ]
        interdits = ("enchilada", "fajita", "sdm845", "sm8250", "freedreno", "oneplus")
        for dossier in dossiers:
            for chemin in dossier.rglob("*"):
                if not chemin.is_file() or chemin.suffix in (".png", ".svg", ".mo", ".xpi"):
                    continue
                texte = chemin.read_text(encoding="utf-8", errors="ignore").lower()
                for mot in interdits:
                    self.assertNotIn(
                        mot, texte,
                        f"Dépendance matérielle en dur '{mot}' détectée dans {chemin.relative_to(RACINE)}",
                    )


if __name__ == "__main__":
    unittest.main()
