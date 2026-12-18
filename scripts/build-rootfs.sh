#!/usr/bin/env bash
# Codebyr OS Mobile — assemble un rootfs Debian trixie arm64 reproductible via mmdebstrap.
#
# Architecture modulaire :
#   rootfs = socle générique (core/)
#          + backend matériel (backends/<backend>/)
#          + profil appareil (devices/<codename>/)
#
# Usage :
#   ./scripts/build-rootfs.sh --device qemu-arm64 [--out build/qemu-arm64]
#   ./scripts/build-rootfs.sh --device begonia [--halium-repo URL]
#   SOURCE_DATE_EPOCH=1760000000 ./scripts/build-rootfs.sh --device qemu-arm64
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
REPO="${CODEBYR_REPO:-$(cd "$HERE/.." && pwd)}"

DEVICE="qemu-arm64"
BACKEND=""
OUT=""
MIRROR="${DEBIAN_MIRROR:-https://deb.debian.org/debian}"
SNAPSHOT="${DEBIAN_SNAPSHOT:-}"
SUITE="trixie"
HALIUM_REPO="${CODEBYR_HALIUM_REPO:-https://production.repo.droidian.org/}"
HALIUM_SUITE="${CODEBYR_HALIUM_SUITE:-trixie}"
HALIUM_SANS_REPO=0

while [ $# -gt 0 ]; do
	case "$1" in
		--device) DEVICE="$2"; shift 2 ;;
		--backend) BACKEND="$2"; shift 2 ;;
		--out) OUT="$2"; shift 2 ;;
		--mirror) MIRROR="$2"; shift 2 ;;
		--snapshot) SNAPSHOT="$2"; shift 2 ;;
		--halium-repo) HALIUM_REPO="$2"; HALIUM_SANS_REPO=0; shift 2 ;;
		--sans-halium-repo) HALIUM_REPO=""; HALIUM_SANS_REPO=1; shift ;;
		--halium-suite) HALIUM_SUITE="$2"; shift 2 ;;
		-h|--help)
			sed -n '2,13p' "$0"
			exit 0
			;;
		*)
			echo "ERREUR : option inconnue : $1" >&2
			exit 2
			;;
	esac
done

DEVICE_DIR="$REPO/devices/$DEVICE"
[ -f "$DEVICE_DIR/device.json" ] || {
	echo "ERREUR : profil appareil introuvable ($DEVICE_DIR/device.json)." >&2
	exit 1
}

if [ -z "$BACKEND" ]; then
	BACKEND="$(python3 -B -c 'import json,sys; print(json.load(open(sys.argv[1], encoding="utf-8"))["backend"])' "$DEVICE_DIR/device.json")"
fi
BACKEND_DIR="$REPO/backends/$BACKEND"
[ -f "$BACKEND_DIR/backend.json" ] || {
	echo "ERREUR : backend introuvable ($BACKEND_DIR/backend.json)." >&2
	exit 1
}
BACKEND_TYPE="$(python3 -B -c 'import json,sys; print(json.load(open(sys.argv[1], encoding="utf-8"))["type"])' "$BACKEND_DIR/backend.json")"

OUT="${OUT:-$REPO/build/$DEVICE}"
mkdir -p "$OUT"

if [ -n "$SNAPSHOT" ]; then
	MIRROR="https://snapshot.debian.org/archive/debian/$SNAPSHOT"
fi

# Reproductibilité : SOURCE_DATE_EPOCH hérité ou lu depuis le dernier commit git.
if [ -z "${SOURCE_DATE_EPOCH:-}" ]; then
	if command -v git >/dev/null 2>&1 && git -C "$REPO" rev-parse HEAD >/dev/null 2>&1; then
		SOURCE_DATE_EPOCH="$(git -C "$REPO" log -1 --pretty=%ct)"
	else
		SOURCE_DATE_EPOCH="1760000000"
	fi
fi
export SOURCE_DATE_EPOCH

