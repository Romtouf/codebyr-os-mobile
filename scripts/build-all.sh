#!/usr/bin/env bash
# Codebyr OS Mobile — recette de build multi-cibles reproductible et signable GPG.
#
# Assemble successivement plusieurs cibles arm64 (QEMU, MediaTek Halium,
# Snapdragon mainline/Halium) avec un SOURCE_DATE_EPOCH unique, génère un
# SHA256SUMS consolidé et, si CODEBYR_GPG_KEY est défini, le signe via GPG.
#
# Usage :
#   ./scripts/build-all.sh --list
#   ./scripts/build-all.sh --targets qemu-arm64,begonia,oneplus-enchilada --dry-run
#   SOURCE_DATE_EPOCH=1760000000 CODEBYR_GPG_KEY=<fpr> \
#     ./scripts/build-all.sh --targets qemu-arm64,begonia,oneplus-enchilada,oneplus-fajita
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
REPO="${CODEBYR_REPO:-$(cd "$HERE/.." && pwd)}"

TARGETS="qemu-arm64,begonia,oneplus-enchilada,oneplus-fajita"
OUT="$REPO/build/release"
MIRROR="${DEBIAN_MIRROR:-https://deb.debian.org/debian}"
SNAPSHOT="${DEBIAN_SNAPSHOT:-}"
HALIUM_REPO="${CODEBYR_HALIUM_REPO:-}"
LIST_ONLY=0
DRY_RUN=0

while [ $# -gt 0 ]; do
	case "$1" in
		--list) LIST_ONLY=1; shift ;;
		--targets) TARGETS="$2"; shift 2 ;;
		--all)
			TARGETS=""
			for p in "$REPO"/devices/*/device.json; do
				[ -f "$p" ] || continue
				c="$(basename "$(dirname "$p")")"
				TARGETS="${TARGETS}${TARGETS:+,}${c}"
			done
			shift
			;;
		--out) OUT="$2"; shift 2 ;;
		--mirror) MIRROR="$2"; shift 2 ;;
		--snapshot) SNAPSHOT="$2"; shift 2 ;;
		--halium-repo) HALIUM_REPO="$2"; shift 2 ;;
		--dry-run) DRY_RUN=1; shift ;;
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

if [ "$LIST_ONLY" = "1" ]; then
	python3 -B - "$REPO" <<'PY'
import json, pathlib, sys
racine = pathlib.Path(sys.argv[1]) / "devices"
print("%-26s %-20s %-26s %s" % ("CIBLE", "BACKEND", "STATUT", "NOM"))
for p in sorted(racine.glob("*/device.json")):
    d = json.loads(p.read_text(encoding="utf-8"))
    print("%-26s %-20s %-26s %s" % (d["codename"], d["backend"], d.get("statut", "inconnu"), d["nom"]))
PY
	exit 0
fi

# Reproductibilité : un même SOURCE_DATE_EPOCH pour l'ensemble du lot.
if [ -z "${SOURCE_DATE_EPOCH:-}" ]; then
	if command -v git >/dev/null 2>&1 && git -C "$REPO" rev-parse HEAD >/dev/null 2>&1; then
		SOURCE_DATE_EPOCH="$(git -C "$REPO" log -1 --pretty=%ct)"
	else
		SOURCE_DATE_EPOCH="1760000000"
	fi
fi
export SOURCE_DATE_EPOCH

VERSION="$(tr -d ' \t\r\n' < "$REPO/VERSION")"
IFS=',' read -r -a LISTE_CIBLES <<< "$TARGETS"

# Validation préalable de toutes les cibles et backends (échec fermé avant tout build).
for cible in "${LISTE_CIBLES[@]}"; do
	[ -n "$cible" ] || continue
	dev_json="$REPO/devices/$cible/device.json"
	[ -f "$dev_json" ] || { echo "ERREUR : cible inconnue : $cible ($dev_json absent)." >&2; exit 1; }
	backend="$(python3 -B -c 'import json,sys; print(json.load(open(sys.argv[1], encoding="utf-8"))["backend"])' "$dev_json" | tr -d '\r')"
	[ -f "$REPO/backends/$backend/backend.json" ] || {
		echo "ERREUR : backend '$backend' introuvable pour la cible '$cible'." >&2
		exit 1
	}
