# -*- coding: utf-8 -*-
"""Codebyr OS Mobile — tests du cœur arm64, des backends multi-SoC et de l'empaquetage.

Ces tests gardent trois promesses :
· aucune dépendance matérielle en dur dans le cœur (MediaTek / Snapdragon / mainline) ;
· échec fermé sur tout profil backend ou seccomp invalide ;
· sur Halium, aucune fuite GPU ni Binder vers Banque, Coffre ou Jetable.
"""
import ast
import copy
import importlib.machinery
import importlib.util
import json
import os
import platform
import re
import subprocess
import sys
import tempfile
import unittest

from outils import ETC, LIB, RACINE  # noqa: F401
import autotest  # noqa: E402
import bac_a_sable  # noqa: E402
import comptes  # noqa: E402
import filtre_syscalls  # noqa: E402
import plateforme  # noqa: E402

BACKENDS = os.path.join(RACINE, "backends")
SOURCE_FILTRE = os.path.join(LIB, "filtre_syscalls.py")
INIT = os.path.join(RACINE, "core", "usr", "lib", "codebyr", "codebyr-espace-init")


def _charger_backend(nom):
    chemin = os.path.join(BACKENDS, nom, "backend.json")
    with open(chemin, encoding="utf-8") as f:
        return json.load(f)


