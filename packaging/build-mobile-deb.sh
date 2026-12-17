#!/usr/bin/env bash
# Codebyr OS Mobile — construit les paquets Debian arm64 du cœur et des backends.
#
#   ./packaging/build-mobile-deb.sh                 # version lue dans VERSION
#   ./packaging/build-mobile-deb.sh 1.22.0          # version explicite
#
# Sorties dans packaging/dist/ :
#   · codebyr-mobile-core_<version>_arm64.deb
#   · codebyr-mobile-shell_<version>_arm64.deb
#   · codebyr-backend-mainline_<version>_arm64.deb
#   · codebyr-backend-mainline-snapdragon_<version>_arm64.deb
#   · codebyr-backend-halium-mediatek_<version>_arm64.deb
#   · codebyr-backend-halium-snapdragon_<version>_arm64.deb
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
REPO="${CODEBYR_REPO:-$(cd "$HERE/.." && pwd)}"
SRC="$REPO/core"
MOBILE="$REPO"
VERSION="${1:-$(tr -d ' \t\r\n' < "$REPO/VERSION")}"
OUT="$REPO/packaging/dist"

[ -d "$SRC" ] || { echo "ERREUR : arborescence cœur introuvable ($SRC)." >&2; exit 1; }
[ -d "$MOBILE/shell" ] || { echo "ERREUR : arborescence shell introuvable ($MOBILE/shell)." >&2; exit 1; }
[ -d "$REPO/po" ] || { echo "ERREUR : traductions introuvables ($REPO/po)." >&2; exit 1; }

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
mkdir -p "$OUT"

construire_deb() {
	local stage="$1"
	local deb="$2"
	# Reproductibilité : horodatage figé si SOURCE_DATE_EPOCH est défini.
	if [ -n "${SOURCE_DATE_EPOCH:-}" ]; then
		find "$stage" -exec touch -h -d "@$SOURCE_DATE_EPOCH" {} + 2>/dev/null || true
	fi
	dpkg-deb --root-owner-group --build "$stage" "$deb" >/dev/null
	echo "==> Paquet : $deb"
}

# ── 1) codebyr-mobile-core ───────────────────────────────────────────────────
echo "==> codebyr-mobile-core $VERSION (arm64) — assemblage"
CORE="$WORK/core"
mkdir -p "$CORE"

for chemin in \
	usr/bin/codebyr-space \
	usr/bin/codebyr-jetable \
	usr/bin/codebyr-net-proxy \
	usr/bin/codebyr-verifier \
	usr/bin/codebyr-durcir-poste \
	usr/lib/codebyr \
	usr/lib/systemd/system/codebyr-uid.socket \
	usr/lib/systemd/system/codebyr-uid.service \
	usr/lib/firefox-esr/distribution/policies.json \
	usr/share/codebyr \
	usr/share/applications/io.codebyr.Ouvrir.desktop \
	etc/codebyr/espaces.json \
	etc/apt/preferences.d/codebyr-mobile.pref \
	etc/apt/apt.conf.d/51codebyr-unattended \
	etc/flatpak/remotes.d/flathub.flatpakrepo \
	etc/geoclue/conf.d/90-codebyr-mobile.conf \
	etc/NetworkManager/dispatcher.d/90-codebyr-hotspot \
	etc/xdg/mimeapps.list \
	etc/sysctl.d/91-codebyr-noyau.conf \
	etc/apparmor.d/codebyr-net-proxy \
	etc/apparmor.d/codebyr-uid
do
	if [ -e "$SRC/$chemin" ]; then
		mkdir -p "$CORE/$(dirname "$chemin")"
		cp -a "$SRC/$chemin" "$CORE/$(dirname "$chemin")/"
	else
		echo "ERREUR : chemin requis introuvable ($SRC/$chemin)." >&2
		exit 1
	fi
done

