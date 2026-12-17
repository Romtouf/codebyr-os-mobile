# -*- coding: utf-8 -*-
"""Codebyr OS Mobile — tests du Jalon 2 (QEMU arm64, Plasma Mobile, anti-usurpation UID)."""
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import unittest

from outils import LIB, RACINE  # noqa: F401

SHELL = os.path.join(RACINE, "shell")
sys.path.insert(0, os.path.join(SHELL, "lib"))
import identite_mobile  # noqa: E402

KWIN_JS = os.path.join(SHELL, "kwin", "codebyr-mobile-espaces", "contents", "code", "main.js")
PLASMA_INIT_JS = os.path.join(SHELL, "plasma", "90-codebyr-mobile.js")
BANDEAU_QML = os.path.join(SHELL, "plasma", "plasmoids", "org.codebyr.mobile.bandeau",
                           "contents", "ui", "main.qml")
SCEAU_QML = os.path.join(SHELL, "qml", "Sceau.qml")
SCEAU_BIN = os.path.join(SHELL, "bin", "codebyr-mobile-sceau")


def _espaces_test():
    with open(os.path.join(RACINE, "core", "etc", "codebyr", "espaces.json"), encoding="utf-8") as f:
        return {e["id"]: e for e in json.load(f)["espaces"]}