command -v mmdebstrap >/dev/null 2>&1 || {
	echo "ERREUR : mmdebstrap requis (sudo apt install mmdebstrap qemu-user-static)." >&2
	exit 1
}

lire_paquets() {
	for fichier in "$@"; do
		[ -f "$fichier" ] || continue
		sed -e 's/#.*$//' -e 's/^[ \t]*//' -e 's/[ \t]*$//' "$fichier" | awk 'NF > 0'
	done | sort -u | paste -sd ',' -
}

LISTES_PAQUETS=(
	"$REPO/core/packages.list"
	"$BACKEND_DIR/packages.list"
	"$DEVICE_DIR/packages.list"
)
HALIUM_PKGS=""
if [ "$BACKEND_TYPE" = "halium" ] && [ "$HALIUM_SANS_REPO" = "0" ] && [ -n "$HALIUM_REPO" ] && [ -f "$BACKEND_DIR/halium-packages.list" ]; then
	HALIUM_PKGS="$(sed -e 's/#.*$//' -e 's/^[ \t]*//' -e 's/[ \t]*$//' "$BACKEND_DIR/halium-packages.list" | awk 'NF > 0' | tr '\n' ' ')"
	echo "==> Couche Halium/libhybris activée : $HALIUM_REPO ($HALIUM_SUITE, vérifiée GPG)"
elif [ "$BACKEND_TYPE" = "halium" ]; then
	echo "NOTE : --sans-halium-repo actif ; assemblage d'un rootfs Debian $SUITE arm64 pur."
fi

PAQUETS="$(lire_paquets "${LISTES_PAQUETS[@]}")"

echo "==> Construction des paquets Debian arm64 (SOURCE_DATE_EPOCH=$SOURCE_DATE_EPOCH)"
CODEBYR_REPO="$REPO" bash "$REPO/packaging/build-mobile-deb.sh"

VERSION="$(tr -d ' \t\r\n' < "$REPO/VERSION")"
DEB_CORE="$REPO/packaging/dist/codebyr-mobile-core_${VERSION}_arm64.deb"
DEB_SHELL="$REPO/packaging/dist/codebyr-mobile-shell_${VERSION}_arm64.deb"
DEB_BACKEND="$REPO/packaging/dist/codebyr-backend-${BACKEND}_${VERSION}_arm64.deb"
DEB_BWRAP_HALIUM=""
DIR_HYBRIS_HALIUM=""
if [ "$BACKEND_TYPE" = "halium" ]; then
	CODEBYR_REPO="$REPO" bash "$REPO/packaging/build-bubblewrap-halium.sh"
	DEB_BWRAP_HALIUM="$(ls -1 "$REPO/packaging/dist"/bubblewrap_*+codebyrhalium*_arm64.deb 2>/dev/null | tail -n 1)"
	[ -f "$DEB_BWRAP_HALIUM" ] || { echo "ERREUR : paquet bubblewrap Halium absent." >&2; exit 1; }
	CODEBYR_REPO="$REPO" bash "$REPO/packaging/build-libhybris-halium.sh"
	DIR_HYBRIS_HALIUM="$REPO/packaging/dist/libhybris-trixie"
	ls "$DIR_HYBRIS_HALIUM"/libhybris-common1_*+codebyrtrixie*_arm64.deb >/dev/null 2>&1 || { echo "ERREUR : paquets libhybris (q.so) absents." >&2; exit 1; }
fi

for deb in "$DEB_CORE" "$DEB_SHELL" "$DEB_BACKEND"; do
	[ -f "$deb" ] || { echo "ERREUR : paquet absent ($deb)." >&2; exit 1; }
done

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

