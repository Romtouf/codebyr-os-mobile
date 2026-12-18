# -*- coding: utf-8 -*-
"""Tests du Jalon 4 — audit matériel universel, compatibilité 4.14 et portage begonia."""
import errno
import importlib.machinery
import importlib.util
import io
import json
import os
import pathlib
import sys
import tempfile
import types
import unittest
from unittest import mock

RACINE = pathlib.Path(__file__).resolve().parent.parent
SCRIPTS_MOBILE = RACINE / "scripts"
if str(SCRIPTS_MOBILE) not in sys.path:
    sys.path.insert(0, str(SCRIPTS_MOBILE))

import analyser_audit  # noqa: E402


def _rapport_complet(**surcharges):
    base = {
        "NOYAU": "4.14.186-perf-g123456",
        "ARCH": "aarch64",
        "MODELE": "Xiaomi Redmi Note 8 Pro",
        "COMPATIBLE": "mediatek,mt6785",
        "CPU_HW": "MT6785",
        "PROP_DEVICE": "begonia",
        "PROP_PLATFORM": "mt6785",
        "KCONFIG_SOURCE": "oui",
        "USERNS_SYSCTL": "1",
        "APPARMOR_ACTIF": "non",
        "DEV_DRI": "aucun",
        "DEV_MALI": "/dev/mali0",
        "DEV_ADRENO": "aucun",
        "DEV_ION": "/dev/ion",
        "DEV_BINDER": "/dev/binder /dev/hwbinder /dev/vndbinder",
        "TEST_UNSHARE_USER": "ok",
        "TEST_UNSHARE_NET": "ok",
        "TEST_BWRAP": "ok",
        "TEST_SETFACL": "ok",
        "CONFIG_ANDROID_PARANOID_NETWORK": "y",
    }
    for opt in analyser_audit.OBLIGATOIRES:
        base[opt] = "y"
    for opt in analyser_audit.RECOMMANDEES:
        base[opt] = "n"
    base.update(surcharges)
    return base


def _charger_espace_init():
    chemin = RACINE / "core" / "usr" / "lib" / "codebyr" / "codebyr-espace-init"
    faux = {}
    if "pwd" not in sys.modules:
        faux["pwd"] = types.ModuleType("pwd")
    if "syslog" not in sys.modules:
        m_syslog = types.ModuleType("syslog")
        m_syslog.LOG_INFO = 6
        m_syslog.syslog = lambda *_a, **_kw: None
        faux["syslog"] = m_syslog
    with mock.patch.dict(sys.modules, faux):
        loader = importlib.machinery.SourceFileLoader("codebyr_espace_init_test", str(chemin))
        spec = importlib.util.spec_from_loader(loader.name, loader)
        mod = importlib.util.module_from_spec(spec)
        loader.exec_module(mod)
        return mod