# Normalisation LF du registre d'Espaces et de l'épinglage APT mobile.
sed -i 's/\r$//' "$CORE/etc/codebyr/espaces.json" "$CORE/etc/apt/preferences.d/codebyr-mobile.pref"

# Identité du système mobile (détournée de base-files par le preinst).
mkdir -p "$CORE/usr/lib"
cat > "$CORE/usr/lib/os-release" <<EOF
PRETTY_NAME="Codebyr OS Mobile $VERSION"
NAME="Codebyr OS Mobile"
VERSION_ID="$VERSION"
VERSION="$VERSION"
VERSION_CODENAME=trixie
ID=codebyr
ID_LIKE=debian
VARIANT="Mobile"
VARIANT_ID=mobile
LOGO=codebyr-logo
HOME_URL="https://os.codebyr.dev/"
SUPPORT_URL="https://github.com/Romtouf/codebyr-os-mobile/issues/new/choose"
BUG_REPORT_URL="https://github.com/Romtouf/codebyr-os-mobile/issues"
EOF

# Traductions compilées (.mo gettext) ; pas d'extension GNOME ni de Plymouth PC.
LOCALE_TMP="$WORK/locales"
mkdir -p "$LOCALE_TMP"
python3 -B "$REPO/packaging/traductions.py" compiler "$REPO/po" "$LOCALE_TMP"
if [ -d "$LOCALE_TMP/usr/share/locale" ]; then
	mkdir -p "$CORE/usr/share"
	cp -a "$LOCALE_TMP/usr/share/locale" "$CORE/usr/share/"
fi

# Nettoyage __pycache__ éventuel et normalisation LF.
find "$CORE" -type d -name '__pycache__' -exec rm -rf {} + 2>/dev/null || true
find "$CORE" -type f \( -name 'codebyr-*' -o -name '*.py' -o -name '*.sh' -o -name '*.conf' -o -name '*.pref' \) \
	-exec sed -i 's/\r$//' {} + 2>/dev/null || true
if [ -d "$CORE/etc/apparmor.d" ]; then
	find "$CORE/etc/apparmor.d" -type f -exec sed -i 's/\r$//' {} +
fi

# Droits stricts : tout part de 755/644, seuls les binaires reçoivent +x.
find "$CORE" -type d -exec chmod 755 {} +
find "$CORE" -type f -exec chmod 644 {} +
find "$CORE/usr/bin" -type f -exec chmod 755 {} +
find "$CORE/usr/lib/codebyr" -type f -exec chmod 755 {} +
if [ -f "$CORE/etc/NetworkManager/dispatcher.d/90-codebyr-hotspot" ]; then
	sed -i 's/\r$//' "$CORE/etc/NetworkManager/dispatcher.d/90-codebyr-hotspot"
	chmod 755 "$CORE/etc/NetworkManager/dispatcher.d/90-codebyr-hotspot"
fi

TAILLE_CORE="$(du -sk "$CORE" | cut -f1)"
mkdir -p "$CORE/DEBIAN"
cat > "$CORE/DEBIAN/control" <<EOF
Package: codebyr-mobile-core
Version: $VERSION
Architecture: arm64
Maintainer: Codebyr OS <romain.formationoc@gmail.com>
Installed-Size: $TAILLE_CORE
Depends: python3 (>= 3.12), libseccomp2, bubblewrap, dbus-user-session, firefox-esr | firefox, acl, libnotify-bin, keepassxc-minimal, qt6-wayland | qtwayland5, gpg, gpg-agent, codebyr-backend
Recommends: firefox-esr-mobile-config, flatpak, systemd-cryptsetup, nftables, apparmor
Conflicts: codebyr-tools
Section: admin
Priority: optional
Homepage: https://os.codebyr.dev
Description: Cœur Codebyr OS Mobile — compartimentation en Espaces (arm64)
 Le moteur d'Espaces isolés de Codebyr OS porté sur Debian trixie arm64 :
 bac à sable bubblewrap, filtre seccomp aarch64 en liste d'autorisation,
 cloison Landlock, comptes Unix séparés par Espace, filtre réseau à liste
 blanche, bouclier anti-hameçonnage, marquage d'origine et Mode Jetable.