class PlateformeEtBackends(unittest.TestCase):
    """Abstraction matérielle : défaut bureau identique, profils validés en échec fermé."""

    def test_absence_de_fichier_donne_le_defaut_bureau_mainline(self):
        with tempfile.TemporaryDirectory() as d:
            profil = plateforme.charger(os.path.join(d, "absent.json"))
        self.assertEqual(plateforme.valider(plateforme.DEFAUT), profil)
        self.assertEqual(profil["nom"], "mainline")
        self.assertEqual(profil["type"], "mainline")
        self.assertFalse(plateforme.est_mobile(profil))
        self.assertEqual(plateforme.bureau_actif(profil), "GNOME")
        self.assertEqual(plateforme.montages_gpu(profil), ["/dev/dri"])
        self.assertEqual(plateforme.chemins_sonde_gpu(profil), ["/dev/dri"])
        self.assertEqual(plateforme.profil_seccomp(True, profil), "mainline")
        self.assertEqual(plateforme.profil_seccomp(False, profil), "mainline")
        self.assertEqual(plateforme.groupes_supplementaires(True, True, profil), ())

    def test_les_trois_backends_livres_sont_valides(self):
        for nom in ("mainline", "halium-mediatek", "halium-snapdragon"):
            profil = plateforme.valider(_charger_backend(nom))
            self.assertEqual(profil["nom"], nom)
            self.assertTrue(plateforme.est_mobile(profil))
            self.assertEqual(plateforme.bureau_actif(profil), "KDE")

    def test_chemins_peripheriques_hors_liste_blanche_refuses(self):
        base = _charger_backend("halium-mediatek")
        for interdit in ("/dev/sda", "/dev/mmcblk0", "/dev/video0", "/dev/snd/pcmC0D0c",
                         "/dev/mem", "/dev/dri/../sda", "/etc/shadow",
                         "/dev/mali_piege", "/dev/kgsl-3d0/../mem"):
            casse = copy.deepcopy(base)
            casse["gpu"]["montages"] = [interdit]
            with self.assertRaises(ValueError, msg=interdit):
                plateforme.valider(casse)
        for interdit in ("/dev/binder_piege", "/dev/sda", "/dev/binder/../mem"):
            casse = copy.deepcopy(base)
            casse["binder"]["montages"] = [interdit]
            with self.assertRaises(ValueError, msg=interdit):
                plateforme.valider(casse)

    def test_gid_interdits_refuses(self):
        base = _charger_backend("halium-mediatek")
        for gid in (0, -1, True, "3003", 65534, 70000):
            casse = copy.deepcopy(base)
            casse["reseau"]["paranoid_gid"] = gid
            with self.assertRaises(ValueError, msg=repr(gid)):
                plateforme.valider(casse)

    def test_mainline_ne_peut_pas_activer_binder_ni_halium(self):
        base = _charger_backend("mainline")
        casse_binder = copy.deepcopy(base)
        casse_binder["binder"]["actif"] = True
        with self.assertRaises(ValueError):
            plateforme.valider(casse_binder)
        casse_gid = copy.deepcopy(base)
        casse_gid["reseau"]["paranoid_gid"] = 3003
        with self.assertRaises(ValueError):
            plateforme.valider(casse_gid)
        casse_seccomp = copy.deepcopy(base)
        casse_seccomp["seccomp"]["profil_gpu"] = "halium-gpu"
        with self.assertRaises(ValueError):
            plateforme.valider(casse_seccomp)

    def test_halium_sans_gpu_impose_toujours_halium_sans_gpu(self):
        base = _charger_backend("halium-snapdragon")
        for mauvais in ("mainline", "halium-gpu"):
            casse = copy.deepcopy(base)
            casse["seccomp"]["profil_sans_gpu"] = mauvais
            with self.assertRaises(ValueError, msg=mauvais):
                plateforme.valider(casse)

    def test_fichier_corrompu_echoue_ferme(self):
        with tempfile.TemporaryDirectory() as d:
            chemin = os.path.join(d, "backend.json")
            with open(chemin, "w", encoding="utf-8") as f:
                f.write("{pas du json")
            with self.assertRaises(ValueError):
                plateforme.charger(chemin)

    def test_groupes_supplementaires_isoles_selon_backend_et_droits(self):
        mainline = _charger_backend("mainline")
        self.assertEqual(plateforme.groupes_supplementaires(True, True, mainline), ())
        for nom in ("halium-mediatek", "halium-snapdragon"):
            halium = _charger_backend(nom)
            # Coffre / pièce jointe (hors-ligne, sans GPU) : aucun GID supplémentaire.
            self.assertEqual(plateforme.groupes_supplementaires(False, False, halium), (), nom)
            # Banque / Jetable lien (sans GPU) : jamais le GID graphique 1003.
            self.assertEqual(plateforme.groupes_supplementaires(False, True, halium), (3003,), nom)
            # Personnel / Travail / Navigation (GPU + réseau).
            self.assertEqual(plateforme.groupes_supplementaires(True, True, halium), (1003, 3003), nom)

    def test_regles_apparmor_locales_halium_lecture_seule(self):
        self.assertFalse(os.path.exists(os.path.join(BACKENDS, "mainline", "apparmor-codebyr-uid.local")))
        for nom in ("halium-mediatek", "halium-snapdragon"):
            chemin = os.path.join(BACKENDS, nom, "apparmor-codebyr-uid.local")
            self.assertTrue(os.path.isfile(chemin), nom)
            with open(chemin, encoding="utf-8") as f:
                lignes = [l.strip() for l in f if l.strip() and not l.lstrip().startswith("#")]
            self.assertTrue(lignes, nom)
            for regle in lignes:
                self.assertTrue(regle.endswith(" r,"), "%s : %s" % (nom, regle))
                self.assertNotIn("w,", regle)
                self.assertNotRegex(regle, r"\s[a-zA-Z]*x,$")


