#!/bin/bash
# Codebyr OS Mobile — assemble les paquets libhybris 0.0.5.53-1+droidian1
# (incluant le linker Android 10 Q « q.so » indispensable pour DT_ANDROID_RELR)
# avec libhybris-common1 compatible glibc 2.41 (Debian trixie).
#
# Pourquoi :
#   · L'ancienne construction Droidian z6 (glibc 2.41) n'embarquait que mm/n/o.so
#     (Android 6–8) et provoquait un segfault sur tous les appareils Halium 10+
#     (dont begonia) à cause des relocations DT_ANDROID_RELR (0x6fffe000).
#   · La construction Droidian droidian1 inclut q.so (max GLIBC_2.38, zéro
#     GLIBC_PRIVATE sur libhybris-common.so.1, o.so et q.so) ; seuls les linkers
#     historiques Android 6/7 (mm.so, n.so) référencent __libc_fatal@GLIBC_PRIVATE,
#     ce qui impose libc6 >> 2.42.
#   · En conservant mm.so et n.so issus de z6 (glibc 2.41) et en prenant
#     libhybris-common.so.1.0.0, o.so et q.so de droidian1 (tous <= GLIBC_2.38,
#     vérifiés par readelf), le paquet obtenu est 100 % natif glibc 2.41 et
#     prend en charge Android 6, 7, 8, 9 et 10+ sans aucun segfault.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO="${CODEBYR_REPO:-$(cd "$SCRIPT_DIR/.." && pwd)}"
OUT_DIR="${CODEBYR_DIST_DIR:-$REPO/packaging/dist/libhybris-trixie}"
DROIDIAN_POOL="${CODEBYR_DROIDIAN_POOL:-https://production.repo.droidian.org/pool/main/libh/libhybris}"
VER_Z6="0.0.5.53-1+droidian0+z6+git20250520205628.99bb609.next.production"
VER_D1="0.0.5.53-1+droidian1+git20251214160434.9cfe3f5.next.production"
VER_OUT="${VER_D1}+codebyrtrixie1"
FORCE=0

while [ $# -gt 0 ]; do
	case "$1" in
		--force) FORCE=1; shift ;;
		--out) OUT_DIR="$2"; shift 2 ;;
		-h|--help) echo "Usage : $0 [--force] [--out <dossier>]"; exit 0 ;;
		*) echo "Option inconnue : $1" >&2; exit 2 ;;
	esac
done

MARKER="$OUT_DIR/libhybris-common1_${VER_OUT}_arm64.deb"
if [ "$FORCE" = "0" ] && [ -f "$MARKER" ]; then
	echo "==> Paquets libhybris (Android 10 q.so + glibc 2.41) déjà prêts : $OUT_DIR"
	exit 0
fi

for cmd in dpkg-deb python3 readelf; do
	command -v "$cmd" >/dev/null 2>&1 || { echo "ERREUR : $cmd manquant." >&2; exit 1; }
done

mkdir -p "$OUT_DIR"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

echo "==> Téléchargement et vérification ABI glibc 2.41 des paquets libhybris (q.so)"
python3 - "$DROIDIAN_POOL" "$VER_Z6" "$VER_D1" "$VER_OUT" "$WORK" "$OUT_DIR" <<'PY'
import os, re, shutil, subprocess, sys, urllib.parse, urllib.request

pool, vz6, vd1, vout, work, out_dir = sys.argv[1:]

def dl(pkg, ver, dst):
    fn = f"{pkg}_{ver}_arm64.deb"
    url = f"{pool}/{urllib.parse.quote(fn, safe='._-')}"
    urllib.request.urlretrieve(url, dst)

def verifier_pas_de_glibc_242(chemin):
    out = subprocess.check_output(["readelf", "-V", chemin], text=True, stderr=subprocess.DEVNULL)
    if re.search(r"GLIBC_2\.4[2-9]|GLIBC_PRIVATE", out):
        raise SystemExit(f"ERREUR ABI : symbole glibc > 2.41 ou privé détecté dans {chemin}")