EOF

echo "/etc/codebyr/espaces.json" > "$CORE/DEBIAN/conffiles"
for script in preinst postinst postrm; do
	sed 's/\r$//' "$REPO/packaging/codebyr-mobile-core.$script" > "$CORE/DEBIAN/$script"
	chmod 755 "$CORE/DEBIAN/$script"
done

construire_deb "$CORE" "$OUT/codebyr-mobile-core_${VERSION}_arm64.deb"

# ── 2) codebyr-mobile-shell ──────────────────────────────────────────────────
echo "==> codebyr-mobile-shell $VERSION (arm64) — assemblage"
SHELL_STAGE="$WORK/shell"
mkdir -p \
	"$SHELL_STAGE/usr/bin" \
	"$SHELL_STAGE/usr/lib/systemd/system" \
	"$SHELL_STAGE/usr/lib/systemd/user" \
	"$SHELL_STAGE/usr/share/codebyr/mobile/qml" \
	"$SHELL_STAGE/usr/share/kwin/scripts" \
	"$SHELL_STAGE/usr/share/plasma/plasmoids" \
	"$SHELL_STAGE/usr/share/plasma/quicksettings" \
	"$SHELL_STAGE/usr/share/plasma/shells/org.kde.plasma.mobileshell/contents/updates" \
	"$SHELL_STAGE/usr/share/kio/servicemenus" \
	"$SHELL_STAGE/usr/share/applications" \
	"$SHELL_STAGE/usr/share/wayland-sessions" \
	"$SHELL_STAGE/usr/share/glib-2.0/schemas" \
	"$SHELL_STAGE/usr/share/backgrounds/codebyr" \
	"$SHELL_STAGE/usr/share/color-schemes" \
	"$SHELL_STAGE/usr/share/sddm/themes" \
	"$SHELL_STAGE/usr/share/icons/hicolor/scalable/apps" \
	"$SHELL_STAGE/etc/xdg/autostart" \
	"$SHELL_STAGE/etc/systemd/user/plasma-kwin_wayland.service.d" \
	"$SHELL_STAGE/etc/sddm.conf.d" \
	"$SHELL_STAGE/DEBIAN"

cp "$MOBILE/shell/bin/"* "$SHELL_STAGE/usr/bin/"
cp "$MOBILE/shell/lib/"*.py "$SHELL_STAGE/usr/share/codebyr/mobile/"
cp "$MOBILE/shell/qml/"*.qml "$SHELL_STAGE/usr/share/codebyr/mobile/qml/"
cp "$MOBILE/shell/systemd/codebyr-shell-identite.service" "$SHELL_STAGE/usr/lib/systemd/user/"
cp "$MOBILE/shell/systemd/plasma-kwin_wayland-no-xwayland.conf" \
	"$SHELL_STAGE/etc/systemd/user/plasma-kwin_wayland.service.d/10-codebyr-no-xwayland.conf"
# Masque uniquement les proxys Plasma strictement X11 (dans Wants= de
# plasma-workspace.target) qui sinon bouclent en crash-loop sans Xwayland.
# Ne pas masquer plasma-ksmserver.service (Requires= dans plasma-core.target).
for unite_x11 in plasma-gmenudbusmenuproxy.service plasma-xembedsniproxy.service; do
	ln -s /dev/null "$SHELL_STAGE/etc/systemd/user/$unite_x11"