class SeccompAarch64EtHalium(unittest.TestCase):
    """Liste figée aarch64 et partition disjointe des ioctl Binder sur Halium."""

    def test_connus_aarch64_est_fige_en_toutes_lettres(self):
        with open(SOURCE_FILTRE, encoding="utf-8") as f:
            arbre = ast.parse(f.read())
        valeurs = [n.value for n in arbre.body if isinstance(n, ast.Assign)
                   and any(getattr(c, "id", None) == "CONNUS_AARCH64" for c in n.targets)]
        self.assertEqual(len(valeurs), 1)
        self.assertIsInstance(valeurs[0], ast.Tuple)
        self.assertTrue(all(isinstance(e, ast.Constant) and isinstance(e.value, str)
                            for e in valeurs[0].elts))

    def test_table_aarch64_coherente_et_sans_appels_x86(self):
        connus = filtre_syscalls.CONNUS_AARCH64
        self.assertEqual(len(connus), 321)
        self.assertEqual(len(set(connus)), 321, "doublon dans CONNUS_AARCH64")
        ensemble = set(connus)
        self.assertEqual(sorted(set(filtre_syscalls.REFUSES) - ensemble), [])
        self.assertEqual(sorted(set(filtre_syscalls.ECARTES_AARCH64) - ensemble), [])
        self.assertEqual(sorted(set(filtre_syscalls.ECARTES_AARCH64) & set(filtre_syscalls.REFUSES)), [])
        for x86_seul in ("open", "stat", "lstat", "fork", "vfork", "poll", "select",
                         "arch_prctl", "iopl", "ioperm", "modify_ldt", "uretprobe",
                         "map_shadow_stack", "getpgrp", "pipe", "dup2", "alarm",
                         "pause", "time", "epoll_create", "epoll_wait"):
            self.assertNotIn(x86_seul, ensemble, x86_seul)
        autorises_arm64 = filtre_syscalls.autorises("aarch64")
        for essentiel in ("openat", "newfstatat", "fstat", "clone", "clone3", "ppoll",
                          "pselect6", "pipe2", "dup3", "fadvise64", "sync_file_range",
                          "unshare", "seccomp", "landlock_create_ruleset",
                          "landlock_restrict_self", "membarrier", "rseq", "mseal", "ioctl"):
            self.assertIn(essentiel, autorises_arm64, essentiel)

    def test_ioctl_conditionnel_uniquement_sur_halium(self):
        self.assertIn("ioctl", filtre_syscalls.autorises("aarch64", profil="mainline"))
        self.assertIn("ioctl", filtre_syscalls.autorises("x86_64", profil="mainline"))
        self.assertNotIn("ioctl", filtre_syscalls.autorises("aarch64", profil="halium-gpu"))
        self.assertNotIn("ioctl", filtre_syscalls.autorises("aarch64", profil="halium-sans-gpu"))
        with self.assertRaises(ValueError):
            filtre_syscalls.autorises("aarch64", profil="inconnu")

    def test_partition_ioctl_hors_binder_exacte_et_disjointe(self):
        hors = filtre_syscalls.comparaisons_ioctl_hors_binder()
        self.assertEqual(len(hors), 8)
        arg_b, op_b, masque_b, val_b = filtre_syscalls.comparaisons_ioctl_binder()
        self.assertEqual((arg_b, op_b), (1, filtre_syscalls.SCMP_CMP_MASKED_EQ))
        for magie in range(256):
            requete = 0xc0300001 | (magie << 8)
            correspondances = [
                (requete & masque) == val
                for arg, op, masque, val in hors
                if arg == 1 and op == filtre_syscalls.SCMP_CMP_MASKED_EQ
            ]
            est_binder = (requete & masque_b) == val_b
            if magie == filtre_syscalls.BINDER_IOC_MAGIC:
                self.assertEqual(sum(correspondances), 0, "0x62 ne doit pas passer hors-binder")
                self.assertTrue(est_binder)
            else:
                self.assertEqual(sum(correspondances), 1,
                                 "magie 0x%02x : attendu exactement 1 règle, eu %d"
                                 % (magie, sum(correspondances)))
                self.assertFalse(est_binder)

    def test_ioctls_binder_permis_et_refuses_disjoints(self):
        permis = set(filtre_syscalls.BINDER_IOCTLS_PERMIS)
        refuses = set(filtre_syscalls.BINDER_IOCTLS_REFUSES)
        self.assertEqual(permis & refuses, set())
        for cmd in permis | refuses:
            self.assertEqual((cmd >> 8) & 0xff, filtre_syscalls.BINDER_IOC_MAGIC, hex(cmd))


