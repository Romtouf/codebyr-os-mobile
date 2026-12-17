# -*- coding: utf-8 -*-
"""L'Espace Coffre : les mots de passe, sans aucun réseau.

Un gestionnaire de mots de passe est la cible la plus précieuse d'une machine.
Dans son Espace, sous son propre compte, sans réseau : un programme piégé
ailleurs ne lit pas le coffre, et le coffre ne peut rien envoyer. Un mot de
passe en sort par le presse-papiers, par le geste explicite « Transférer le
presse-papiers vers… » du menu du Sceau.
"""
import json
import os
import re
import unittest

from outils import BIN, ETC, RACINE

LIVRE = os.path.join(RACINE, "core")


def _lire(chemin):
    with open(chemin, encoding="utf-8") as f:
        return f.read()


def _coffre():
    registre = json.loads(_lire(os.path.join(ETC, "codebyr", "espaces.json")))
    return {e["id"]: e for e in registre["espaces"]}["coffre"]


class LeCoffre(unittest.TestCase):

    def test_aucun_reseau(self):
        # « coupe » : espace de noms réseau isolé, sans interface (bac_a_sable).
        self.assertEqual(_coffre()["reseau"], {"mode": "coupe"})
        space = _lire(os.path.join(BIN, "codebyr-space"))
        self.assertIn('.get("mode") in ("coupe", "hors-ligne")', space)

    def test_sous_son_compte_blinde_sans_micro_ni_carte_graphique(self):
        coffre = _coffre()
        self.assertEqual(coffre["compte"], "dedie")
        self.assertEqual(coffre["blindage"], "renforce")
        self.assertIs(coffre["audio"], False)
        self.assertIs(coffre["gpu"], False)
        self.assertIs(coffre["ephemere"], False)

    def test_son_menu_ouvre_le_gestionnaire_et_non_un_navigateur(self):
        commandes = [a["cmd"] for a in _coffre()["apps"]]
        self.assertEqual(commandes[0], "keepassxc")
        self.assertNotIn("firefox-esr", commandes)

    def test_le_gestionnaire_sans_fonction_reseau_est_livre(self):
        liste = _lire(os.path.join(RACINE, "core", "packages.list")).split()
        depend = re.search(r"^Depends: (.*)$",
                           _lire(os.path.join(RACINE, "packaging", "build-mobile-deb.sh")), re.M).group(1)
        self.assertIn("keepassxc-minimal", liste)
        self.assertIn("keepassxc-minimal", depend)
        self.assertIn("qt6-wayland", depend)
        self.assertNotIn("keepassxc-full", liste)

    def test_qt_passe_par_wayland_dans_un_espace(self):
        space = _lire(os.path.join(BIN, "codebyr-space"))
        self.assertIn('env.setdefault("QT_QPA_PLATFORM", "wayland;xcb")', space)

    def test_sa_couleur_est_celle_de_la_charte(self):
        jetons = _lire(os.path.join(RACINE, "branding", "tokens.css"))
        self.assertIn("--esp-coffre: %s;" % _coffre()["couleur"], jetons)

    def test_le_presse_papiers_est_vide_au_changement_d_espace(self):
        identite = _lire(os.path.join(RACINE, "shell", "bin", "codebyr-shell-identite"))
        self.assertIn("wl-copy", identite)
        self.assertIn("--clear", identite)


if __name__ == "__main__":
    unittest.main()