done
cp "$MOBILE/shell/systemd/codebyr-invite-nettoyage.service" "$SHELL_STAGE/usr/lib/systemd/system/"
cp -a "$MOBILE/shell/kwin/codebyr-mobile-espaces" "$SHELL_STAGE/usr/share/kwin/scripts/"
cp -a "$MOBILE/shell/plasma/plasmoids/org.codebyr.mobile.bandeau" "$SHELL_STAGE/usr/share/plasma/plasmoids/"
cp -a "$MOBILE/shell/plasma/plasmoids/org.codebyr.mobile.homescreen.luma" "$SHELL_STAGE/usr/share/plasma/plasmoids/"
cp -a "$MOBILE/shell/plasma/quicksettings/"* "$SHELL_STAGE/usr/share/plasma/quicksettings/"
cp "$MOBILE/shell/plasma/mobileshell-defaults" \
	"$SHELL_STAGE/usr/share/plasma/shells/org.kde.plasma.mobileshell/contents/defaults"
cp "$MOBILE/shell/plasma/90-codebyr-mobile.js" \
	"$SHELL_STAGE/usr/share/plasma/shells/org.kde.plasma.mobileshell/contents/updates/"
cp "$MOBILE/shell/kio/codebyr-mobile-actions.desktop" "$SHELL_STAGE/usr/share/kio/servicemenus/"
cp "$MOBILE/shell/applications/"*.desktop "$SHELL_STAGE/usr/share/applications/"
cp "$MOBILE/shell/wayland-sessions/"*.desktop "$SHELL_STAGE/usr/share/wayland-sessions/"
cp "$MOBILE/shell/glib-schemas/95_codebyr_mobile_keyboard.gschema.override" \
	"$SHELL_STAGE/usr/share/glib-2.0/schemas/"
for f in "$MOBILE/shell/etc/xdg/"*; do
	[ -f "$f" ] && cp "$f" "$SHELL_STAGE/etc/xdg/"
done
cp "$MOBILE/shell/etc/xdg/autostart/"*.desktop "$SHELL_STAGE/etc/xdg/autostart/"
cp "$MOBILE/shell/etc/sddm.conf.d/10-codebyr-mobile.conf" "$SHELL_STAGE/etc/sddm.conf.d/"
cp -a "$MOBILE/shell/sddm/themes/codebyr-mobile" "$SHELL_STAGE/usr/share/sddm/themes/"
cp "$MOBILE/shell/color-schemes/"*.colors "$SHELL_STAGE/usr/share/color-schemes/"
cp "$REPO/branding/wallpapers/luma-copper-dusk.svg" "$SHELL_STAGE/usr/share/backgrounds/codebyr/"
cp "$REPO/branding/wallpapers/codebyr-mobile-sombre.svg" "$SHELL_STAGE/usr/share/backgrounds/codebyr/"
cp "$REPO/branding/wallpapers/codebyr-sombre.svg" "$SHELL_STAGE/usr/share/backgrounds/codebyr/"
cp "$REPO/branding/wallpapers/codebyr-clair.svg" "$SHELL_STAGE/usr/share/backgrounds/codebyr/"
for icone in codebyr-logo.svg io.codebyr.Assistant.svg io.codebyr.Bienvenue.svg \
		io.codebyr.Config.svg io.codebyr.Jetable.svg; do
	[ -f "$SRC/usr/share/icons/hicolor/scalable/apps/$icone" ] \
		&& cp "$SRC/usr/share/icons/hicolor/scalable/apps/$icone" \
			"$SHELL_STAGE/usr/share/icons/hicolor/scalable/apps/"
done

find "$SHELL_STAGE" -type d -name '__pycache__' -exec rm -rf {} + 2>/dev/null || true
find "$SHELL_STAGE" -type f \( -name 'codebyr-*' -o -name '*.py' -o -name '*.js' -o -name '*.qml' -o -name '*.json' -o -name '*.desktop' -o -name '*.service' -o -name '*.conf' -o -name '*.override' -o -name '*rc' -o -name '*.colors' -o -name 'kdeglobals' -o -name 'defaults' \) \
	-exec sed -i 's/\r$//' {} + 2>/dev/null || true

