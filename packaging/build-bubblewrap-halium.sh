#!/bin/bash
# Codebyr OS Mobile — recompile le paquet officiel Debian trixie-security
# bubblewrap 0.12.0-1~deb13u1 (arm64) avec -Dassume_kernel=4.14.0 pour les
# noyaux Halium 4.14–5.4.
#
# Pourquoi :
#   · Debian trixie compile bubblewrap 0.12.0 avec -Dassume_kernel=5.10.0, ce qui
#     exige openat2() (Linux >= 5.6) et échoue par ENOSYS sur les noyaux Halium 4.14.
#   · Rétrograder vers Debian bookworm (0.8.0) casserait flatpak 1.16 (Depends:
#     bubblewrap >= 0.10.0~) et retirerait les correctifs 0.12.0 (GHSA-pxhw-h44j-8pfx,
#     CVE-2026-41163, suppression totale du mode setuid).
#   · Recompiler les sources officielles Debian trixie-security 0.12.0-1~deb13u1
#     avec l'option Meson officielle -Dassume_kernel=4.14.0 conserve TOUS les
#     correctifs 0.12.0 + le repli sûr safe_openat.c + Flatpak 1.16 / Discover.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO="${CODEBYR_REPO:-$(cd "$SCRIPT_DIR/.." && pwd)}"
OUT_DIR="${CODEBYR_DIST_DIR:-$REPO/packaging/dist}"
MIRROR="${CODEBYR_DEBIAN_MIRROR:-https://deb.debian.org/debian}"
BWRAP_UPSTREAM="0.12.0"
BWRAP_DEBIAN="0.12.0-1~deb13u1"
BWRAP_CODEBYR="${BWRAP_DEBIAN}+codebyrhalium1"
OUT_DEB="$OUT_DIR/bubblewrap_${BWRAP_CODEBYR}_arm64.deb"
FORCE=0

while [ $# -gt 0 ]; do
	case "$1" in
		--force) FORCE=1; shift ;;
		--out) OUT_DIR="$2"; OUT_DEB="$OUT_DIR/bubblewrap_${BWRAP_CODEBYR}_arm64.deb"; shift 2 ;;
		-h|--help)
			echo "Usage : $0 [--force] [--out <dossier>]"
			exit 0
			;;
		*) echo "Option inconnue : $1" >&2; exit 2 ;;
	esac
done

if [ "$FORCE" = "0" ] && [ -f "$OUT_DEB" ]; then
	echo "==> Paquet déjà présent : $OUT_DEB"
	exit 0
fi

for cmd in mmdebstrap dpkg-deb python3; do
	command -v "$cmd" >/dev/null 2>&1 || { echo "ERREUR : $cmd manquant." >&2; exit 1; }
done

mkdir -p "$OUT_DIR"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

echo "==> Téléchargement et vérification SHA-256 des sources Debian trixie bubblewrap $BWRAP_DEBIAN"
BASE="$MIRROR/pool/main/b/bubblewrap"
mkdir -p "$WORK/src" "$WORK/out"
python3 - "$BASE" "$WORK/src" "$BWRAP_UPSTREAM" "$BWRAP_DEBIAN" <<'PY'
import hashlib, os, re, sys, urllib.request

base, dst, up, deb = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4]
fichiers = (
    f"bubblewrap_{deb}.dsc",
    f"bubblewrap_{up}.orig.tar.xz",
    f"bubblewrap_{deb}.debian.tar.xz",
    f"bubblewrap_{deb}_arm64.deb",
)
for fn in fichiers:
    urllib.request.urlretrieve(f"{base}/{fn}", os.path.join(dst, fn))

dsc = open(os.path.join(dst, f"bubblewrap_{deb}.dsc"), encoding="utf-8").read()
for fn in (f"bubblewrap_{up}.orig.tar.xz", f"bubblewrap_{deb}.debian.tar.xz"):
    m = re.search(r"([0-9a-f]{64})\s+\d+\s+" + re.escape(fn), dsc)
    if not m:
        raise SystemExit(f"ERREUR : empreinte SHA-256 absente du .dsc pour {fn}")
    got = hashlib.sha256(open(os.path.join(dst, fn), "rb").read()).hexdigest()
    if got != m.group(1):
        raise SystemExit(f"ERREUR : SHA-256 invalide pour {fn} ({got} != {m.group(1)})")
PY

cat > "$WORK/compile.sh" <<EOF
#!/bin/sh
set -eu
mkdir -p /tmp/build /tmp/out
tar -C /tmp/build -xf /tmp/src/bubblewrap_${BWRAP_UPSTREAM}.orig.tar.xz
cd /tmp/build/bubblewrap-${BWRAP_UPSTREAM}
tar -xf /tmp/src/bubblewrap_${BWRAP_DEBIAN}.debian.tar.xz
if [ -f debian/patches/series ]; then
	while read -r p; do
		case "\$p" in ""|\#*) continue ;; esac
		patch -p1 < "debian/patches/\$p"
	done < debian/patches/series
fi
meson setup _build \\
	--prefix=/usr \\
	--buildtype=release \\
	-Dassume_kernel=4.14.0 \\
	-Dman=disabled \\
	-Dtests=false \\
	-Dselinux=enabled \\
	-Dbash_completion=disabled \\
	-Dzsh_completion=disabled \\
	-Dc_args="-O2 -fPIE -fstack-protector-strong -D_FORTIFY_SOURCE=2" \\
	-Dc_link_args="-pie -Wl,-z,relro,-z,now"
ninja -C _build
strip --strip-unneeded _build/bwrap
cp _build/bwrap /tmp/out/bwrap
EOF
chmod 755 "$WORK/compile.sh"

echo "==> Compilation arm64 bubblewrap $BWRAP_UPSTREAM (-Dassume_kernel=4.14.0)"
mmdebstrap \
	--architectures=arm64 \
	--variant=minbase \
	--include=gcc,libc6-dev,meson,ninja-build,pkgconf,libcap-dev,libselinux1-dev,patch,xz-utils,binutils \
	--customize-hook="copy-in \"$WORK/src\" \"$WORK/compile.sh\" /tmp" \
	--customize-hook='chroot "$1" /bin/sh /tmp/compile.sh' \
	--customize-hook="copy-out /tmp/out \"$WORK\"" \
	trixie /dev/null "$MIRROR"

mkdir -p "$WORK/deb"
dpkg-deb -R "$WORK/src/bubblewrap_${BWRAP_DEBIAN}_arm64.deb" "$WORK/deb"
cp "$WORK/out/bwrap" "$WORK/deb/usr/bin/bwrap"
chmod 755 "$WORK/deb/usr/bin/bwrap"
sed -i "s/^Version: .*/Version: ${BWRAP_CODEBYR}/" "$WORK/deb/DEBIAN/control"
(cd "$WORK/deb" && find usr -type f -print0 | sort -z | xargs -0 md5sum > DEBIAN/md5sums)
if [ -n "${SOURCE_DATE_EPOCH:-}" ]; then
	find "$WORK/deb" -exec touch -h -d "@$SOURCE_DATE_EPOCH" {} +
fi
dpkg-deb --root-owner-group -b "$WORK/deb" "$OUT_DEB"
echo "==> Paquet Halium prêt : $OUT_DEB"
