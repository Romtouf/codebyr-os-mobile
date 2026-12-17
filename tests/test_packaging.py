# -*- coding: utf-8 -*-
"""Vérifie l'empaquetage Debian arm64 de Codebyr OS Mobile."""
import glob
import os
import re
import unittest

from outils import BIN, CORE, RACINE

BUILD_DEB = os.path.join(RACINE, "packaging", "build-mobile-deb.sh")


def chemins_du_paquet():
    """Les chemins listés dans la boucle « for chemin in ... » de build-mobile-deb.sh."""
    with open(BUILD_DEB, encoding="utf-8") as f:
        source = f.read()
    bloc = re.search(r"for chemin in \\\n(.*?)\ndo\n", source, re.S)
    assert bloc, "boucle « for chemin in » introuvable dans build-mobile-deb.sh"
    return [l.strip().rstrip("\\").strip() for l in bloc.group(1).splitlines()
            if l.strip().rstrip("\\").strip()]


class PaquetMobileCore(unittest.TestCase):

    def setUp(self):
        self.chemins = chemins_du_paquet()

    def test_les_chemins_listes_existent(self):
        for chemin in self.chemins:
            self.assertTrue(os.path.exists(os.path.join(CORE, chemin)),
                            "listé dans build-mobile-deb.sh mais absent de core/ : %s" % chemin)

    def test_aucun_outil_codebyr_oublie(self):
        listes = set(self.chemins)
        for f in sorted(glob.glob(os.path.join(BIN, "codebyr-*"))):
            if os.path.isdir(f):
                continue
            nom = "usr/bin/" + os.path.basename(f)
            self.assertIn(nom, listes, "%s oublié dans codebyr-mobile-core" % nom)

    def test_le_module_partage_et_la_securite_sont_embarques(self):
        for requis in (
            "usr/share/codebyr",
            "usr/lib/codebyr",
            "etc/codebyr/espaces.json",
            "etc/apt/preferences.d/codebyr-mobile.pref",
            "etc/sysctl.d/91-codebyr-noyau.conf",
            "etc/apparmor.d/codebyr-net-proxy",
            "etc/apparmor.d/codebyr-uid",
            "usr/lib/firefox-esr/distribution/policies.json",
        ):
            self.assertIn(requis, self.chemins)

    def test_le_postinst_rattrape_les_machines_existantes(self):
        with open(os.path.join(RACINE, "packaging", "codebyr-mobile-core.postinst"),
                  encoding="utf-8") as f:
            postinst = f.read()
        self.assertIn("codebyr-durcir-poste", postinst)
        self.assertIn("/usr/sbin/apparmor_parser --replace", postinst)
        self.assertIn("/usr/lib/systemd/systemd-sysctl", postinst)

    def test_droits_normalises_et_architecture_arm64(self):
        with open(BUILD_DEB, encoding="utf-8") as f:
            source = f.read()
        self.assertIn("Architecture: arm64", source)
        self.assertIn("dpkg-deb --root-owner-group --build", source)
        self.assertIn("find \"$CORE\" -type f -exec chmod 644 {} +", source)
        self.assertIn("find \"$SHELL_STAGE\" -type f -exec chmod 644 {} +", source)
        self.assertIn("SOURCE_DATE_EPOCH", source)
        self.assertIn("VERSION_CODENAME=trixie", source)
        self.assertIn('VARIANT_ID=mobile', source)

    def test_aucun_paquet_pc_x86_ni_gnome_dans_build_mobile(self):
        with open(BUILD_DEB, encoding="utf-8") as f:
            source = f.read()
        for interdit in ("intel-microcode", "amd64-microcode", "python3-nautilus",
                         "gnome-shell-extension", "calamares", "grub-pc"):
            self.assertNotIn(interdit, source, interdit)


if __name__ == "__main__":
    unittest.main()