find "$SHELL_STAGE" -type d -exec chmod 755 {} +
find "$SHELL_STAGE" -type f -exec chmod 644 {} +
find "$SHELL_STAGE/usr/bin" -type f -exec chmod 755 {} +

TAILLE_SHELL="$(du -sk "$SHELL_STAGE" | cut -f1)"
cat > "$SHELL_STAGE/DEBIAN/control" <<EOF
Package: codebyr-mobile-shell
Version: $VERSION
Architecture: arm64
Maintainer: Codebyr OS <romain.formationoc@gmail.com>
Installed-Size: $TAILLE_SHELL
Depends: codebyr-mobile-core (= $VERSION), plasma-mobile, kwin-wayland, maliit-keyboard, breeze, breeze-icon-theme, fonts-inter, qt6-wayland, qt6-svg-plugins, qml-qt6, qml6-module-qtquick-controls, qml6-module-qtquick-layouts, qml6-module-org-kde-kirigami, qml6-module-org-kde-plasma-plasma5support, qt6-declarative-dev-tools, python3-gi
Section: admin
Priority: optional
Homepage: https://os.codebyr.dev
Description: Shell tactile Codebyr OS Mobile (Plasma Mobile façon Android)
 Configuration Plasma Mobile 6 (dock bas, gestes Android, clavier AZERTY
 Maliit), service hôte d'identification des Espaces par UID noyau, script
 KWin Wayland anti-usurpation (blocage du plein écran sur Espaces isolés),
 bandeau d'Espace permanent et tiroir tactile du Sceau.
EOF

for script in preinst postrm; do
	sed 's/\r$//' "$REPO/packaging/codebyr-mobile-shell.$script" > "$SHELL_STAGE/DEBIAN/$script"
	chmod 755 "$SHELL_STAGE/DEBIAN/$script"
done

cat > "$SHELL_STAGE/DEBIAN/postinst" <<'EOF'
#!/bin/sh
set -e
if [ "$1" = "configure" ]; then
	if [ -x /usr/bin/glib-compile-schemas ]; then
		/usr/bin/glib-compile-schemas /usr/share/glib-2.0/schemas 2>/dev/null || true
	fi
	if command -v update-desktop-database >/dev/null 2>&1; then
		update-desktop-database -q /usr/share/applications 2>/dev/null || true
	fi
fi
exit 0
EOF
chmod 755 "$SHELL_STAGE/DEBIAN/postinst"

construire_deb "$SHELL_STAGE" "$OUT/codebyr-mobile-shell_${VERSION}_arm64.deb"

