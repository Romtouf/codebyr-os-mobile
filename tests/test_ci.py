# -*- coding: utf-8 -*-
"""La CI elle-même : épinglage des actions et permissions minimales."""
import glob
import os
import re
import unittest

from outils import RACINE

FLUX = sorted(glob.glob(os.path.join(RACINE, ".github", "workflows", "*.yml")))


def _lire(chemin):
    with open(chemin, encoding="utf-8") as f:
        return f.read()


class LesActions(unittest.TestCase):
    """Chaque action GitHub est épinglée par son empreinte SHA-1 complète."""

    def test_epinglees_par_empreinte(self):
        self.assertTrue(FLUX)
        for flux in FLUX:
            for ligne in _lire(flux).splitlines():
                if "uses:" not in ligne:
                    continue
                self.assertRegex(ligne, r"uses: [\w./-]+@[0-9a-f]{40} # v\d",
                                 "%s : %s" % (os.path.basename(flux), ligne.strip()))

    def test_droits_minimaux_declares(self):
        for flux in FLUX:
            droit = re.search(r"(?m)^permissions:\n  contents: (\w+)$", _lire(flux))
            self.assertIsNotNone(droit, os.path.basename(flux))
            attendu = "write" if os.path.basename(flux) == "signer-bouclier.yml" else "read"
            self.assertEqual(droit.group(1), attendu, os.path.basename(flux))


if __name__ == "__main__":
    unittest.main()