class IdentiteMobileAntiUsurpation(unittest.TestCase):
    """L'Espace d'une fenêtre est garanti par l'UID noyau, jamais par son titre."""

    def test_resolution_par_uid_noyau_pour_banque_coffre_jetable(self):
        espaces = _espaces_test()
        comptes_simules = {
            997: "cbyr-1000-banque",
            996: "cbyr-1000-coffre",
            995: "cbyr-1000-jetable",
            1000: "mobile",
        }
        status_simules = {
            4201: (997, 1),
            4202: (996, 1),
            4203: (995, 1),
            4204: (1000, 1),
        }
        res_banque = identite_mobile.resoudre_pid(
            4201, uid_bureau=1000, espaces_map=espaces,
            lecteur_status=lambda p: status_simules.get(p, (None, None)),
            lecteur_compte=comptes_simules.get)
        self.assertTrue(res_banque["est_espace"])
        self.assertEqual(res_banque["id"], "banque")
        self.assertEqual(res_banque["couleur"], "#2FA36B")
        self.assertEqual(res_banque["verifie"], "uid")
        self.assertTrue(res_banque["liste_blanche"])
        self.assertFalse(res_banque["audio"])
        self.assertFalse(res_banque["gpu"])

        res_coffre = identite_mobile.resoudre_pid(
            4202, uid_bureau=1000, espaces_map=espaces,
            lecteur_status=lambda p: status_simules.get(p, (None, None)),
            lecteur_compte=comptes_simules.get)
        self.assertTrue(res_coffre["hors_ligne"])
        self.assertEqual(res_coffre["couleur"], "#E65CAE")

        res_hote = identite_mobile.resoudre_pid(
            4204, uid_bureau=1000, espaces_map=espaces, rundir="",
            lecteur_status=lambda p: status_simules.get(p, (None, None)),
            lecteur_compte=comptes_simules.get)
        self.assertFalse(res_hote["est_espace"])
        self.assertEqual(res_hote["verifie"], "hote")

    def test_jetable_ne_peut_pas_usurper_banque_par_env_ni_marqueur(self):
        espaces = _espaces_test()
        with tempfile.TemporaryDirectory() as rundir:
            with open(os.path.join(rundir, "pid-5000"), "w", encoding="utf-8") as f:
                f.write("banque")
            with open(os.path.join(rundir, "birth-5000"), "w", encoding="ascii") as f:
                f.write("123456")
            ancien = os.environ.get("CODEBYR_ESPACE")
            os.environ["CODEBYR_ESPACE"] = "banque"
            try:
                res = identite_mobile.resoudre_pid(
                    5000, uid_bureau=1000, espaces_map=espaces, rundir=rundir,
                    lecteur_status=lambda _p: (995, 1),
                    lecteur_compte=lambda u: "cbyr-1000-jetable" if u == 995 else "mobile")
            finally:
                if ancien is None:
                    os.environ.pop("CODEBYR_ESPACE", None)
                else:
                    os.environ["CODEBYR_ESPACE"] = ancien
        self.assertEqual(res["id"], "jetable")
        self.assertEqual(res["verifie"], "uid")
        self.assertEqual(res["couleur"], "#E25551")

    def test_compte_espace_autre_utilisateur_jamais_classe_hote(self):
        res = identite_mobile.resoudre_pid(
            6000, uid_bureau=1000, espaces_map=_espaces_test(),
            lecteur_status=lambda _p: (991, 1),
            lecteur_compte=lambda _u: "cbyr-1001-banque")
        self.assertTrue(res["est_espace"])
        self.assertEqual(res["verifie"], "uid-autre")

    def test_repli_filiation_invite_verifie_date_de_naissance_noyau(self):
        espaces = _espaces_test()
        with tempfile.TemporaryDirectory() as tmp:
            proc = os.path.join(tmp, "proc")
            rundir = os.path.join(tmp, "run")
            os.makedirs(os.path.join(proc, "200"))
            os.makedirs(os.path.join(proc, "201"))
            os.makedirs(rundir)
            with open(os.path.join(proc, "200", "status"), "w", encoding="utf-8") as f:
                f.write("Name:\tbwrap\nUid:\t1000\t1000\t1000\t1000\nPPid:\t1\n")
            with open(os.path.join(proc, "200", "stat"), "w", encoding="utf-8") as f:
                f.write("200 (bwrap) S " + " ".join(["0"] * 18) + " 987654 0 0\n")
            with open(os.path.join(proc, "201", "status"), "w", encoding="utf-8") as f:
                f.write("Name:\tfirefox\nUid:\t1000\t1000\t1000\t1000\nPPid:\t200\n")
            with open(os.path.join(rundir, "pid-200"), "w", encoding="utf-8") as f:
                f.write("navigation")
            with open(os.path.join(rundir, "birth-200"), "w", encoding="ascii") as f:
                f.write("987654")
            res = identite_mobile.resoudre_pid(
                201, uid_bureau=1000, espaces_map=espaces,
                rundir=rundir, proc_racine=proc,
                lecteur_compte=lambda _u: "invite")
            self.assertTrue(res["est_espace"])
            self.assertEqual(res["id"], "navigation")
            self.assertEqual(res["verifie"], "filiation")

            # PID réutilisé avec une autre date de naissance : refusé.
            with open(os.path.join(rundir, "birth-200"), "w", encoding="ascii") as f:
                f.write("111111")
            res_reutilise = identite_mobile.resoudre_pid(
                201, uid_bureau=1000, espaces_map=espaces,
                rundir=rundir, proc_racine=proc,
                lecteur_compte=lambda _u: "invite")
            self.assertFalse(res_reutilise["est_espace"])

    def test_appelant_autorise_refuse_les_comptes_d_espaces(self):
        self.assertTrue(identite_mobile.appelant_autorise(1000, 1000, lambda _u: "mobile"))
        self.assertFalse(identite_mobile.appelant_autorise(997, 1000, lambda _u: "cbyr-1000-jetable"))
        self.assertFalse(identite_mobile.appelant_autorise(1001, 1000, lambda _u: "autre"))
        self.assertFalse(identite_mobile.appelant_autorise(0, 1000, lambda _u: "root"))

    def test_couleur_mal_formee_ramenee_au_repli(self):
        self.assertEqual(identite_mobile.couleur_sure("#2FA36B"), "#2FA36B")
        for mauvais in ("#2FA36B; red", "red", "#12345", None, ""):
            self.assertEqual(identite_mobile.couleur_sure(mauvais), identite_mobile.COULEUR_REPLI)