# ── 3) Paquets de backends matériels (mutuellement exclusifs) ────────────────
construire_backend() {
	local nom="$1"
	local resume="$2"
	local dossier="$MOBILE/backends/$nom"
	local stage="$WORK/backend-$nom"
	[ -f "$dossier/backend.json" ] || { echo "ERREUR : $dossier/backend.json absent." >&2; exit 1; }
	mkdir -p "$stage/etc/codebyr" "$stage/DEBIAN"
	sed 's/\r$//' "$dossier/backend.json" > "$stage/etc/codebyr/backend.json"
	if [ -f "$dossier/apparmor-codebyr-uid.local" ]; then
		mkdir -p "$stage/etc/apparmor.d/local"
		sed 's/\r$//' "$dossier/apparmor-codebyr-uid.local" > "$stage/etc/apparmor.d/local/codebyr-uid"
	fi
	if [ -f "$dossier/sysusers-halium-android.conf" ]; then
		mkdir -p "$stage/usr/lib/sysusers.d"
		sed 's/\r$//' "$dossier/sysusers-halium-android.conf" > "$stage/usr/lib/sysusers.d/50-codebyr-halium.conf"
	fi
	for regle in "$dossier"/udev-*.rules; do
		[ -f "$regle" ] || continue
		mkdir -p "$stage/usr/lib/udev/rules.d"
		sed 's/\r$//' "$regle" > "$stage/usr/lib/udev/rules.d/$(basename "$regle" | sed 's/^udev-//')"
	done
	if [ -f "$dossier/session-halium-wayland.sh" ]; then
		mkdir -p "$stage/usr/lib/codebyr"
		sed 's/\r$//' "$dossier/session-halium-wayland.sh" > "$stage/usr/lib/codebyr/session-halium-wayland"
	fi
	if [ -f "$dossier/phoc-hwcomposer.ini" ]; then
		sed 's/\r$//' "$dossier/phoc-hwcomposer.ini" > "$stage/etc/codebyr/phoc-hwcomposer.ini"
	fi
	if [ -f "$dossier/apt-halium.pref" ]; then
		mkdir -p "$stage/etc/apt/preferences.d"
		sed 's/\r$//' "$dossier/apt-halium.pref" > "$stage/etc/apt/preferences.d/90-codebyr-halium.pref"
	fi
	if [ -f "$dossier/droidian-archive-keyring.asc" ]; then
		mkdir -p "$stage/usr/share/keyrings"
		if command -v gpg >/dev/null 2>&1; then
			gpg --batch --yes --dearmor -o "$stage/usr/share/keyrings/codebyr-droidian.gpg" \
				< "$dossier/droidian-archive-keyring.asc"
		else
			cp "$dossier/droidian-archive-keyring.asc" "$stage/usr/share/keyrings/codebyr-droidian.asc"
		fi
	fi
	find "$stage" -type d -exec chmod 755 {} +
	find "$stage" -type f -exec chmod 644 {} +
	if [ -f "$stage/usr/lib/codebyr/session-halium-wayland" ]; then
		chmod 755 "$stage/usr/lib/codebyr/session-halium-wayland"
	fi

	local taille
	taille="$(du -sk "$stage" | cut -f1)"
	cat > "$stage/DEBIAN/control" <<EOF
Package: codebyr-backend-$nom
Version: $VERSION
Architecture: arm64
Maintainer: Codebyr OS <romain.formationoc@gmail.com>
Installed-Size: $taille
Provides: codebyr-backend
Conflicts: codebyr-backend
Replaces: codebyr-backend
Section: admin
Priority: optional
Homepage: https://os.codebyr.dev
Description: Profil matériel Codebyr OS Mobile ($nom)
 $resume
EOF

	cat > "$stage/DEBIAN/postinst" <<'EOF'
#!/bin/sh
set -e
if [ "$1" = "configure" ] && [ -x /usr/sbin/apparmor_parser ] \
		&& [ -x /usr/bin/aa-enabled ] && /usr/bin/aa-enabled --quiet 2>/dev/null \
		&& [ -f /etc/apparmor.d/codebyr-uid ]; then
	/usr/sbin/apparmor_parser --replace --write-cache /etc/apparmor.d/codebyr-uid 2>/dev/null || true
fi
exit 0
EOF
	chmod 755 "$stage/DEBIAN/postinst"

	construire_deb "$stage" "$OUT/codebyr-backend-${nom}_${VERSION}_arm64.deb"
}

construire_backend "mainline" \
	"Profil Linux mainline générique (Mesa Panfrost/virtio-gpu, ModemManager, PipeWire)."
construire_backend "mainline-snapdragon" \
	"Profil Linux mainline Snapdragon (Mesa Freedreno, ModemManager/QMI, QRTR, PipeWire)."
construire_backend "halium-mediatek" \
	"Profil Halium pour SoC MediaTek (Mali /dev/mali*, Binder, oFono/RIL, GID Android)."
construire_backend "halium-snapdragon" \
	"Profil Halium pour SoC Snapdragon (Adreno /dev/kgsl-3d0, Binder, oFono/RIL, GID Android)."