# Hook de personnalisation exécuté dans le chroot arm64 par mmdebstrap.
{
	printf '#!/bin/sh\nset -eu\nBACKEND_TYPE=%s\nDEVICE=%s\nHALIUM_REPO=%s\nHALIUM_SUITE=%s\nHALIUM_PKGS=%s\n' \
		"'$BACKEND_TYPE'" "'$DEVICE'" "'$HALIUM_REPO'" "'$HALIUM_SUITE'" "'$HALIUM_PKGS'"
	cat <<'HOOK'
ROOT="$1"

# 1. Locales français (défaut) + anglais.
printf 'fr_FR.UTF-8 UTF-8\nen_US.UTF-8 UTF-8\n' > "$ROOT/etc/locale.gen"
printf 'LANG=fr_FR.UTF-8\n' > "$ROOT/etc/default/locale"
chroot "$ROOT" locale-gen >/dev/null 2>&1 || true

# 2. Clavier AZERTY par défaut.
cat > "$ROOT/etc/default/keyboard" <<'EOF'
XKBMODEL="pc105"
XKBLAYOUT="fr"
XKBVARIANT="oss"
XKBOPTIONS=""
BACKSPACE="guess"
EOF

# 3. Nom d'hôte et /etc/hosts.
printf 'codebyr-mobile\n' > "$ROOT/etc/hostname"
cat > "$ROOT/etc/hosts" <<'EOF'
127.0.0.1	localhost
127.0.1.1	codebyr-mobile
::1		localhost ip6-localhost ip6-loopback
EOF

# 4. Installation des paquets Codebyr Mobile (.deb arm64) et, sur Halium, bubblewrap 0.12.0 (-Dassume_kernel=4.14.0).
chroot "$ROOT" /bin/sh -c 'dpkg --force-depends -i /tmp/codebyr-debs/codebyr-backend-*.deb /tmp/codebyr-debs/codebyr-mobile-core_*.deb /tmp/codebyr-debs/codebyr-mobile-shell_*.deb'
if [ "$BACKEND_TYPE" = "halium" ] && ls "$ROOT"/tmp/codebyr-debs/bubblewrap_*+codebyrhalium*_arm64.deb >/dev/null 2>&1; then
	chroot "$ROOT" /bin/sh -c 'dpkg -i /tmp/codebyr-debs/bubblewrap_*+codebyrhalium*_arm64.deb'
fi

# 4b. Superposition Halium / libhybris vérifiée GPG (linker Android 10 q.so + glibc 2.41).
if [ "$BACKEND_TYPE" = "halium" ] && [ -n "$HALIUM_REPO" ] && [ -n "$HALIUM_PKGS" ]; then
	mkdir -p "$ROOT/etc/apt/sources.list.d"
	if [ -f "$ROOT/usr/share/keyrings/codebyr-droidian.gpg" ]; then
		printf 'deb [arch=arm64 signed-by=/usr/share/keyrings/codebyr-droidian.gpg] %s %s main\n' \
			"$HALIUM_REPO" "$HALIUM_SUITE" > "$ROOT/etc/apt/sources.list.d/codebyr-halium.list"
		if [ -d "$ROOT/tmp/codebyr-debs/libhybris" ]; then
			chroot "$ROOT" /bin/sh -c 'dpkg --force-depends -i /tmp/codebyr-debs/libhybris/*.deb'
		fi
		chroot "$ROOT" /bin/sh -c "DEBIAN_FRONTEND=noninteractive apt-get update -qq && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends -f $HALIUM_PKGS"
		chroot "$ROOT" /bin/sh -c 'for svc in lxc@android.service ofono.service ofono2mm.service bluebinder.service hybris-usb.service; do systemctl enable "$svc" >/dev/null 2>&1 || true; done'
	else
		echo "ERREUR : trousseau GPG /usr/share/keyrings/codebyr-droidian.gpg absent." >&2
		exit 1
	fi
fi
rm -rf "$ROOT/tmp/codebyr-debs"

# 5. Pare-feu nftables Codebyr par défaut.
if [ -f "$ROOT/usr/share/codebyr/nftables.conf" ]; then
	cp "$ROOT/usr/share/codebyr/nftables.conf" "$ROOT/etc/nftables.conf"
	chmod 755 "$ROOT/etc/nftables.conf"
fi

# 6. Mises à jour de sécurité automatiques (unattended-upgrades).
cat > "$ROOT/etc/apt/apt.conf.d/20auto-upgrades" <<'EOF'
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Unattended-Upgrade "1";
EOF

# 7. Compression RAM zram (cohabitation de plusieurs Espaces sur 4–8 Go).
cat > "$ROOT/etc/default/zramswap" <<'EOF'
ALGO=zstd
PERCENT=50
PRIORITY=100
EOF

# 8. Compte principal « mobile » (dossier privé 0700) et compte « invite » sans mot de passe.
if ! chroot "$ROOT" id mobile >/dev/null 2>&1; then
	chroot "$ROOT" useradd -m -u 1000 -s /bin/bash mobile
	for grp in sudo netdev video render audio input; do
		if chroot "$ROOT" getent group "$grp" >/dev/null 2>&1; then
			chroot "$ROOT" usermod -aG "$grp" mobile || true
		fi
	done
	printf 'mobile:codebyr\n' | chroot "$ROOT" chpasswd
	chmod 700 "$ROOT/home/mobile"
fi
if ! chroot "$ROOT" id invite >/dev/null 2>&1; then
	chroot "$ROOT" useradd -m -s /bin/bash -p '*' invite
	chmod 700 "$ROOT/home/invite"
fi

# 8b. Intégration spécifique Halium (groupes noyau Android, points de montage, session hwcomposer).
if [ "$BACKEND_TYPE" = "halium" ]; then
	chroot "$ROOT" systemd-sysusers >/dev/null 2>&1 || true
	for grp in aid_inet aid_graphics aid_input; do
		if chroot "$ROOT" getent group "$grp" >/dev/null 2>&1; then
			chroot "$ROOT" usermod -aG "$grp" mobile || true
		fi
	done
	if chroot "$ROOT" id sddm >/dev/null 2>&1; then
		for grp in aid_graphics aid_input video render input; do
			if chroot "$ROOT" getent group "$grp" >/dev/null 2>&1; then
				chroot "$ROOT" usermod -aG "$grp" sddm || true
			fi
		done
	fi
	mkdir -p "$ROOT/android" "$ROOT/vendor" "$ROOT/apex" "$ROOT/odm" "$ROOT/mnt" "$ROOT/userdata" "$ROOT/var/lib/lxc/android" "$ROOT/var/log/journal"
	ln -snf /android/system "$ROOT/system"
	ln -snf /android/firmware "$ROOT/firmware"
	ln -snf /android/data "$ROOT/data"
	: > "$ROOT/.writable_image"
	if [ -x "$ROOT/usr/lib/codebyr/session-halium-wayland" ]; then
		mkdir -p "$ROOT/usr/share/wayland-sessions" "$ROOT/etc/sddm.conf.d" "$ROOT/etc/systemd/system/sddm.service.d"
		cat > "$ROOT/usr/share/wayland-sessions/codebyr-halium-mobile.desktop" <<'EOF'
[Desktop Entry]
Name=Codebyr OS Mobile (Halium Wayland)
Comment=Plasma Mobile sur pont Wayland hwcomposer sans Xwayland
Exec=/usr/lib/codebyr/session-halium-wayland
Type=Application
DesktopNames=KDE
EOF
		cat > "$ROOT/etc/sddm.conf.d/20-codebyr-halium.conf" <<'EOF'
[General]
GreeterEnvironment=QT_WAYLAND_SHELL_INTEGRATION=layer-shell,QT_IM_MODULE=qtvirtualkeyboard,EGL_PLATFORM=wayland,HYBRIS_EGLPLATFORM=wayland,QT_QPA_PLATFORM=wayland

[Wayland]
CompositorCommand=/usr/lib/codebyr/session-halium-wayland --greeter

[Autologin]
Session=codebyr-halium-mobile.desktop
EOF
		cat > "$ROOT/etc/systemd/system/sddm.service.d/10-codebyr-halium.conf" <<'EOF'
[Unit]
After=lxc@android.service android-service@hwcomposer.service
Wants=lxc@android.service android-service@hwcomposer.service
EOF
	fi
fi

# 8d. Superposition optionnelle spécifique à l'appareil (devices/<codename>/overlay/).
if [ -d "$ROOT/tmp/device-overlay" ]; then
	cp -a "$ROOT/tmp/device-overlay/." "$ROOT/"
	rm -rf "$ROOT/tmp/device-overlay"
	if [ -d "$ROOT/usr/libexec" ]; then
		for f in "$ROOT/usr/libexec"/codebyr-*; do
			[ -f "$f" ] && chmod 755 "$f"
		done
	fi
	for unit in "$ROOT/etc/systemd/system"/codebyr-*.service; do
		[ -f "$unit" ] || continue
		chroot "$ROOT" systemctl enable "$(basename "$unit")" >/dev/null 2>&1 || true
	done
fi

# 8c. Autologin du compte « mobile » uniquement sur la cible de test QEMU.
if [ "$DEVICE" = "qemu-arm64" ]; then
	mkdir -p "$ROOT/etc/sddm.conf.d"
	cat > "$ROOT/etc/sddm.conf.d/20-codebyr-qemu-autologin.conf" <<'EOF'
[Autologin]
User=mobile
Session=codebyr-mobile.desktop
EOF
fi

# 9. Durcissement du poste (règle PAM SDDM pour l'invité, dossiers 0700).
chroot "$ROOT" sh /usr/bin/codebyr-durcir-poste || true

# 10. Activation des services système (y compris modem/QRTR, Bluetooth, énergie, NTP, capteurs) et du service UID.
for svc in codebyr-uid.socket codebyr-invite-nettoyage.service apparmor.service nftables.service NetworkManager.service systemd-timesyncd.service iio-sensor-proxy.service bluetooth.service upower.service power-profiles-daemon.service ModemManager.service rmtfs.service tqftpserv.service pd-mapper.service qrtr-ns.service sddm.service; do
	chroot "$ROOT" systemctl enable "$svc" >/dev/null 2>&1 || true
done
mkdir -p "$ROOT/etc/systemd/user/graphical-session.target.wants"
ln -sf /usr/lib/systemd/user/codebyr-shell-identite.service \
	"$ROOT/etc/systemd/user/graphical-session.target.wants/codebyr-shell-identite.service"

# 11. Recompilation des schémas GSettings (Maliit AZERTY par défaut).
if [ -x "$ROOT/usr/bin/glib-compile-schemas" ]; then
	chroot "$ROOT" /usr/bin/glib-compile-schemas /usr/share/glib-2.0/schemas || true
fi

# 12. Copie des scripts d'audit et de vérification s'ils sont fournis.
mkdir -p "$ROOT/usr/local/bin"
if [ -f "$ROOT/tmp/codebyr-verifier-qemu" ]; then
	mv "$ROOT/tmp/codebyr-verifier-qemu" "$ROOT/usr/local/bin/codebyr-verifier-qemu"
	chmod 755 "$ROOT/usr/local/bin/codebyr-verifier-qemu"
fi
if [ -f "$ROOT/tmp/codebyr-audit-materiel" ]; then
	mv "$ROOT/tmp/codebyr-audit-materiel" "$ROOT/usr/local/bin/codebyr-audit-materiel"
	chmod 755 "$ROOT/usr/local/bin/codebyr-audit-materiel"
fi

# 13. Nettoyage reproductible (machine-id régénéré au 1er boot, caches APT vidés).
rm -f "$ROOT/etc/machine-id" "$ROOT/var/lib/dbus/machine-id"
: > "$ROOT/etc/machine-id"
rm -rf "$ROOT/var/cache/apt/archives/"*.deb "$ROOT/var/lib/apt/lists/"*
HOOK
} > "$WORK/customize.sh"
chmod 755 "$WORK/customize.sh"

