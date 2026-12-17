#!/usr/bin/env bash
# Codebyr OS Mobile — fabrication de rootfs.img Halium pour Redmi Note 8 Pro (begonia)
# et déploiement sûr sur userdata (sauvegarde préalable, mode --dry-run par défaut).
#
# Prérequis sur le téléphone :
#   · bootloader déverrouillé ;
#   · noyau + halium-boot (Halium 9/10) déjà en place (ex. installation Ubuntu Touch) ;
#   · validation préalable réussie via tester-chroot-trixie.sh !
#
# Usage :
#   ./devices/begonia/installer-halium.sh --dir build/begonia [--size-gb 8]
#   ./devices/begonia/installer-halium.sh --dir build/begonia --installer-userdata
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
REPO="${CODEBYR_REPO:-$(cd "$HERE/../.." && pwd)}"

DIR="$REPO/build/begonia"
SIZE_GB="8"
INSTALLER_USERDATA=0

while [ $# -gt 0 ]; do
	case "$1" in
		--dir) DIR="$2"; shift 2 ;;
		--size-gb) SIZE_GB="$2"; shift 2 ;;
		--installer-userdata) INSTALLER_USERDATA=1; shift ;;
		-h|--help)
			sed -n '2,14p' "$0"
			exit 0
			;;
		*)
			echo "ERREUR : option inconnue : $1" >&2
			exit 2
			;;
	esac
done

ROOTFS_TAR="$(ls "$DIR"/codebyr-mobile-begonia-*-arm64-rootfs.tar 2>/dev/null | head -n1 || true)"
[ -f "$ROOTFS_TAR" ] || {
	echo "ERREUR : archive rootfs begonia introuvable dans $DIR." >&2
	echo "         Construisez-la d'abord : ./scripts/build-rootfs.sh --device begonia" >&2
	exit 1
}
export PATH="$PATH:/usr/sbin:/sbin"
command -v mke2fs >/dev/null 2>&1 || {
	echo "ERREUR : mke2fs (e2fsprogs) requis." >&2
	exit 1
}

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

IMG="$DIR/rootfs.img"
rm -f "$IMG"
truncate -s "${SIZE_GB}G" "$IMG"
echo "==> Extraction et création de $IMG (${SIZE_GB} Go ext4, label rootfs pour halium-boot)"
mkdir -p "$WORK/root"
CREER_HALIUM='
set -euo pipefail
tar --numeric-owner -xpf "$1" -C "$2"
mkdir -p "$2/android" "$2/vendor" "$2/userdata" "$2/var/lib/lxc/android"
mke2fs -q -t ext4 -L rootfs -d "$2" "$3"
'
if [ "$(id -u)" -ne 0 ] && command -v fakeroot >/dev/null 2>&1; then
	fakeroot -- bash -c "$CREER_HALIUM" _ "$ROOTFS_TAR" "$WORK/root" "$IMG"
else
	bash -c "$CREER_HALIUM" _ "$ROOTFS_TAR" "$WORK/root" "$IMG"
fi

SHA_LOCAL="$(sha256sum "$IMG" | cut -d' ' -f1)"
printf '%s  rootfs.img\n' "$SHA_LOCAL" > "$DIR/rootfs.img.sha256"
echo "==> Image prête : $IMG (SHA256=$SHA_LOCAL)"

if [ "$INSTALLER_USERDATA" != "1" ]; then
	echo "Mode simulation (--dry-run par défaut) : rien n'a été envoyé au téléphone."
	echo "Pour déployer sur begonia en recovery/ADB (avec sauvegarde de /data/rootfs.img) :"
	echo "  $0 --dir \"$DIR\" --installer-userdata"
	exit 0
fi

command -v adb >/dev/null 2>&1 || { echo "ERREUR : adb introuvable." >&2; exit 1; }
DEVICE_PROP="$(adb shell getprop ro.product.device 2>/dev/null | tr -d '\r\n' || true)"
if [ "$DEVICE_PROP" != "begonia" ]; then
	echo "ERREUR : l'appareil ADB connecté n'est PAS « begonia » (détecté : '${DEVICE_PROP:-inconnu}')." >&2
	echo "         Abandon par sécurité : aucun transfert effectué." >&2
	exit 1
fi

echo "==> Sauvegarde d'un éventuel /data/rootfs.img existant sur begonia"
adb shell 'if [ -f /data/rootfs.img ] && [ ! -f /data/rootfs.img.avant-codebyr ]; then mv /data/rootfs.img /data/rootfs.img.avant-codebyr; fi'
echo "==> Transfert de rootfs.img vers /data/rootfs.img"
adb push "$IMG" /data/rootfs.img
SHA_DISTANT="$(adb shell sha256sum /data/rootfs.img | tr -d '\r' | cut -d' ' -f1)"
if [ "$SHA_DISTANT" != "$SHA_LOCAL" ]; then
	echo "ERREUR : empreinte SHA256 différente après transfert ($SHA_DISTANT != $SHA_LOCAL) !" >&2
	exit 1
fi
echo "==> Transfert vérifié (SHA256 identique). Redémarrez begonia avec : adb reboot"
