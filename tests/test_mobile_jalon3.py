# -*- coding: utf-8 -*-
"""Codebyr OS Mobile — tests du Jalon 3 (parité UX 100 %, OTG/SD, i18n, anti-usurpation)."""
import ast
import importlib.machinery
import importlib.util
import json
import os
import subprocess
import sys
import tempfile
import unittest
from unittest import mock

from outils import LIB, RACINE  # noqa: F401
import relais_notifications  # noqa: E402
import registre  # noqa: E402
import sauvegarde  # noqa: E402

SHELL = os.path.join(RACINE, "shell")
SHELL_LIB = os.path.join(SHELL, "lib")
SHELL_BIN = os.path.join(SHELL, "bin")
if SHELL_LIB not in sys.path:
    sys.path.insert(0, SHELL_LIB)

import assistant_mobile  # noqa: E402
import config_mobile  # noqa: E402
import partage_mobile  # noqa: E402


def _charger_script(nom):
    chemin = os.path.join(SHELL_BIN, nom)
    loader = importlib.machinery.SourceFileLoader("mod_" + nom.replace("-", "_"), chemin)
    mod = importlib.util.module_from_spec(
        importlib.util.spec_from_loader(loader.name, loader))
    loader.exec_module(mod)
    return mod


class PartageJetableProvenanceEtOTG(unittest.TestCase):
    """Partage Jetable, provenance (« Ce fichier m'appartient ») et cloche OTG/SD."""

    def test_lien_partage_part_en_jetable_en_ligne(self):
        dec = partage_mobile.decider_ouverture("https://piege.example/connexion")
        self.assertEqual(dec["action"], "jetable_lien")
        self.assertEqual(dec["cible"], "https://piege.example/connexion")

    def test_support_usb_ou_sd_inconnu_part_sous_cloche_puis_confiance_et_retrait(self):
        with tempfile.TemporaryDirectory() as tmp:
            confiance = os.path.join(tmp, "supports")
            by_uuid = os.path.join(tmp, "by-uuid")
            os.makedirs(by_uuid)
            faux_dev = os.path.join(tmp, "dev_sda1")
            open(faux_dev, "w", encoding="utf-8").close()
            # Simule un montage OTG /mnt/sdcard avec UUID 1234-ABCD.
            montages = [("/mnt/sdcard", faux_dev)]
            with mock.patch("supports.uuid_de", return_value="1234-ABCD"), \
                    mock.patch("os.path.realpath", side_effect=lambda p: p):
                dec = partage_mobile.decider_ouverture(
                    "/mnt/sdcard/facture.pdf",
                    fichier_confiance=confiance, montages=montages,
                    dossier_uuid=by_uuid, origine_fn=lambda _p: None)
                self.assertEqual(dec["action"], "jetable_support")
                self.assertEqual(dec["uuid"], "1234-ABCD")

                ok, uuid = partage_mobile.gerer_confiance_support(
                    "/mnt/sdcard/facture.pdf", accorder=True,
                    fichier_confiance=confiance, montages=montages,
                    dossier_uuid=by_uuid)
                self.assertTrue(ok)
                self.assertEqual(uuid, "1234-ABCD")

                dec2 = partage_mobile.decider_ouverture(
                    "/mnt/sdcard/facture.pdf",
                    fichier_confiance=confiance, montages=montages,
                    dossier_uuid=by_uuid, origine_fn=lambda _p: None)
                self.assertEqual(dec2["action"], "normal")
                self.assertTrue(dec2["support_confiance"])

                ok_ret, _ = partage_mobile.gerer_confiance_support(
                    "/mnt/sdcard/facture.pdf", accorder=False,
                    fichier_confiance=confiance, montages=montages,
                    dossier_uuid=by_uuid)
                self.assertTrue(ok_ret)

                dec3 = partage_mobile.decider_ouverture(
                    "/mnt/sdcard/facture.pdf",
                    fichier_confiance=confiance, montages=montages,
                    dossier_uuid=by_uuid, origine_fn=lambda _p: None)
                self.assertEqual(dec3["action"], "jetable_support")

    def test_fichier_d_un_autre_espace_isole_jusqu_a_adoption(self):
        dec = partage_mobile.decider_ouverture(
            "/home/mobile/rapport.pdf", espace_courant="travail",
            montages=[], origine_fn=lambda _p: "navigation")
        self.assertEqual(dec["action"], "jetable_provenance")
        self.assertEqual(dec["origine"], "navigation")

        dec_meme = partage_mobile.decider_ouverture(
            "/home/mobile/rapport.pdf", espace_courant="travail",
            montages=[], origine_fn=lambda _p: "travail")
        self.assertEqual(dec_meme["action"], "normal")

    def test_menu_kio_et_cible_partage_presents_et_traduits(self):
        with open(os.path.join(SHELL, "kio", "codebyr-mobile-actions.desktop"),
                  encoding="utf-8") as f:
            kio = f.read()
        for action in ("OuvrirJetable", "AdopterFichier",
                       "ConfianceSupport", "RetirerConfianceSupport"):
            self.assertIn(action, kio, action)
        self.assertIn("Ce fichier m'appartient", kio)
        self.assertIn("This file belongs to me", kio)

        with open(os.path.join(SHELL, "applications", "io.codebyr.MobileJetable.desktop"),
                  encoding="utf-8") as f:
            jet = f.read()
        self.assertIn("x-scheme-handler/https", jet)
        self.assertIn("application/pdf", jet)