mkdir -p "$WORK/codebyr-debs" "$WORK/device-overlay"
cp "$DEB_CORE" "$DEB_SHELL" "$DEB_BACKEND" "$WORK/codebyr-debs/"
if [ -n "$DEB_BWRAP_HALIUM" ] && [ -f "$DEB_BWRAP_HALIUM" ]; then
	cp "$DEB_BWRAP_HALIUM" "$WORK/codebyr-debs/"
fi
if [ -n "$DIR_HYBRIS_HALIUM" ] && [ -d "$DIR_HYBRIS_HALIUM" ]; then
	mkdir -p "$WORK/codebyr-debs/libhybris"
	cp "$DIR_HYBRIS_HALIUM"/*.deb "$WORK/codebyr-debs/libhybris/"
fi
if [ -d "$DEVICE_DIR/overlay" ]; then
	cp -a "$DEVICE_DIR/overlay/." "$WORK/device-overlay/"
fi
cp "$REPO/scripts/verifier-qemu.sh" "$WORK/codebyr-verifier-qemu"
cp "$REPO/scripts/audit-materiel.sh" "$WORK/codebyr-audit-materiel"

ROOTFS_TAR="$OUT/codebyr-mobile-${DEVICE}-${VERSION}-arm64-rootfs.tar"

APT_SOURCES=("deb $MIRROR $SUITE main non-free-firmware")

echo "==> Assemblage mmdebstrap ($SUITE arm64, appareil=$DEVICE, backend=$BACKEND/$BACKEND_TYPE)"
mmdebstrap \
	--architectures=arm64 \
	--variant=minbase \
	--aptopt='APT::Install-Recommends "false"' \
	--aptopt='Acquire::Languages "none"' \
	--include="$PAQUETS" \
	--customize-hook="copy-in \"$WORK/codebyr-debs\" \"$WORK/device-overlay\" /tmp" \
	--customize-hook="copy-in \"$WORK/codebyr-verifier-qemu\" \"$WORK/codebyr-audit-materiel\" \"$WORK/customize.sh\" /tmp" \
	--customize-hook='sh "$1/tmp/customize.sh" "$1" && rm -f "$1/tmp/customize.sh"' \
	"$SUITE" \
	"$ROOTFS_TAR" \
	"${APT_SOURCES[@]}"

# Extraction côté hôte de vmlinuz et initrd.img (compatible mode unshare sans root).
python3 -B - "$ROOTFS_TAR" "$OUT" <<'PY'
import pathlib, shutil, sys, tarfile

archive, out = sys.argv[1], pathlib.Path(sys.argv[2])
with tarfile.open(archive, "r:*") as tf:
    membres = tf.getmembers()
    for prefixe, cible in (("boot/vmlinuz-", "vmlinuz"), ("boot/initrd.img-", "initrd.img")):
        candidats = [m for m in membres if m.name.lstrip("./").startswith(prefixe) and m.isfile()]
        if candidats:
            with tf.extractfile(candidats[0]) as src, open(out / cible, "wb") as dst:
                shutil.copyfileobj(src, dst)
PY

if [ "$BACKEND_TYPE" = "halium" ]; then
	echo "NOTE : cible Halium — le noyau et l'initramfs proviennent de la partition boot Halium."
fi

(
	cd "$OUT"
	sha256sum "$(basename "$ROOTFS_TAR")" > SHA256SUMS
	if [ -n "${CODEBYR_GPG_KEY:-}" ] && command -v gpg >/dev/null 2>&1; then
		gpg --batch --yes --armor --detach-sign --local-user "$CODEBYR_GPG_KEY" \
			--output SHA256SUMS.asc SHA256SUMS
	fi
)

echo "==> Rootfs prêt : $ROOTFS_TAR"
echo "    Empreinte   : $OUT/SHA256SUMS"