class ScriptKWinEtShellAndroid(unittest.TestCase):
    """Anti-usurpation KWin Wayland, ergonomie Android et clavier AZERTY."""

    def test_script_kwin_ne_lit_jamais_titre_ni_classe_application(self):
        with open(KWIN_JS, encoding="utf-8") as f:
            code = f.read()
        for interdit in (".caption", ".resourceName", ".resourceClass", ".desktopFileName"):
            self.assertNotIn(interdit, code, interdit)
        self.assertIn("win.pid", code)
        self.assertIn("win.fullScreen = false", code)

    @unittest.skipUnless(shutil.which("node"), "Node.js requis")
    def test_script_kwin_refuse_plein_ecran_sur_espace_et_l_autorise_sur_hote(self):
        with open(KWIN_JS, encoding="utf-8") as f:
            code = f.read()
        banc = r"""
const signals = { added: [], activated: [], removed: [] };
const workspace = {
    activeWindow: null,
    windowAdded: { connect: fn => signals.added.push(fn) },
    windowActivated: { connect: fn => signals.activated.push(fn) },
    windowRemoved: { connect: fn => signals.removed.push(fn) },
    windowList: () => [],
};
const appels = [];
function callDBus(service, path, iface, method, ...args) {
    appels.push({ method, pid: args[0] });
    const cb = args[args.length - 1];
    if (typeof cb === 'function') {
        const est = args[0] === 7001;
        cb(JSON.stringify({ est_espace: est, id: est ? 'banque' : '' }));
    }
}
""" + code + r"""
function creerFenetre(pid, id) {
    const fsCbs = [];
    return {
        pid, internalId: id, fullScreen: false,
        fullScreenChanged: { connect: fn => fsCbs.push(fn) },
        demanderPleinEcran() { this.fullScreen = true; fsCbs.forEach(fn => fn()); },
    };
}
const fEspace = creerFenetre(7001, 'win-banque');
const fHote = creerFenetre(7002, 'win-hote');
signals.added.forEach(fn => { fn(fEspace); fn(fHote); });
fEspace.demanderPleinEcran();
fHote.demanderPleinEcran();
console.log(JSON.stringify({ espaceFS: fEspace.fullScreen, hoteFS: fHote.fullScreen, appels }));
"""
        r = subprocess.run(["node", "-e", banc], capture_output=True, text=True, timeout=20)
        self.assertEqual(r.returncode, 0, r.stderr)
        res = json.loads(r.stdout)
        self.assertFalse(res["espaceFS"], "un Espace isolé ne doit jamais passer en plein écran")
        self.assertTrue(res["hoteFS"], "une fenêtre hôte conserve le plein écran")

    @unittest.skipUnless(shutil.which("node"), "Node.js requis")
    def test_script_plasma_mobile_pose_fond_et_bandeau_sans_doublon(self):
        with open(PLASMA_INIT_JS, encoding="utf-8") as f:
            code = f.read()
        banc = r"""
const ajouts = [];
const configs = [];
const panneauHaut = {
    location: 'top',
    widgetIds: [],
    widgetById: () => null,
    addWidget(type) { ajouts.push(type); this.widgetIds.push(1); this.widgetById = () => ({ type }); },
};
const bureau = {
    wallpaperPlugin: '',
    currentConfigGroup: [],
    writeConfig(k, v) { configs.push([k, v]); },
};
function desktops() { return [bureau]; }
function panels() { return [panneauHaut]; }
(function() { """ + code + r""" })();
(function() { """ + code + r""" })();
console.log(JSON.stringify({ ajouts, configs }));
"""
        r = subprocess.run(["node", "-e", banc], capture_output=True, text=True, timeout=20)
        self.assertEqual(r.returncode, 0, r.stderr)
        res = json.loads(r.stdout)
        self.assertEqual(res["ajouts"], ["org.codebyr.mobile.bandeau"])
        self.assertIn(["Image", "/usr/share/backgrounds/codebyr/luma-copper-dusk.svg"], res["configs"])
        self.assertIn(["showFavoritesBarBackground", True], res["configs"])
        self.assertIn(["showFavoritesAppLabels", False], res["configs"])

    def test_ergonomie_android_gestes_dock_et_azerty(self):
        with open(os.path.join(SHELL, "etc", "xdg", "plasmamobilerc"), encoding="utf-8") as f:
            pm = f.read()
        self.assertIn("navigationPanelEnabled=false", pm)
        self.assertIn("gesturePanelEnabled=true", pm)

        with open(os.path.join(SHELL, "etc", "xdg", "codebyr-mobile-layout.json"), encoding="utf-8") as f:
            layout = json.load(f)
        self.assertEqual(layout["disposition"], "luma-linux")
        self.assertEqual(layout["clavier"]["disposition"], "azerty")
        self.assertIn("io.codebyr.MobileSceau.desktop", layout["dock_bas"])
        self.assertIn("firefox-esr.desktop", layout["dock_bas"])
        self.assertNotIn("lomiri", json.dumps(layout).lower())

        with open(os.path.join(SHELL, "glib-schemas", "95_codebyr_mobile_keyboard.gschema.override"),
                  encoding="utf-8") as f:
            maliit = f.read()
        self.assertIn("active-language='fr'", maliit)

        with open(os.path.join(SHELL, "etc", "xdg", "kwinrc"), encoding="utf-8") as f:
            kwinrc = f.read()
        self.assertIn("codebyr-mobile-espacesEnabled=true", kwinrc)

        with open(os.path.join(SHELL, "applications", "io.codebyr.MobileSceau.desktop"),
                  encoding="utf-8") as f:
            desktop = f.read()
        self.assertIn("Name=Codebyr Seal", desktop)
        self.assertIn("Name[fr]=Sceau Codebyr", desktop)

    def test_sceau_cli_refuse_identifiant_invalide(self):
        env = dict(os.environ, CODEBYR_LIB=LIB, CODEBYR_MOBILE_LIB=os.path.join(SHELL, "lib"))
        r = subprocess.run([sys.executable, "-B", SCEAU_BIN, "--ouvrir", "../banque"],
                           env=env, capture_output=True, text=True, timeout=20)
        self.assertEqual(r.returncode, 2)