class ConfigurationEtSauvegardeTactile(unittest.TestCase):
    """Configuration Codebyr mobile : Espaces, Banque, Instantanés/GPG, gestes Android."""

    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self._tmp.cleanup)
        self.reg_usr = os.path.join(self._tmp.name, "espaces.json")
        self.reg_sys = os.path.join(RACINE, "core", "etc", "codebyr", "espaces.json")
        self._p1 = mock.patch.object(registre, "SYSTEME", self.reg_sys)
        self._p2 = mock.patch.object(registre, "UTILISATEUR", self.reg_usr)
        self._p1.start()
        self._p2.start()
        self.addCleanup(self._p1.stop)
        self.addCleanup(self._p2.stop)

    def test_creer_espace_personnalise_et_refuser_valeurs_invalides(self):
        ok, esp_id = config_mobile.creer_espace_personnalise("Projets Perso", "#12AA88")
        self.assertTrue(ok)
        espaces = registre.espaces()
        self.assertIn(esp_id, espaces)
        self.assertEqual(espaces[esp_id]["compte"], "dedie")
        self.assertEqual(espaces[esp_id]["blindage"], "renforce")
        self.assertEqual(espaces[esp_id]["couleur"], "#12AA88")

        self.assertFalse(config_mobile.creer_espace_personnalise("", "#12AA88")[0])
        self.assertFalse(config_mobile.creer_espace_personnalise("Test", "red")[0])

    def test_liste_blanche_banque_ajout_et_retrait(self):
        self.assertEqual(config_mobile.domaines_banque(), [])
        ok, dom = config_mobile.ajouter_domaine_banque("https://www.labanquepostale.fr/particulier")
        self.assertTrue(ok)
        self.assertEqual(dom, "labanquepostale.fr")
        self.assertEqual(config_mobile.domaines_banque(), ["labanquepostale.fr"])
        self.assertIn("*.labanquepostale.fr", registre.espaces()["banque"]["reseau"]["domaines"])
        self.assertFalse(config_mobile.ajouter_domaine_banque("192.168.1.1")[0])
        self.assertTrue(config_mobile.retirer_domaine_banque("labanquepostale.fr"))
        self.assertEqual(config_mobile.domaines_banque(), [])

    def test_bascule_gestes_android_et_3_boutons_preserve_le_reste(self):
        rc = os.path.join(self._tmp.name, "plasmamobilerc")
        with open(rc, "w", encoding="utf-8") as f:
            f.write("[General]\ngesturePanelEnabled=true\n[QuickSettings]\nfoo=bar\n")
        self.assertEqual(config_mobile.lire_mode_navigation(rc), "gestes")
        config_mobile.regler_mode_navigation("boutons", rc)
        self.assertEqual(config_mobile.lire_mode_navigation(rc), "boutons")
        config_mobile.regler_mode_navigation("gestes", rc)
        self.assertEqual(config_mobile.lire_mode_navigation(rc), "gestes")
        with open(rc, encoding="utf-8") as f:
            contenu = f.read()
        self.assertIn("foo=bar", contenu)
        self.assertIn("gesturePanelEnabled=true", contenu)

    def test_reglages_espace_et_instantanes_et_phrase_gpg(self):
        self.assertTrue(config_mobile.modifier_reglage_espace("travail", "audio", False)[0])
        self.assertFalse(registre.espaces()["travail"]["audio"])
        self.assertTrue(config_mobile.modifier_reglage_espace("travail", "mode_reseau", "coupe")[0])
        self.assertEqual(registre.espaces()["travail"]["reseau"]["mode"], "coupe")
        self.assertFalse(config_mobile.modifier_reglage_espace("travail", "mode_reseau", "ouvert")[0])
        self.assertFalse(config_mobile.modifier_reglage_espace("inconnu", "audio", False)[0])

        sauv = os.path.join(self._tmp.name, "sauv")
        os.makedirs(sauv)
        open(os.path.join(sauv, "travail-20260101.tar.gz"), "w", encoding="utf-8").close()
        open(os.path.join(sauv, "personnel.tar.gz.gpg"), "w", encoding="utf-8").close()
        liste = config_mobile.lister_instantanes(sauv)
        self.assertEqual(len(liste), 2)
        self.assertTrue(any(e["chiffre"] and e["espace"] == "personnel" for e in liste))
        self.assertFalse(sauvegarde.phrase_acceptable("tropcourt")[0])
        self.assertTrue(sauvegarde.phrase_acceptable("phrase-mobile-robuste-12+")[0])

    def test_etat_complet_mentionne_limite_flatpak_et_banques(self):
        etat = config_mobile.etat_complet()
        self.assertGreaterEqual(len(etat["banques_proposees"]), 10)
        self.assertIn("no-new-privs", etat["limite_flatpak"])