class BacASableMultiSoC(unittest.TestCase):
    """Montages GPU/Binder et profil seccomp strictement pilotés par le backend."""

    ENV = {"XDG_RUNTIME_DIR": "/run/user/1000", "WAYLAND_DISPLAY": "wayland-1"}

    def test_halium_mediatek_gpu_et_sans_gpu(self):
        profil = _charger_backend("halium-mediatek")
        avec = bac_a_sable.wrap_bwrap("/tmp/h", ["firefox"], self.ENV,
                                      renforce=True, gpu=True, profil=profil)
        for dev in ("/dev/mali0", "/dev/ion", "/dev/dma_heap",
                    "/dev/binder", "/dev/hwbinder", "/dev/vndbinder"):
            self.assertIn(dev, avec, dev)
        self.assertNotIn("/dev/dri", avec)
        self.assertNotIn("/dev/kgsl-3d0", avec)
        self.assertIn("halium-gpu", avec)

        sans = bac_a_sable.wrap_bwrap("/tmp/h", ["firefox"], self.ENV,
                                      renforce=True, gpu=False, audio=False, profil=profil)
        for dev in ("/dev/dri", "/dev/mali0", "/dev/ion", "/dev/dma_heap",
                    "/dev/binder", "/dev/hwbinder", "/dev/vndbinder"):
            self.assertNotIn(dev, sans, dev)
        self.assertIn("halium-sans-gpu", sans)

    def test_halium_snapdragon_gpu_et_sans_gpu(self):
        profil = _charger_backend("halium-snapdragon")
        avec = bac_a_sable.wrap_bwrap("/tmp/h", ["firefox"], self.ENV,
                                      renforce=True, gpu=True, profil=profil)
        self.assertIn("/dev/kgsl-3d0", avec)
        self.assertIn("/dev/binder", avec)
        self.assertNotIn("/dev/mali0", avec)
        self.assertIn("halium-gpu", avec)

        sans = bac_a_sable.wrap_bwrap("/tmp/h", ["firefox"], self.ENV,
                                      renforce=True, gpu=False, profil=profil)
        for dev in ("/dev/kgsl-3d0", "/dev/ion", "/dev/dma_heap",
                    "/dev/binder", "/dev/hwbinder", "/dev/vndbinder"):
            self.assertNotIn(dev, sans, dev)
        self.assertIn("halium-sans-gpu", sans)

    def test_wayland_display_valide_et_repli_sur_affichage_tordu(self):
        profil = _charger_backend("mainline")
        argv = bac_a_sable.wrap_bwrap("/tmp/h", ["firefox"], self.ENV, profil=profil)
        self.assertIn("/run/user/1000/wayland-1", argv)
        tordu = bac_a_sable.wrap_bwrap(
            "/tmp/h", ["firefox"],
            {"XDG_RUNTIME_DIR": "/run/user/1000", "WAYLAND_DISPLAY": "../bus"},
            profil=profil)
        self.assertIn("/run/user/1000/wayland-0", tordu)
        self.assertNotIn("/run/user/1000/bus", tordu)

    def test_selection_noeuds_peripheriques_par_backend(self):
        mtk = _charger_backend("halium-mediatek")
        noeuds = comptes.noeuds_peripheriques(
            {
                "/dev": ["mali0", "ion", "binder", "hwbinder", "vndbinder",
                         "sda", "video0", "mali_piege", "../shadow"],
                "/dev/dma_heap": ["system", "reserved", "../mem"],
            },
            plateforme.regles_acl_gpu(mtk),
        )
        self.assertEqual(noeuds, [
            "/dev/mali0", "/dev/ion", "/dev/dma_heap/reserved",
            "/dev/dma_heap/system", "/dev/binder", "/dev/hwbinder", "/dev/vndbinder",
        ])

    def test_groupes_supplementaires_valides_refuse_root(self):
        self.assertEqual(comptes.groupes_supplementaires_valides([3003, 1003, 3003]), (1003, 3003))
        for interdit in ([0], [-1], [True], [65534], ["3003"]):
            with self.assertRaises(ValueError, msg=repr(interdit)):
                comptes.groupes_supplementaires_valides(interdit)

    @unittest.skipUnless(os.name == "posix", "codebyr-espace-init importe pwd et syslog")
    def test_bureau_actif_lu_par_espace_init(self):
        loader = importlib.machinery.SourceFileLoader("espace_init_test", INIT)
        mod = importlib.util.module_from_spec(
            importlib.util.spec_from_loader("espace_init_test", loader))
        loader.exec_module(mod)
        with tempfile.TemporaryDirectory() as d:
            self.assertEqual(mod._bureau_actif(os.path.join(d, "absent.json")), "GNOME")
            mobile_cfg = os.path.join(BACKENDS, "mainline", "backend.json")
            self.assertEqual(mod._bureau_actif(mobile_cfg), "KDE")