class ChaineImageQemuEtEmpaquetageShell(unittest.TestCase):
    """Recette mmdebstrap reproductible, profil QEMU et paquet codebyr-mobile-shell."""

    def test_profil_qemu_arm64_vertical_et_durci(self):
        with open(os.path.join(RACINE, "devices", "qemu-arm64", "device.json"), encoding="utf-8") as f:
            dev = json.load(f)
        self.assertEqual(dev["architecture"], "arm64")
        self.assertEqual(dev["backend"], "mainline")
        self.assertLess(dev["ecran"]["largeur"], dev["ecran"]["hauteur"])
        cmdline = dev["noyau"]["cmdline"]
        for option in ("apparmor=1", "slab_nomerge", "page_alloc.shuffle=1",
                       "init_on_alloc=1", "init_on_free=1"):
            self.assertIn(option, cmdline, option)

    def test_core_packages_sans_dependance_soc_ni_x86(self):
        with open(os.path.join(RACINE, "core", "packages.list"), encoding="utf-8") as f:
            contenu = f.read().lower()
        for interdit in ("intel-microcode", "amd64-microcode", "mesa", "libhybris",
                         "halium", "lomiri", "ofono", "modemmanager"):
            self.assertNotIn(interdit, contenu, interdit)
        for requis in ("plasma-mobile", "kwin-wayland", "maliit-keyboard",
                       "breeze", "breeze-icon-theme", "fonts-inter",
                       "qt6-svg-plugins", "qml6-module-qtquick-controls",
                       "qml6-module-qtquick-layouts",
                       "firefox-esr-mobile-config", "keepassxc-minimal",
                       "wpasupplicant", "iw", "rfkill", "wireless-regdb",
                       "dnsmasq-base", "iptables", "wireguard-tools",
                       "systemd-timesyncd", "alsa-ucm-conf", "pipewire-alsa",
                       "callaudiod", "libspa-0.2-libcamera", "gstreamer1.0-libav",
                       "mobile-broadband-provider-info", "mmsd-tng",
                       "iio-sensor-proxy", "feedbackd", "geoclue-2.0", "libnfc-bin",
                       "udisks2", "kio-extras", "exfatprogs", "dosfstools", "ntfs-3g",
                       "plasma-discover", "plasma-discover-backend-flatpak",
                       "upower", "bluez", "bluedevil", "libspa-0.2-bluetooth",
                       "kclock", "plasma-phonebook", "calindori", "kweather",
                       "krecorder", "elisa", "gnome-snapshot", "keysmith",
                       "hunspell-fr", "bubblewrap", "libseccomp2", "apparmor", "nftables"):
            self.assertIn(requis, contenu, requis)
        with open(os.path.join(RACINE, "packaging", "codebyr-mobile-core.postinst"), encoding="utf-8") as f:
            self.assertIn("flathub.flatpakrepo", f.read())
        with open(os.path.join(RACINE, "core", "etc", "geoclue", "conf.d", "90-codebyr-mobile.conf"), encoding="utf-8") as f:
            geo = f.read()
        self.assertIn("[wifi]\nenable=false", geo)
        self.assertIn("[modem-gps]\nenable=true", geo)
        with open(os.path.join(RACINE, "core", "etc", "NetworkManager", "dispatcher.d", "90-codebyr-hotspot"), encoding="utf-8") as f:
            hs = f.read()
        self.assertIn("codebyr-hotspot:", hs)
        self.assertIn("udp dport 67", hs)
        self.assertIn("retirer_regles", hs)

    def test_scripts_build_reproductibles_et_sans_chemin_tmp_fixe(self):
        with open(os.path.join(RACINE, "scripts", "build-rootfs.sh"), encoding="utf-8") as f:
            script = f.read()
        self.assertIn("mmdebstrap", script)
        self.assertIn("--architectures=arm64", script)
        self.assertIn('APT::Install-Recommends "false"', script)
        self.assertIn("SOURCE_DATE_EPOCH", script)
        self.assertIn("SHA256SUMS", script)
        self.assertNotIn("/tmp/codebyr-stage-debs", script)

        with open(os.path.join(RACINE, "packaging", "build-mobile-deb.sh"), encoding="utf-8") as f:
            deb_script = f.read()
        self.assertIn("Package: codebyr-mobile-shell", deb_script)
        self.assertIn("codebyr-shell-identite", deb_script)
        self.assertIn("codebyr-mobile-espaces", deb_script)
        self.assertIn("org.codebyr.mobile.bandeau", deb_script)

    def test_session_wayland_pure_sans_xwayland_ni_autologin_global(self):
        with open(os.path.join(SHELL, "bin", "codebyr-mobile-session"), encoding="utf-8") as f:
            sess = f.read()
        self.assertNotIn("--xwayland", "\n".join(l for l in sess.splitlines() if not l.lstrip().startswith("#")))
        self.assertIn("startplasma-wayland --inputmethod maliit-keyboard", sess)
        with open(os.path.join(SHELL, "wayland-sessions", "codebyr-mobile.desktop"), encoding="utf-8") as f:
            desktop = f.read()
        self.assertIn("/usr/bin/codebyr-mobile-session", desktop)
        with open(os.path.join(SHELL, "etc", "sddm.conf.d", "10-codebyr-mobile.conf"), encoding="utf-8") as f:
            sddm = f.read()
        self.assertNotIn("[Autologin]", sddm)
        self.assertIn("[Theme]", sddm)
        self.assertIn("Current=codebyr-mobile", sddm)
        with open(os.path.join(SHELL, "systemd", "plasma-kwin_wayland-no-xwayland.conf"), encoding="utf-8") as f:
            dropin = f.read()
        self.assertIn("ExecStart=\nExecStart=/usr/bin/kwin_wayland_wrapper", dropin)
        self.assertNotIn("--xwayland", "\n".join(l for l in dropin.splitlines() if not l.lstrip().startswith("#")))
        with open(os.path.join(SHELL, "etc", "xdg", "ksplashrc"), encoding="utf-8") as f:
            self.assertIn("Engine=none", f.read())
        with open(os.path.join(RACINE, "packaging", "build-mobile-deb.sh"), encoding="utf-8") as f:
            deb = f.read()
        for unite_x11 in ("plasma-gmenudbusmenuproxy.service", "plasma-xembedsniproxy.service"):
            self.assertIn(unite_x11, deb)
        self.assertNotIn('ln -s /dev/null "$SHELL_STAGE/etc/systemd/user/plasma-ksmserver.service"', deb)

    def test_theme_sddm_qt6_tactile_et_identite_visuelle_sombre(self):
        theme_dir = os.path.join(SHELL, "sddm", "themes", "codebyr-mobile")
        with open(os.path.join(theme_dir, "metadata.desktop"), encoding="utf-8") as f:
            meta = f.read()
        self.assertIn("QtVersion=6", meta)
        self.assertIn("MainScript=Main.qml", meta)
        self.assertIn("ConfigFile=theme.conf", meta)

        with open(os.path.join(theme_dir, "theme.conf"), encoding="utf-8") as f:
            conf = f.read()
        self.assertIn("luma-copper-dusk.svg", conf)
        self.assertIn("#E8A87C", conf)

        with open(os.path.join(theme_dir, "Main.qml"), encoding="utf-8") as f:
            qml = f.read()
        self.assertIn("import QtQuick", qml)
        self.assertNotIn("org.kde.", qml, "le greeter SDDM doit rester autonome en QtQuick pur")
        self.assertIn('sddm.login("invite", ""', qml)
        self.assertIn("codebyr-mobile", qml)
        self.assertIn("userModel", qml)
        self.assertIn("sessionModel", qml)

        with open(os.path.join(SHELL, "color-schemes", "LumaCuivre.colors"), encoding="utf-8") as f:
            colors = f.read()
        self.assertIn("ColorScheme=LumaCuivre", colors)
        self.assertIn("BackgroundNormal=14,16,21", colors)

        with open(os.path.join(SHELL, "etc", "xdg", "kdeglobals"), encoding="utf-8") as f:
            kdeg = f.read()
        self.assertIn("ColorScheme=LumaCuivre", kdeg)
        self.assertIn("Theme=breeze-dark", kdeg)
        self.assertIn("AccentColor=232,168,124", kdeg)
        self.assertIn("Inter,10", kdeg)

        with open(os.path.join(SHELL, "etc", "xdg", "plasmarc"), encoding="utf-8") as f:
            self.assertIn("name=breeze-dark", f.read())

        with open(os.path.join(SHELL, "etc", "xdg", "plasmamobilerc"), encoding="utf-8") as f:
            pm = f.read()
        self.assertIn("[InitialStart]", pm)
        self.assertIn("wizardFinished=true", pm)

        self.assertTrue(os.path.isfile(os.path.join(RACINE, "branding", "wallpapers", "codebyr-mobile-sombre.svg")))
        import xml.etree.ElementTree as ET
        ET.parse(os.path.join(RACINE, "branding", "wallpapers", "codebyr-mobile-sombre.svg"))

        # Vérifie l'équilibre des délimiteurs QML de Main.qml (hors chaînes et commentaires).
        propre = re.sub(r'//[^\n]*|"(?:\\.|[^"\\])*"|\'(?:\\.|[^\'\\])*\'', "", qml)
        self.assertEqual(propre.count("{"), propre.count("}"), "accolades QML déséquilibrées")
        self.assertEqual(propre.count("("), propre.count(")"), "parenthèses QML déséquilibrées")
        self.assertEqual(propre.count("["), propre.count("]"), "crochets QML déséquilibrés")

        with open(os.path.join(RACINE, "packaging", "build-mobile-deb.sh"), encoding="utf-8") as f:
            deb = f.read()
        self.assertIn("usr/share/sddm/themes", deb)
        self.assertIn("usr/share/color-schemes", deb)
        self.assertIn("codebyr-mobile-sombre.svg", deb)

    def test_tous_les_fichiers_mobile_sont_lf_et_sans_date(self):
        date = re.compile(r"\b\d{2}/\d{2}/20\d{2}\b")
        for sous_racine in ("shell", "backends", "devices", "scripts"):
            for dossier, _sous, fichiers in os.walk(os.path.join(RACINE, sous_racine)):
                for nom in fichiers:
                    chemin = os.path.join(dossier, nom)
                    with open(chemin, "rb") as f:
                        brut = f.read()
                    self.assertNotIn(b"\r\n", brut, chemin)
                    self.assertIsNone(date.search(brut.decode("utf-8")), chemin)


if __name__ == "__main__":
    unittest.main()
