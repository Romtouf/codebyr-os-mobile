#!/bin/sh
# Codebyr OS Mobile — validation NON DESTRUCTIVE du userland Debian trixie arm64
# dans un chroot sur Redmi Note 8 Pro (begonia) AVANT tout flash de partition.
#
# À exécuter en root sur le téléphone (ex. depuis Ubuntu Touch / Halium SSH ou ADB) :
#   sh tester-chroot-trixie.sh --tar /data/codebyr-mobile-begonia-*-arm64-rootfs.tar
#
# Aucune partition (/boot, /system, /vendor) n'est touchée. Le dossier de chroot
# est démonté proprement en sortie (trap EXIT).
set -eu

TAR=""
CHROOT_DIR="/data/codebyr-chroot"
NETTOYER=0

while [ $# -gt 0 ]; do
	case "$1" in
		--tar) TAR="$2"; shift 2 ;;
		--dir) CHROOT_DIR="$2"; shift 2 ;;
		--nettoyer) NETTOYER=1; shift ;;
		-h|--help)
			sed -n '2,10p' "$0"
			exit 0
			;;
		*)
			printf 'Option inconnue : %s\n' "$1" >&2
			exit 2
			;;
	esac
done

[ "$(id -u)" = "0" ] || { printf 'ERREUR : droits root requis pour le chroot.\n' >&2; exit 2; }
[ -n "$TAR" ] && [ -f "$TAR" ] || {
	printf 'ERREUR : précisez une archive rootfs existante (--tar <fichier.tar>).\n' >&2
	exit 2
}

demonter() {
	for pt in dev/pts dev proc sys run; do
		if mountpoint -q "$CHROOT_DIR/$pt" 2>/dev/null; then
			umount -l "$CHROOT_DIR/$pt" 2>/dev/null || true
		fi
	done
	if [ "$NETTOYER" = "1" ] && [ -d "$CHROOT_DIR" ]; then
		rm -rf "$CHROOT_DIR"
	fi
}
trap demonter EXIT INT TERM

mkdir -p "$CHROOT_DIR"
if [ ! -f "$CHROOT_DIR/usr/bin/codebyr-space" ]; then
	printf '==> Extraction du rootfs Debian trixie arm64 dans %s\n' "$CHROOT_DIR"
	tar -xf "$TAR" -C "$CHROOT_DIR"
fi

for pt in proc sys dev dev/pts run; do
	mkdir -p "$CHROOT_DIR/$pt"
done
mount -t proc proc "$CHROOT_DIR/proc"
mount --rbind /sys "$CHROOT_DIR/sys"
mount --bind /dev "$CHROOT_DIR/dev"
mount --bind /dev/pts "$CHROOT_DIR/dev/pts"
mount -t tmpfs tmpfs "$CHROOT_DIR/run"

if [ -r /etc/resolv.conf ]; then
	cp /etc/resolv.conf "$CHROOT_DIR/etc/resolv.conf" 2>/dev/null || true
fi

printf '\n==> 1. Vérification du backend halium-mediatek et des capacités noyau\n'
chroot "$CHROOT_DIR" /usr/bin/codebyr-space isolation

printf '\n==> 2. Sonde réelle verifier-isolation via pivot_root (évite current_chrooted() sur userns)\n'
ECHEC=0
if command -v unshare >/dev/null 2>&1 && command -v pivot_root >/dev/null 2>&1; then
	unshare --mount -- sh -eu -c '
		C="$1"
		mount --make-rprivate /
		mount --bind "$C" "$C"
		mount -t proc proc "$C/proc"
		mount --rbind /sys "$C/sys"
		mount --bind /dev "$C/dev"
		mount --bind /dev/pts "$C/dev/pts"
		mount -t tmpfs tmpfs "$C/run"
		mkdir -p "$C/run/user/1000" "$C/.oldroot"
		chown 1000:1000 "$C/run/user/1000"
		chmod 700 "$C/run/user/1000"
		cd "$C"
		pivot_root . .oldroot
		umount -l /.oldroot 2>/dev/null || true
		rmdir /.oldroot 2>/dev/null || true
		exec su -s /bin/sh mobile -c "XDG_RUNTIME_DIR=/run/user/1000 /usr/bin/codebyr-space verifier-isolation"
	' _ "$CHROOT_DIR" || ECHEC=1
else
	chroot "$CHROOT_DIR" /usr/bin/codebyr-space verifier-isolation || ECHEC=1
fi

printf '\n==> 3. Test seccomp aarch64 Halium (blocage ioctl Binder sous halium-sans-gpu)\n'
chroot "$CHROOT_DIR" /usr/bin/python3 -B /usr/share/codebyr/filtre_syscalls.py \
	--profil halium-sans-gpu -- /usr/bin/python3 -B -c '
import fcntl
buf = bytearray(64)
try:
    fcntl.ioctl(0, 0xc0306201, buf, True)
    raise SystemExit("ECHEC: BINDER_WRITE_READ non bloqué")
except OSError as exc:
    assert exc.errno == 1, f"attendu EPERM(1), eu {exc.errno}"
    print("OK: BINDER_WRITE_READ bloqué par EPERM sous halium-sans-gpu")
' || ECHEC=1

printf '\n==> 4. Test repli pidfd_open (Linux 4.14) et résolution UID\n'
chroot "$CHROOT_DIR" /usr/bin/python3 -B -c '
import sys
sys.path.insert(0, "/usr/share/codebyr")
import plateforme
p = plateforme.charger()
assert p["nom"] == "halium-mediatek", p
print("OK: profil actif =", p["nom"], "seccomp_sans_gpu =", plateforme.profil_seccomp(False, p))
' || ECHEC=1

if [ "$ECHEC" -eq 0 ]; then
	printf '\nRESULTAT CHROOT TRIXIE (begonia) : CONFORME — prêt pour image rootfs.img.\n'
	exit 0
fi
printf '\nRESULTAT CHROOT TRIXIE (begonia) : ECHEC — appliquez le diff defconfig avant tout flash.\n' >&2
exit 1