class TestAnalyseurAuditMateriel(unittest.TestCase):
    def test_detection_backends_multi_soc(self):
        # 1. MediaTek Halium (begonia / Mali + Binder)
        self.assertEqual(
            analyser_audit.detecter_backend(_rapport_complet()),
            "halium-mediatek",
        )
        # 2. Snapdragon mainline (DRI sans Binder -> mainline-snapdragon)
        self.assertEqual(
            analyser_audit.detecter_backend({
                "DEV_DRI": "/dev/dri/renderD128",
                "DEV_MALI": "aucun",
                "DEV_ADRENO": "aucun",
                "DEV_BINDER": "aucun",
                "COMPATIBLE": "qcom,sdm845-oneplus-enchilada",
            }),
            "mainline-snapdragon",
        )
        # 3. Snapdragon Halium (Adreno kgsl + Binder)
        self.assertEqual(
            analyser_audit.detecter_backend({
                "DEV_DRI": "aucun",
                "DEV_MALI": "aucun",
                "DEV_ADRENO": "/dev/kgsl-3d0",
                "DEV_BINDER": "/dev/binder /dev/hwbinder",
                "COMPATIBLE": "qcom,sm8250",
            }),
            "halium-snapdragon",
        )
        # 4. QEMU / mainline générique
        self.assertEqual(
            analyser_audit.detecter_backend({
                "DEV_DRI": "/dev/dri/card0 /dev/dri/renderD128",
                "DEV_BINDER": "aucun",
            }),
            "mainline",
        )

    def test_begonia_414_pret_avec_limites_honnetes(self):
        res = analyser_audit.analyser(_rapport_complet())
        self.assertEqual(res["backend_recommande"], "halium-mediatek")
        self.assertTrue(res["pret_pour_blindage"])
        self.assertEqual(res["blocages"], [])
        limites_txt = "\n".join(res["limites"])
        self.assertIn("Landlock ABI 6", limites_txt)
        self.assertIn("pidfd_open", limites_txt)
        self.assertIn("CONFIG_ANDROID_PARANOID_NETWORK", limites_txt)
        self.assertIn("AppArmor", limites_txt)

    def test_echec_ferme_si_option_ou_sonde_bloquee(self):
        rapport = _rapport_complet(
            CONFIG_USER_NS="n",
            CONFIG_NF_TABLES="n",
            USERNS_SYSCTL="0",
            TEST_UNSHARE_USER="echec",
            TEST_UNSHARE_NET="echec",
            TEST_BWRAP="echec",
            TEST_SETFACL="echec",
        )
        res = analyser_audit.analyser(rapport)
        self.assertFalse(res["pret_pour_blindage"])
        self.assertIn("CONFIG_USER_NS=y", res["defconfig_manquants"])
        self.assertIn("CONFIG_NF_TABLES=y", res["defconfig_manquants"])
        blocages_txt = "\n".join(res["blocages"])
        self.assertIn("unprivileged_userns_clone=0", blocages_txt)
        self.assertIn("unshare --user", blocages_txt)
        self.assertIn("unshare --net", blocages_txt)
        self.assertIn("bubblewrap", blocages_txt)
        self.assertIn("setfacl", blocages_txt)

    def test_echec_ferme_architecture_non_arm64(self):
        res = analyser_audit.analyser(_rapport_complet(ARCH="armv7l"))
        self.assertFalse(res["pret_pour_blindage"])
        self.assertTrue(any("aarch64" in b for b in res["blocages"]))

    def test_cli_json_et_code_retour(self):
        contenu = "\n".join(f"{k}={v}" for k, v in _rapport_complet().items())
        with tempfile.NamedTemporaryFile("w", encoding="utf-8", delete=False) as f:
            f.write(contenu)
            chemin_ok = f.name
        try:
            buf = io.StringIO()
            with mock.patch("sys.stdout", buf):
                rc = analyser_audit.main([chemin_ok, "--json"])
            self.assertEqual(rc, 0)
            donnees = json.loads(buf.getvalue())
            self.assertEqual(donnees["backend_recommande"], "halium-mediatek")
            self.assertTrue(donnees["pret_pour_blindage"])
        finally:
            os.unlink(chemin_ok)

        mauvais = _rapport_complet(CONFIG_SECCOMP_FILTER="n")
        contenu_ko = "\n".join(f"{k}={v}" for k, v in mauvais.items())
        with tempfile.NamedTemporaryFile("w", encoding="utf-8", delete=False) as f:
            f.write(contenu_ko)
            chemin_ko = f.name
        try:
            buf = io.StringIO()
            with mock.patch("sys.stdout", buf):
                rc = analyser_audit.main([chemin_ko])
            self.assertEqual(rc, 1)
            self.assertIn("NON (blocages noyau)", buf.getvalue())
            self.assertIn("CONFIG_SECCOMP_FILTER=y", buf.getvalue())
        finally:
            os.unlink(chemin_ko)