class AssistantLocalEtBienvenueTactile(unittest.TestCase):
    """Assistant 100 % hors ligne et Tour de bienvenue 5 étapes."""

    def test_assistant_n_importe_aucun_module_reseau(self):
        chemin = os.path.join(SHELL_LIB, "assistant_mobile.py")
        with open(chemin, encoding="utf-8") as f:
            arbre = ast.parse(f.read(), chemin)
        importes = set()
        for n in ast.walk(arbre):
            if isinstance(n, ast.Import):
                importes.update(a.name.split(".")[0] for a in n.names)
            elif isinstance(n, ast.ImportFrom) and n.module:
                importes.add(n.module.split(".")[0])
        for reseau in ("socket", "urllib", "http", "requests", "ftplib", "smtplib"):
            self.assertNotIn(reseau, importes, reseau)

    def test_assistant_recherche_et_etat_honnete(self):
        self.assertTrue(assistant_mobile.rechercher("jetable"))
        self.assertTrue(assistant_mobile.rechercher("invité"))
        self.assertTrue(assistant_mobile.rechercher("usb"))
        self.assertTrue(assistant_mobile.rechercher("banque"))
        self.assertEqual(assistant_mobile.rechercher("motinexistantxyz"), [])

        with tempfile.TemporaryDirectory() as tmp:
            with mock.patch.object(registre, "SYSTEME", os.path.join(RACINE, "core", "etc", "codebyr", "espaces.json")), \
                    mock.patch.object(registre, "UTILISATEUR", os.path.join(tmp, "u.json")):
                etat = assistant_mobile.etat_en_ce_moment()
                self.assertIn("attente", etat["bouclier"].lower())
                config_mobile.ajouter_domaine_banque("boursorama.com")
                etat2 = assistant_mobile.etat_en_ce_moment()
                self.assertIn("boursorama.com", etat2["banque"])

    def test_bienvenue_donnees_completes_et_marqueur(self):
        env = dict(os.environ, CODEBYR_LIB=LIB, CODEBYR_MOBILE_LIB=SHELL_LIB)
        r = subprocess.run([sys.executable, "-B", os.path.join(SHELL_BIN, "codebyr-mobile-bienvenue"),
                            "--donnees"], env=env, capture_output=True, text=True, timeout=20)
        self.assertEqual(r.returncode, 0, r.stderr)
        donnees = json.loads(r.stdout)
        self.assertEqual(len(donnees["etapes"]), 5)
        self.assertEqual(len(donnees["espaces"]), 6)
        self.assertGreaterEqual(len(donnees["banques"]), 10)


