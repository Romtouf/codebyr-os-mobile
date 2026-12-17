#!/usr/bin/env bash
# Codebyr OS Mobile — fabrique une image disque ext4 bootable pour QEMU arm64
# à partir du rootfs tar produit par build-rootfs.sh (sans nécessiter root/loop).
#
# Usage :
#   ./scripts/build-qemu-image.sh [--dir build/qemu-arm64] [--size-gb 8]
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
REPO="${CODEBYR_REPO:-$(cd "$HERE/.." && pwd)}"

DIR="$REPO/build/qemu-arm64"
SIZE_GB="8"

while [ $# -gt 0 ]; do
	case "$1" in
		--dir) DIR="$2"; shift 2 ;;
		--size-gb) SIZE_GB="$2"; shift 2 ;;
		-h|--help)
			sed -n '2,6p' "$0"
			exit 0
			;;
		*)
			echo "ERREUR : option inconnue : $1" >&2
			exit 2
			;;
	esac
done

ROOTFS_TAR="$(ls "$DIR"/codebyr-mobile-qemu-arm64-*-arm64-rootfs.tar 2>/dev/null | head -n1 || true)"
[ -f "$ROOTFS_TAR" ] || {
	echo "ERREUR : archive rootfs introuvable dans $DIR — lancez d'abord build-rootfs.sh." >&2
	exit 1
}
export PATH="$PATH:/usr/sbin:/sbin"
command -v mke2fs >/dev/null 2>&1 || {
	echo "ERREUR : mke2fs (paquet e2fsprogs) requis." >&2
	exit 1
}

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

IMG="$DIR/codebyr-mobile-qemu-arm64.ext4"
rm -f "$IMG"
truncate -s "${SIZE_GB}G" "$IMG"

echo "==> Extraction du rootfs et création de l'image ext4 (${SIZE_GB} Go, label codebyr-root)"
mkdir -p "$WORK/root"
CREER_IMG='
set -euo pipefail
tar --numeric-owner -xpf "$1" -C "$2"
if [ ! -f "$4/vmlinuz" ]; then
	cp -L "$2"/boot/vmlinuz-* "$4/vmlinuz" 2>/dev/null || true
fi
if [ ! -f "$4/initrd.img" ]; then
	cp -L "$2"/boot/initrd.img-* "$4/initrd.img" 2>/dev/null || true
fi
mke2fs -q -t ext4 -L codebyr-root -d "$2" "$3"
'
if [ "$(id -u)" -ne 0 ] && command -v fakeroot >/dev/null 2>&1; then
	fakeroot -- bash -c "$CREER_IMG" _ "$ROOTFS_TAR" "$WORK/root" "$IMG" "$DIR"
else
	bash -c "$CREER_IMG" _ "$ROOTFS_TAR" "$WORK/root" "$IMG" "$DIR"
fi

(
	cd "$DIR"
	sha256sum "$(basename "$IMG")" >> SHA256SUMS
)

echo "==> Image QEMU prête : $IMG"
echo "    Lancer avec : ./scripts/run-qemu.sh --dir \"$DIR\""
