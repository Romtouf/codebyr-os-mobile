#!/usr/bin/env bash
# Codebyr OS Mobile — démarre le prototype de référence dans QEMU aarch64.
#
# Écran smartphone vertical (540x1170), tactile simulé (virtio-tablet-pci),
# audio virtio/HDA, réseau natif, KVM automatique sur hôte arm64 ou TCG sur x86_64.
#
# Usage :
#   ./scripts/run-qemu.sh [--dir build/qemu-arm64] [--headless] [--ram 4096]
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
REPO="${CODEBYR_REPO:-$(cd "$HERE/.." && pwd)}"

DIR="$REPO/build/qemu-arm64"
HEADLESS=0
RAM=""
CPUS=""

while [ $# -gt 0 ]; do
	case "$1" in
		--dir) DIR="$2"; shift 2 ;;
		--headless) HEADLESS=1; shift ;;
		--ram) RAM="$2"; shift 2 ;;
		--cpus) CPUS="$2"; shift 2 ;;
		-h|--help)
			sed -n '2,9p' "$0"
			exit 0
			;;
		*)
			echo "ERREUR : option inconnue : $1" >&2
			exit 2
			;;
	esac
done

command -v qemu-system-aarch64 >/dev/null 2>&1 || {
	echo "ERREUR : qemu-system-aarch64 introuvable (apt install qemu-system-arm)." >&2
	exit 1
}

PROFIL="$REPO/devices/qemu-arm64/device.json"
IMG="$DIR/codebyr-mobile-qemu-arm64.ext4"
KERNEL="$DIR/vmlinuz"
INITRD="$DIR/initrd.img"

for f in "$PROFIL" "$IMG" "$KERNEL" "$INITRD"; do
	[ -f "$f" ] || { echo "ERREUR : fichier manquant ($f)." >&2; exit 1; }
done

CMDLINE="$(python3 -B -c 'import json,sys; print(json.load(open(sys.argv[1], encoding="utf-8"))["noyau"]["cmdline"])' "$PROFIL")"
RAM="${RAM:-$(python3 -B -c 'import json,sys; print(json.load(open(sys.argv[1], encoding="utf-8"))["materiel"]["ram_mo"])' "$PROFIL")}"
CPUS="${CPUS:-$(python3 -B -c 'import json,sys; print(json.load(open(sys.argv[1], encoding="utf-8"))["materiel"]["cpus"])' "$PROFIL")}"
LARGEUR="$(python3 -B -c 'import json,sys; print(json.load(open(sys.argv[1], encoding="utf-8"))["ecran"]["largeur"])' "$PROFIL")"
HAUTEUR="$(python3 -B -c 'import json,sys; print(json.load(open(sys.argv[1], encoding="utf-8"))["ecran"]["hauteur"])' "$PROFIL")"

ARCH_HOTE="$(uname -m)"
if [ "$ARCH_HOTE" = "aarch64" ] && [ -w /dev/kvm ]; then
	ACCEL_ARGS=(-enable-kvm -cpu host)
else
	ACCEL_ARGS=(-accel tcg,thread=multi -cpu cortex-a72)
fi

if [ "$HEADLESS" = "1" ]; then
	DISPLAY_ARGS=(-nographic -serial mon:stdio)
else
	DISPLAY_ARGS=(
		-device "virtio-gpu-pci,xres=${LARGEUR},yres=${HAUTEUR}"
		-device virtio-tablet-pci
		-device virtio-keyboard-pci
		-display sdl,gl=off
		-serial stdio
	)
fi

echo "==> Démarrage Codebyr OS Mobile (QEMU aarch64, ${LARGEUR}x${HAUTEUR}, ${RAM} Mo RAM)"
exec qemu-system-aarch64 \
	-machine virt,gic-version=max \
	"${ACCEL_ARGS[@]}" \
	-smp "$CPUS" \
	-m "$RAM" \
	-kernel "$KERNEL" \
	-initrd "$INITRD" \
	-append "$CMDLINE" \
	-drive "if=virtio,file=$IMG,format=raw" \
	-netdev user,id=net0 \
	-device virtio-net-pci,netdev=net0 \
	-device virtio-rng-pci \
	"${DISPLAY_ARGS[@]}"