class AntiUsurpationNotificationsMultitacheEtTuiles(unittest.TestCase):
    """Notifications cloisonnées, cartes colorées, presse-papiers, tuiles rapides, invité."""

    def test_notification_usurpee_de_jetable_reste_signee_jetable_apres_double_tiret(self):
        vues = []
        payload = json.dumps({
            "resume": "--app-name=Espace Banque <b>Alerte</b>",
            "corps": "--urgency=critical <script>x</script> Cliquez ici",
        }).encode("utf-8")
        ok = relais_notifications.traiter(payload, "Jetable",
                                          montrer=lambda n, r, c: vues.append((n, r, c)))
        self.assertTrue(ok)
        self.assertEqual(vues[0][0], "Jetable")
        self.assertNotIn("<script>", vues[0][2])
        self.assertNotIn("<b>", vues[0][1])

    def test_multitache_lit_les_cartes_verifiees_et_nettoie_toute_couleur_tordue(self):
        multitache = _charger_script("codebyr-mobile-multitache")
        with tempfile.TemporaryDirectory() as tmp:
            with open(os.path.join(tmp, "fenetres-ouvertes.json"), "w", encoding="utf-8") as f:
                json.dump({
                    "win-1": {"est_espace": True, "id": "banque", "nom": "Banque",
                              "couleur": "#2FA36B", "verifie": "uid", "pid": 1234},
                    "win-2": {"est_espace": True, "id": "piege", "nom": "Piège",
                              "couleur": "red; evil", "verifie": "uid", "pid": 1235},
                }, f)
            cartes = multitache.cartes_ouvertes(tmp)
        self.assertEqual(len(cartes), 2)
        self.assertEqual(cartes[0]["couleur"], "#2FA36B")
        self.assertEqual(cartes[0]["verifie"], "uid")
        self.assertEqual(cartes[1]["couleur"], "#6E7681")

    def test_bascule_d_espace_vide_le_presse_papiers_sauf_soupape(self):
        ident = _charger_script("codebyr-shell-identite")
        with tempfile.TemporaryDirectory() as tmp:
            etat = ident.EtatMobile(tmp)
            reponses = [
                {"est_espace": True, "id": "banque", "nom": "Banque", "couleur": "#2FA36B", "verifie": "uid"},
                {"est_espace": True, "id": "navigation", "nom": "Navigation", "couleur": "#BF7600", "verifie": "uid"},
            ]
            with mock.patch.object(etat, "identifier", side_effect=reponses), \
                    mock.patch.object(ident, "_vider_presse_papiers") as vider:
                etat.signaler_active(100, "w1")
                etat.signaler_active(200, "w2")
            self.assertEqual(vider.call_count, 2)

    def test_quatre_tuiles_rapides_codebyr_presentes_et_activees(self):
        with open(os.path.join(SHELL, "etc", "xdg", "plasmamobilerc"), encoding="utf-8") as f:
            pm = f.read()
        for tuile in ("org.codebyr.mobile.quicksetting.espaces",
                      "org.codebyr.mobile.quicksetting.jetable",
                      "org.codebyr.mobile.quicksetting.micro",
                      "org.codebyr.mobile.quicksetting.invite"):
            self.assertIn(tuile, pm, tuile)
            dossier = os.path.join(SHELL, "plasma", "quicksettings", tuile)
            self.assertTrue(os.path.isfile(os.path.join(dossier, "metadata.json")), tuile)
            self.assertTrue(os.path.isfile(os.path.join(dossier, "contents", "ui", "main.qml")), tuile)

    def test_service_nettoyage_invite_efface_au_demarrage_et_a_l_arret(self):
        with open(os.path.join(SHELL, "systemd", "codebyr-invite-nettoyage.service"),
                  encoding="utf-8") as f:
            unite = f.read()
        self.assertIn("ExecStart=/usr/bin/codebyr-mobile-invite --nettoyer", unite)
        self.assertIn("ExecStop=/usr/bin/codebyr-mobile-invite --nettoyer", unite)


class TraductionsEtHygieneMobile(unittest.TestCase):
    """Intégrité i18n po/ et lanceurs .desktop bilingues sur tout shell/."""

    def test_aucune_variable_ne_masque_la_traduction_dans_mobile(self):
        sys.path.insert(0, os.path.join(RACINE, "packaging"))
        import traductions
        import test_traduction
        for relatif in traductions.sources_mobile(RACINE):
            chemin = os.path.join(RACINE, relatif)
            with open(chemin, encoding="utf-8") as f:
                code = f.read()
            self.assertEqual(
                test_traduction.fonctions_qui_masquent_la_traduction(code, relatif),
                [], relatif)

    def test_tous_les_lanceurs_desktop_mobile_sont_anglais_et_francais(self):
        dossiers = [os.path.join(SHELL, "applications"),
                    os.path.join(SHELL, "etc", "xdg", "autostart")]
        trouves = 0
        for dossier in dossiers:
            for nom in sorted(os.listdir(dossier)):
                if not nom.endswith(".desktop"):
                    continue
                trouves += 1
                with open(os.path.join(dossier, nom), encoding="utf-8") as f:
                    champs = dict(l.split("=", 1) for l in f.read().splitlines()
                                  if "=" in l and not l.startswith("#"))
                self.assertIn("Name", champs, nom)
                self.assertIn("Name[fr]", champs, nom)
                self.assertNotEqual(champs["Name"], champs["Name[fr]"], nom)
                self.assertNotIn("Name[en]", champs, nom)
        self.assertGreaterEqual(trouves, 6)


if __name__ == "__main__":
    unittest.main()