class TestRepliPidfdOpenLinux414(unittest.TestCase):
    """Vérifie le repli Linux < 5.3 dans codebyr-espace-init sans casser --die-with-parent."""

    def test_repli_enosys_retourne_code_sortie_fils(self):
        mod = _charger_espace_init()

        class FauxProc:
            pid = 4242
            returncode = None

            def __init__(self):
                self.appels = 0

            def poll(self):
                self.appels += 1
                if self.appels >= 2:
                    self.returncode = 7
                    return 7
                return None

        class FauxClient:
            def recv(self, _n):
                return b"x"

        proc = FauxProc()
        client = FauxClient()
        with mock.patch.object(mod.os, "pidfd_open", side_effect=OSError(errno.ENOSYS, "ENOSYS"), create=True):
            with mock.patch.object(mod.select, "select", return_value=([], [], [])):
                self.assertEqual(mod.attendre(proc, client), 7)

    def test_repli_enosys_detecte_deconnexion_lanceur(self):
        mod = _charger_espace_init()

        class FauxProc:
            pid = 4242
            returncode = None

            def poll(self):
                return None

        class FauxClient:
            def recv(self, _n):
                return b""

        proc = FauxProc()
        client = FauxClient()
        with mock.patch.object(mod.os, "pidfd_open", side_effect=OSError(errno.ENOSYS, "ENOSYS"), create=True):
            with mock.patch.object(mod.select, "select", return_value=([client], [], [])):
                self.assertIsNone(mod.attendre(proc, client))

    def test_autre_oserror_non_avalee(self):
        mod = _charger_espace_init()

        class FauxProc:
            pid = 4242

        with mock.patch.object(mod.os, "pidfd_open", side_effect=OSError(errno.EMFILE, "EMFILE"), create=True):
            with self.assertRaises(OSError) as ctx:
                mod.attendre(FauxProc(), object())
            self.assertEqual(ctx.exception.errno, errno.EMFILE)