class RegistreEtEmpaquetageMobile(unittest.TestCase):
    """Parité du registre mobile, épinglage APT et propreté des scripts arm64."""

    def test_registre_mobile_parite_complete_avec_bureau(self):
        with open(os.path.join(ETC, "codebyr", "espaces.json"), encoding="utf-8") as f:
            bureau = json.load(f)
        with open(os.path.join(RACINE, "core", "etc", "codebyr", "espaces.json"), encoding="utf-8") as f:
            mobile = json.load(f)
        ids_bureau = [e["id"] for e in bureau["espaces"]]
        ids_mobile = [e["id"] for e in mobile["espaces"]]
        self.assertEqual(ids_mobile, ids_bureau)
        couleurs_bureau = {e["id"]: e["couleur"] for e in bureau["espaces"]}
        par_id = {e["id"]: e for e in mobile["espaces"]}
        for esp_id, esp in par_id.items():
            self.assertEqual(esp["couleur"], couleurs_bureau[esp_id], esp_id)
            self.assertEqual(esp["compte"], "dedie", esp_id)
            self.assertEqual(esp["blindage"], "renforce", esp_id)
            plaf = esp["plafonds"]
            self.assertEqual(comptes.plafonds_valides(plaf["memoire"], plaf["taches"]),
                             (plaf["memoire"], plaf["taches"]), esp_id)
        for sensible in ("banque", "coffre", "jetable"):
            self.assertFalse(par_id[sensible]["audio"], sensible)
            self.assertFalse(par_id[sensible]["gpu"], sensible)
        self.assertEqual(par_id["banque"]["reseau"], {"mode": "liste-blanche", "domaines": []})
        self.assertEqual(par_id["coffre"]["reseau"], {"mode": "coupe"})
        self.assertTrue(par_id["jetable"]["ephemere"])

    def test_epinglage_apt_mobile_n_accepte_que_codebyr_mobile(self):
        with open(os.path.join(RACINE, "core", "etc", "apt", "preferences.d", "codebyr-mobile.pref"), encoding="utf-8") as f:
            texte = f.read()
        self.assertIn('Pin: origin "apt.codebyr.dev"', texte)
        self.assertIn("Pin-Priority: -1", texte)
        self.assertIn("Package: codebyr-mobile-*", texte)
        self.assertIn("Package: codebyr-backend-*", texte)

    def test_empaquetage_mobile_arm64_sans_dependances_x86_ni_crlf(self):
        script = os.path.join(RACINE, "packaging", "build-mobile-deb.sh")
        with open(script, "rb") as f:
            brut = f.read()
        self.assertNotIn(b"\r\n", brut)
        texte = brut.decode("utf-8")
        self.assertIn("Architecture: arm64", texte)
        self.assertIn("VERSION_CODENAME=trixie", texte)
        for x86 in ("intel-microcode", "amd64-microcode", "python3-nautilus",
                    "gnome-shell-extension-dashtodock"):
            self.assertNotIn(x86, texte, x86)
        date = re.compile(r"\b\d{2}/\d{2}/20\d{2}\b")
        for nom in ("codebyr-mobile-core.preinst", "codebyr-mobile-core.postinst",
                    "codebyr-mobile-core.postrm"):
            chemin = os.path.join(RACINE, "packaging", nom)
            with open(chemin, "rb") as f:
                contenu = f.read()
            self.assertNotIn(b"\r\n", contenu, nom)
            self.assertIsNone(date.search(contenu.decode("utf-8")), nom)

    def test_autotest_mobile_verifie_lanceur_et_backend(self):
        self.assertTrue(autotest.analyser_ouverture_mobile(True, True)[0])
        self.assertFalse(autotest.analyser_ouverture_mobile(False, True)[0])
        self.assertFalse(autotest.analyser_ouverture_mobile(True, False)[0])


