#!/usr/bin/env bash
# Codebyr OS Mobile — fabrique une image boot.img Android pour OnePlus 6 / 6T (SDM845 mainline).
#
# Fonctionne en mode préparation locale par défaut (jamais de fastboot flash automatique).
# Usage :
#   ./devices/oneplus-enchilada/build-bootimg.sh --dir build/oneplus-enchilada
#   ./devices/oneplus-enchilada/build-bootimg.sh --device oneplus-fajita --dir build/oneplus-fajita
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
REPO="${CODEBYR_REPO:-$(cd "$HERE/../.." && pwd)}"

DEVICE="oneplus-enchilada"
DIR=""
DTB=""

while [ $# -gt 0 ]; do
	case "$1" in
		--device) DEVICE="$2"; shift 2 ;;
		--dir) DIR="$2"; shift 2 ;;
		--dtb) DTB="$2"; shift 2 ;;
		-h|--help)
			sed -n '2,8p' "$0"
			exit 0
			;;
		*)
			echo "ERREUR : option inconnue : $1" >&2
			exit 2
			;;
	esac
done

DEVICE_JSON="$REPO/devices/$DEVICE/device.json"
[ -f "$DEVICE_JSON" ] || { echo "ERREUR : profil introuvable ($DEVICE_JSON)." >&2; exit 1; }
DIR="${DIR:-$REPO/build/$DEVICE}"

VMLINUZ="$DIR/vmlinuz"
INITRD="$DIR/initrd.img"
[ -f "$VMLINUZ" ] || { echo "ERREUR : $VMLINUZ introuvable (construisez d'abord le rootfs)." >&2; exit 1; }
[ -f "$INITRD" ] || { echo "ERREUR : $INITRD introuvable (construisez d'abord le rootfs)." >&2; exit 1; }

command -v mkbootimg >/dev/null 2>&1 || {
	echo "ERREUR : mkbootimg requis (sudo apt install mkbootimg)." >&2
	exit 1
}

read -r CMDLINE DTB_REL PAGESIZE BASE K_OFF R_OFF S_OFF T_OFF < <(
	python3 -B -c '
import json, sys
d = json.load(open(sys.argv[1], encoding="utf-8"))["noyau"]
b = d["android_boot"]
print(d["cmdline"].replace(" ", "\x1f"), d["dtb"], b["pagesize"], b["base"],
      b["kernel_offset"], b["ramdisk_offset"], b["second_offset"], b["tags_offset"])
' "$DEVICE_JSON"
)
CMDLINE="${CMDLINE//$'\x1f'/ }"

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

KERNEL_DTB="$WORK/kernel-dtb"
if [ -z "$DTB" ] && [ -f "$DIR/$(basename "$DTB_REL")" ]; then
	DTB="$DIR/$(basename "$DTB_REL")"
fi
if [ -n "$DTB" ] && [ -f "$DTB" ]; then
	gzip -9 -c "$VMLINUZ" > "$WORK/vmlinuz.gz"
	cat "$WORK/vmlinuz.gz" "$DTB" > "$KERNEL_DTB"
else
	echo "NOTE : DTB $DTB_REL non fourni via --dtb ; empaquetage de vmlinuz seul." >&2
	cp "$VMLINUZ" "$KERNEL_DTB"
fi

OUT_BOOT="$DIR/codebyr-mobile-${DEVICE}-boot.img"
mkbootimg \
	--kernel "$KERNEL_DTB" \
	--ramdisk "$INITRD" \
	--base "$BASE" \
	--pagesize "$PAGESIZE" \
	--kernel_offset "$K_OFF" \
	--ramdisk_offset "$R_OFF" \
	--second_offset "$S_OFF" \
	--tags_offset "$T_OFF" \
	--cmdline "$CMDLINE" \
	-o "$OUT_BOOT"

(cd "$DIR" && sha256sum "$(basename "$OUT_BOOT")" > "$(basename "$OUT_BOOT").sha256")
echo "==> Image boot prête : $OUT_BOOT"
echo "    Test mémoire sans flash : fastboot boot \"$OUT_BOOT\""