class TestBackendHaliumMediatekEtBegonia(unittest.TestCase):
    def test_audit_materiel_non_destructif(self):
        script = (SCRIPTS_MOBILE / "audit-materiel.sh").read_text(encoding="utf-8")
        self.assertTrue(script.startswith("#!/bin/sh\n"))
        for motif_dangereux in ("fastboot", "mkfs", "dd if=", "rm -rf /"):
            self.assertNotIn(motif_dangereux, script)
        for sonde in ('sonder_dev "MALI"', 'sonder_dev "ADRENO"', 'sonder_dev "DRI"', 'sonder_dev "BINDER"', "TEST_UNSHARE_USER", "TEST_SETFACL"):
            self.assertIn(sonde, script)

    def test_regles_udev_mali_verrouillees_0660(self):
        udev = (RACINE / "backends" / "halium-mediatek" / "udev-99-codebyr-mali.rules").read_text(encoding="utf-8")
        regles = "\n".join(l for l in udev.splitlines() if l.strip() and not l.lstrip().startswith("#"))
        self.assertNotIn("0666", regles)
        self.assertIn('KERNEL=="mali[0-9]*"', regles)
        self.assertIn('KERNEL=="ion"', regles)
        self.assertIn('GROUP="1003"', regles)
        self.assertIn('MODE="0660"', regles)

    def test_sysusers_halium_android(self):
        sysusers = (RACINE / "backends" / "halium-mediatek" / "sysusers-halium-android.conf").read_text(encoding="utf-8")
        self.assertIn("g aid_graphics 1003", sysusers)
        self.assertIn("g aid_inet 3003", sysusers)
        self.assertNotRegex(sysusers, r"\bg\s+\S+\s+0\b")

    def test_session_halium_wayland_pur_echec_ferme(self):
        sess = (RACINE / "backends" / "halium-mediatek" / "session-halium-wayland.sh").read_text(encoding="utf-8")
        self.assertTrue(sess.startswith("#!/bin/sh\n"))
        self.assertNotIn("--xwayland", sess)
        self.assertIn("kwin_wayland", sess)
        self.assertIn("--socket wayland-0", sess)
        self.assertIn("phoc-hwcomposer.ini", sess)
        self.assertIn("--greeter", sess)
        self.assertIn("--nested-kwin", sess)
        self.assertIn("codebyr-hwc", sess)
        self.assertIn("exit 1", sess)
        phoc_ini = (RACINE / "backends" / "halium-mediatek" / "phoc-hwcomposer.ini").read_text(encoding="utf-8")
        self.assertIn("xwayland = false", phoc_ini)
        pref = (RACINE / "backends" / "halium-mediatek" / "apt-halium.pref").read_text(encoding="utf-8")
        self.assertIn("Pin: release o=Droidian", pref)
        self.assertIn("Pin-Priority: 100", pref)
        self.assertIn("Package: bubblewrap\nPin: version *+codebyrhalium*\nPin-Priority: 1001", pref)
        self.assertIn("Package: libhybris-common1\nPin: version *+codebyrtrixie*\nPin-Priority: 1001", pref)
        bwrap_sh = (RACINE / "packaging" / "build-bubblewrap-halium.sh").read_text(encoding="utf-8")
        self.assertIn("-Dassume_kernel=4.14.0", bwrap_sh)
        self.assertIn("0.12.0-1~deb13u1", bwrap_sh)
        hyb_sh = (RACINE / "packaging" / "build-libhybris-halium.sh").read_text(encoding="utf-8")
        self.assertIn("linker/q.so", hyb_sh)
        self.assertIn("EGL_PLATFORM=hwcomposer", sess)
        hal_pkgs = (RACINE / "backends" / "halium-mediatek" / "halium-packages.list").read_text(encoding="utf-8")
        for requis in ("lxc-android", "libhybris", "libqt6gui6-gles", "phoc", "ofono-binder-plugin", "ofono2mm", "bluebinder"):
            self.assertIn(requis, hal_pkgs)
        self.assertNotIn("droidian-quirks-hybris-gl", "\n".join(l for l in hal_pkgs.splitlines() if not l.lstrip().startswith("#")))
        self.assertTrue((RACINE / "backends" / "halium-mediatek" / "droidian-archive-keyring.asc").is_file())

    def test_profil_begonia_et_fragment_defconfig_complets(self):
        begonia = RACINE / "devices" / "begonia"
        profil = json.loads((begonia / "device.json").read_text(encoding="utf-8"))
        self.assertEqual(profil["codename"], "begonia")
        self.assertEqual(profil["backend"], "halium-mediatek")
        self.assertEqual(profil["architecture"], "arm64")

        frag_path = RACINE / profil["noyau"]["defconfig_fragment"]
        patch_path = RACINE / profil["noyau"]["defconfig_patch"]
        self.assertTrue(frag_path.is_file())
        self.assertTrue(patch_path.is_file())

        frag = frag_path.read_text(encoding="utf-8")
        patch = patch_path.read_text(encoding="utf-8")
        for opt in analyser_audit.OBLIGATOIRES:
            self.assertIn(f"{opt}=y", frag, f"{opt} absent du fragment begonia")
            self.assertIn(f"+{opt}=y", patch, f"{opt} absent du patch defconfig begonia")
        self.assertIn("arch/arm64/configs/begonia_user_defconfig", patch)

    def test_scripts_begonia_chroot_et_installeur_surs(self):
        begonia = RACINE / "devices" / "begonia"
        chroot_sh = (begonia / "tester-chroot-trixie.sh").read_text(encoding="utf-8")
        self.assertTrue(chroot_sh.startswith("#!/bin/sh\n"))
        self.assertIn("trap demonter EXIT INT TERM", chroot_sh)
        self.assertIn("verifier-isolation", chroot_sh)
        self.assertIn("halium-sans-gpu", chroot_sh)
        self.assertIn("0xc0306201", chroot_sh)
        self.assertNotIn("/dev/block", chroot_sh)

        inst_sh = (begonia / "installer-halium.sh").read_text(encoding="utf-8")
        self.assertIn("INSTALLER_USERDATA=0", inst_sh)
        self.assertIn('!= "begonia"', inst_sh)
        self.assertIn("/data/rootfs.img.avant-codebyr", inst_sh)
        self.assertIn("sha256sum", inst_sh)

    def test_build_rootfs_gere_halium_sans_ouvrir_invite(self):
        build_sh = (SCRIPTS_MOBILE / "build-rootfs.sh").read_text(encoding="utf-8")
        self.assertIn("--halium-repo", build_sh)
        self.assertIn('BACKEND_TYPE" = "halium"', build_sh)
        self.assertIn("systemd-sysusers", build_sh)
        self.assertIn("usermod -aG \"$grp\" mobile", build_sh)
        bloc_halium = build_sh.split("# 8b.", 1)[1].split("# 9.", 1)[0]
        self.assertNotIn("invite", bloc_halium)
        self.assertIn("codebyr-halium-mobile.desktop", build_sh)
        self.assertIn("CompositorCommand=/usr/lib/codebyr/session-halium-wayland --greeter", build_sh)
        self.assertIn("device-overlay", build_sh)
        self.assertIn("codebyr-audit-materiel", build_sh)

    def test_overlay_begonia_wifi_et_preparer_boot_halium(self):
        import gzip
        import struct
        import tempfile

        begonia = RACINE / "devices" / "begonia"
        wifi_sh = (begonia / "overlay" / "usr" / "libexec" / "codebyr-begonia-wifi").read_text(encoding="utf-8")
        self.assertIn("/dev/wmtWifi", wifi_sh)
        self.assertIn("vendor.mtk.nvram.ready", wifi_sh)
        wifi_svc = (begonia / "overlay" / "etc" / "systemd" / "system" / "codebyr-begonia-wifi.service").read_text(encoding="utf-8")
        self.assertIn("After=lxc@android.service", wifi_svc)

        spec = importlib.util.spec_from_file_location(
            "preparer_boot_halium", begonia / "preparer-boot-halium.py"
        )
        mod = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(mod)

        # Construire une image Android boot v2 synthétique avec deux archives CPIO.
        script_v1 = b"#!/bin/sh\necho old\n"
        script_v2 = (
            b"#!/bin/sh\n"
            b"\tif [ -n \"$vg\" ] && [ -e \"/dev/$vg/rootfs\" ]; then\n"
            b"\t\t_syspart=\"/dev/$vg/rootfs\"\n"
            b"\tfi\n"
        )
        raw_cpio = (
            mod.construire_archive_cpio_surcharge("scripts/halium", script_v1)
            + mod.construire_archive_cpio_surcharge("scripts/halium", script_v2)
        )
        ramdisk = gzip.compress(raw_cpio)
        kernel = b"KERN" * 256
        dtb = b"DTB0" * 64
        psize = 2048
        hdr = bytearray(psize)
        hdr[:8] = b"ANDROID!"
        struct.pack_into(
            "<10I", hdr, 8,
            len(kernel), 0x40080000, len(ramdisk), 0x47c80000,
            0, 0, 0, psize, 2, 0,
        )
        struct.pack_into("<IQIIQ", hdr, 1632, 0, 0, 1660, len(dtb), 0x4bc80000)

        def pad(b):
            return b + b"\x00" * (mod.aligner(len(b), psize) - len(b))

        img = bytes(hdr) + pad(kernel) + pad(ramdisk) + pad(dtb)
        with tempfile.TemporaryDirectory() as tmp:
            entree = pathlib.Path(tmp) / "boot-in.img"
            sortie = pathlib.Path(tmp) / "boot-out.img"
            entree.write_bytes(img)
            res = mod.preparer_boot(entree, sortie)
            self.assertGreater(res["taille_octets"], psize)
            verif = mod.analyser_entete_v2(sortie.read_bytes())
            self.assertEqual(verif["kernel"], kernel)
            self.assertEqual(verif["dtb"], dtb)
            final_sh, _ = mod.extraire_dernier_fichier_cpio(
                gzip.decompress(verif["ramdisk"]), "scripts/halium"
            )
            txt = final_sh.decode("utf-8")
            self.assertIn("if [ -e /tmpmnt/rootfs.img ]; then", txt)
            self.assertIn('_syspart=""', txt)
            self.assertIn('elif [ -n "$vg" ] && [ -e "/dev/$vg/rootfs" ]; then', txt)

    def test_coeur_independant_du_materiel_begonia(self):
        dossiers = [
            RACINE / "core",
            RACINE / "shell",
        ]
        interdits = ("begonia", "mt6785", "helio")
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