@unittest.skipUnless(
    sys.platform.startswith("linux")
    and os.environ.get("CODEBYR_TEST_LINUX") == "1"
    and platform.machine().lower() in ("aarch64", "arm64"),
    "frontières réelles Linux aarch64 (CODEBYR_TEST_LINUX=1)",
)
class FrontieresReellesAarch64(unittest.TestCase):
    """Exécute le vrai filtre seccomp aarch64 (mainline + Halium) sur noyau ARM64."""

    def test_tous_les_appels_connus_aarch64_se_resolvent_dans_libseccomp(self):
        import ctypes
        lib = ctypes.CDLL("libseccomp.so.2")
        lib.seccomp_syscall_resolve_name.argtypes = [ctypes.c_char_p]
        lib.seccomp_syscall_resolve_name.restype = ctypes.c_int
        inconnus = [n for n in filtre_syscalls.CONNUS_AARCH64
                    if lib.seccomp_syscall_resolve_name(n.encode("ascii")) < 0]
        self.assertEqual(inconnus, [], "appels non résolus sur aarch64")

    def _executer_sous_filtre(self, profil, code):
        cmd = [sys.executable, "-B", SOURCE_FILTRE]
        if profil != "mainline":
            cmd += ["--profil", profil]
        cmd += ["--", sys.executable, "-B", "-c", code]
        return subprocess.run(cmd, capture_output=True, text=True, timeout=30)

    def test_mainline_aarch64_bloque_ptrace_et_af_packet(self):
        sonde = (
            "import ctypes, errno, socket\n"
            "libc = ctypes.CDLL(None, use_errno=True)\n"
            "libc.ptrace(0, 0, 0, 0)\n"
            "e1 = ctypes.get_errno()\n"
            "try:\n"
            "    socket.socket(socket.AF_PACKET, socket.SOCK_RAW)\n"
            "    e2 = 0\n"
            "except OSError as exc:\n"
            "    e2 = exc.errno\n"
            "print(e1, e2)\n"
        )
        r = self._executer_sous_filtre("mainline", sonde)
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertEqual(r.stdout.strip(), "1 38")  # EPERM=1, ENOSYS=38

    def test_halium_sans_gpu_refuse_tout_ioctl_binder_et_laisse_fionread(self):
        sonde = (
            "import ctypes, fcntl\n"
            "buf = bytearray(64)\n"
            "def essayer(req):\n"
            "    try:\n"
            "        fcntl.ioctl(0, req, buf, True)\n"
            "        return 0\n"
            "    except OSError as exc:\n"
            "        return exc.errno\n"
            "print(essayer(0xc0306201), essayer(0xc0046209), essayer(0x541b))\n"
        )
        r = self._executer_sous_filtre("halium-sans-gpu", sonde)
        self.assertEqual(r.returncode, 0, r.stderr)
        e_rw, e_ver, e_fionread = [int(x) for x in r.stdout.strip().split()]
        self.assertEqual(e_rw, 1)        # EPERM sur BINDER_WRITE_READ
        self.assertEqual(e_ver, 1)       # EPERM sur BINDER_VERSION
        self.assertNotIn(e_fionread, (1, 38))  # FIONREAD passe seccomp

    def test_halium_gpu_bloque_context_mgr_et_freeze_mais_laisse_binder_version(self):
        sonde = (
            "import fcntl\n"
            "buf = bytearray(64)\n"
            "def essayer(req):\n"
            "    try:\n"
            "        fcntl.ioctl(0, req, buf, True)\n"
            "        return 0\n"
            "    except OSError as exc:\n"
            "        return exc.errno\n"
            "print(essayer(0x40046207), essayer(0x400c620e), essayer(0xc0046209))\n"
        )
        r = self._executer_sous_filtre("halium-gpu", sonde)
        self.assertEqual(r.returncode, 0, r.stderr)
        e_mgr, e_freeze, e_ver = [int(x) for x in r.stdout.strip().split()]
        self.assertEqual(e_mgr, 1)       # EPERM sur BINDER_SET_CONTEXT_MGR
        self.assertEqual(e_freeze, 1)    # EPERM sur BINDER_FREEZE
        self.assertNotIn(e_ver, (1, 38))  # BINDER_VERSION passe seccomp (ENOTTY/EBADF)


if __name__ == "__main__":
    unittest.main()