done

echo "==> Codebyr OS Mobile $VERSION — build multi-cibles reproductible"
echo "    SOURCE_DATE_EPOCH : $SOURCE_DATE_EPOCH"
echo "    Cibles            : ${LISTE_CIBLES[*]}"
echo "    Sortie            : $OUT"
[ -n "$SNAPSHOT" ] && echo "    Snapshot Debian   : $SNAPSHOT"
[ -n "$HALIUM_REPO" ] && echo "    Dépôt Halium      : $HALIUM_REPO"

if [ "$DRY_RUN" = "1" ]; then
	for cible in "${LISTE_CIBLES[@]}"; do
		[ -n "$cible" ] || continue
		dev_json="$REPO/devices/$cible/device.json"
		info="$(python3 -B -c 'import json,sys; d=json.load(open(sys.argv[1], encoding="utf-8")); print(d["backend"], "|", d.get("statut", "inconnu"))' "$dev_json" | tr -d '\r')"
		echo "  [PLAN] $cible ($info) -> $OUT/$cible"
	done
	echo "Mode --dry-run : toutes les cibles et leurs backends sont valides."
	exit 0
fi

mkdir -p "$OUT"

for cible in "${LISTE_CIBLES[@]}"; do
	[ -n "$cible" ] || continue
	cible_out="$OUT/$cible"
	mkdir -p "$cible_out"

	ARGS=(--device "$cible" --out "$cible_out" --mirror "$MIRROR")
	[ -n "$SNAPSHOT" ] && ARGS+=(--snapshot "$SNAPSHOT")
	[ -n "$HALIUM_REPO" ] && ARGS+=(--halium-repo "$HALIUM_REPO")

	echo ""
	echo "================================================================"
	echo "==> Construction de la cible : $cible"
	echo "================================================================"
	CODEBYR_REPO="$REPO" bash "$REPO/scripts/build-rootfs.sh" "${ARGS[@]}"

	if [ "$cible" = "qemu-arm64" ]; then
		CODEBYR_REPO="$REPO" bash "$REPO/scripts/build-qemu-image.sh" --dir "$cible_out"
	elif [ -f "$REPO/devices/$cible/installer-halium.sh" ]; then
		# Mode local sûr (sans --installer-userdata) : fabrique uniquement rootfs.img.
		CODEBYR_REPO="$REPO" bash "$REPO/devices/$cible/installer-halium.sh" --dir "$cible_out"
	elif [ -f "$REPO/devices/$cible/build-bootimg.sh" ] && command -v mkbootimg >/dev/null 2>&1; then
		CODEBYR_REPO="$REPO" bash "$REPO/devices/$cible/build-bootimg.sh" --device "$cible" --dir "$cible_out"
	fi
done

# Empreintes consolidées triées de façon déterministe + signature GPG optionnelle.
(
	cd "$OUT"
	find . -maxdepth 2 -type f \( -name '*.tar' -o -name '*.img' \) \
		| sed 's|^\./||' | LC_ALL=C sort | xargs -r sha256sum > SHA256SUMS
	if [ -n "${CODEBYR_GPG_KEY:-}" ] && command -v gpg >/dev/null 2>&1; then
		gpg --batch --yes --armor --detach-sign --local-user "$CODEBYR_GPG_KEY" \
			--output SHA256SUMS.asc SHA256SUMS
		echo "==> Signature GPG produite : $OUT/SHA256SUMS.asc"
	fi
)

python3 -B -c '
import json, pathlib, sys
out, version, epoch, snapshot, cibles = sys.argv[1:6]
meta = {
    "version": version,
    "source_date_epoch": int(epoch),
    "debian_snapshot": snapshot or None,
    "cibles": [c for c in cibles.split(",") if c],
}
(pathlib.Path(out) / "BUILD_INFO.json").write_text(
    json.dumps(meta, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
)
' "$OUT" "$VERSION" "$SOURCE_DATE_EPOCH" "$SNAPSHOT" "$TARGETS"

echo ""
echo "==> Lot reproductible terminé : $OUT"
echo "    Empreintes : $OUT/SHA256SUMS"
echo "    Métadonnées: $OUT/BUILD_INFO.json"