# 1. Télécharger libhybris-common1 z6 (mm.so, n.so glibc 2.41) et droidian1 (q.so, o.so, libhybris-common.so.1)
z6_deb = os.path.join(work, "common_z6.deb")
d1_deb = os.path.join(work, "common_d1.deb")
dl("libhybris-common1", vz6, z6_deb)
dl("libhybris-common1", vd1, d1_deb)

z6_dir = os.path.join(work, "z6")
d1_dir = os.path.join(work, "d1")
subprocess.check_call(["dpkg-deb", "-R", z6_deb, z6_dir])
subprocess.check_call(["dpkg-deb", "-R", d1_deb, d1_dir])

# Vérifier que libhybris-common.so.1.0.0, o.so et q.so de droidian1 n'ont AUCUN symbole > GLIBC 2.41 / privé.
lib_rel = "usr/lib/aarch64-linux-gnu"
for rel in (
    f"{lib_rel}/libhybris-common.so.1.0.0",
    f"{lib_rel}/libhybris/linker/o.so",
    f"{lib_rel}/libhybris/linker/q.so",
):
    verifier_pas_de_glibc_242(os.path.join(d1_dir, rel))

# Remplacer mm.so et n.so par ceux compilés pour glibc 2.41 (z6).
for legacy in ("mm.so", "n.so"):
    shutil.copy2(
        os.path.join(z6_dir, lib_rel, "libhybris/linker", legacy),
        os.path.join(d1_dir, lib_rel, "libhybris/linker", legacy),
    )

# Adapter Version et Depends dans DEBIAN/control pour Debian trixie (glibc 2.41).
ctrl_p = os.path.join(d1_dir, "DEBIAN/control")
ctrl = open(ctrl_p, encoding="utf-8").read()
ctrl = re.sub(r"^Version: .*$", f"Version: {vout}", ctrl, flags=re.M)
ctrl = ctrl.replace("libc6 (>> 2.42), libc6 (<< 2.43)", "libc6 (>> 2.41), libc6 (<< 2.42)")
open(ctrl_p, "w", encoding="utf-8").write(ctrl)

# Recalculer md5sums
md5_lines = []
for root, _, files in os.walk(os.path.join(d1_dir, "usr")):
    for f in sorted(files):
        fp = os.path.join(root, f)
        if os.path.islink(fp):
            continue
        h = subprocess.check_output(["md5sum", fp], text=True).split()[0]
        rel = os.path.relpath(fp, d1_dir).replace("\\", "/")
        md5_lines.append(f"{h}  {rel}\n")
open(os.path.join(d1_dir, "DEBIAN/md5sums"), "w", encoding="utf-8").writelines(sorted(md5_lines))

out_common = os.path.join(out_dir, f"libhybris-common1_{vout}_arm64.deb")
subprocess.check_call(["dpkg-deb", "--root-owner-group", "-b", d1_dir, out_common], stdout=subprocess.DEVNULL)

# 2. Télécharger et vérifier les 5 paquets compagnons droidian1 (tous <= GLIBC 2.38).
for pkg in ("libandroid-properties1", "libhardware2", "libmedia1", "libhybris", "libhybris-utils"):
    dst = os.path.join(out_dir, f"{pkg}_{vd1}_arm64.deb")
    dl(pkg, vd1, dst)
    chk = os.path.join(work, f"chk_{pkg}")
    subprocess.check_call(["dpkg-deb", "-x", dst, chk])
    for root, _, files in os.walk(chk):
        for f in files:
            fp = os.path.join(root, f)
            if os.path.islink(fp):
                continue
            with open(fp, "rb") as fh:
                if fh.read(4) == b"\x7fELF":
                    verifier_pas_de_glibc_242(fp)
print("ABI_CHECK_OK")
PY

ls -lh "$OUT_DIR"/*.deb
echo "==> Paquets libhybris Halium (q.so + glibc 2.41) prêts dans $OUT_DIR"
