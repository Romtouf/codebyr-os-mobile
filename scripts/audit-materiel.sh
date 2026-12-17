#!/bin/sh
# Codebyr OS Mobile — script d'audit matériel universel, strictement NON DESTRUCTIF.
#
# Compatible MediaTek ET Snapdragon (mainline, Ubuntu Touch, Droidian, postmarketOS,
# recovery TWRP/ADB). N'écrit sur aucune partition système et ne modifie rien.
#
# Usage (sur le téléphone, via SSH ou « adb push » + « adb shell ») :
#   sh audit-materiel.sh [--sortie /tmp/audit-codebyr.env]
#
# Analysez ensuite le fichier obtenu sur le PC de développement :
#   python3 scripts/analyser_audit.py /tmp/audit-codebyr.env
set -eu

SORTIE=""
while [ $# -gt 0 ]; do
	case "$1" in
		--sortie) SORTIE="$2"; shift 2 ;;
		-h|--help)
			sed -n '2,12p' "$0"
			exit 0
			;;
		*)
			printf 'Option inconnue : %s\n' "$1" >&2
			exit 2
			;;
	esac
done

# Enregistre chaque mesure en clé=valeur si --sortie est demandé, et affiche en clair.
noter() {
	cle="$1"
	val="$2"
	if [ -n "$SORTIE" ]; then
		printf '%s=%s\n' "$cle" "$val" >> "$SORTIE"
	fi
}

section() {
	printf '\n── %s ──\n' "$1"
}

if [ -n "$SORTIE" ]; then
	: > "$SORTIE"
fi

printf 'Codebyr OS Mobile — Audit matériel non destructif\n'

# ── 1. Identité machine & SoC ────────────────────────────────────────────────
section "1. Identité matérielle et SoC"
ARCH="$(uname -m 2>/dev/null || echo inconnu)"
NOYAU="$(uname -r 2>/dev/null || echo inconnu)"
COMPATIBLE=""
if [ -r /proc/device-tree/compatible ]; then
	COMPATIBLE="$(tr '\0' ',' < /proc/device-tree/compatible 2>/dev/null | sed 's/,$//')"
fi
MODELE=""
if [ -r /proc/device-tree/model ]; then
	MODELE="$(tr -d '\0' < /proc/device-tree/model 2>/dev/null || true)"
fi
PROP_DEVICE=""
PROP_PLATFORM=""
if command -v getprop >/dev/null 2>&1; then
	PROP_DEVICE="$(getprop ro.product.device 2>/dev/null || true)"
	PROP_PLATFORM="$(getprop ro.board.platform 2>/dev/null || true)"
fi
RAM_KO="$(awk '/^MemTotal:/ { print $2 }' /proc/meminfo 2>/dev/null || echo 0)"
CPU_HW="$(awk -F: '/^Hardware/ { gsub(/^[ \t]+/, "", $2); print $2; exit }' /proc/cpuinfo 2>/dev/null || true)"

printf '  Architecture : %s\n' "$ARCH"
printf '  Noyau        : %s\n' "$NOYAU"
printf '  Modèle DT    : %s\n' "${MODELE:-non renseigné}"
printf '  Compatible   : %s\n' "${COMPATIBLE:-non renseigné}"
printf '  CPU Hardware : %s\n' "${CPU_HW:-non renseigné}"
printf '  Android prop : device=%s platform=%s\n' "${PROP_DEVICE:-?}" "${PROP_PLATFORM:-?}"
printf '  RAM totale   : %s Ko\n' "$RAM_KO"

noter "ARCH" "$ARCH"
noter "NOYAU" "$NOYAU"
noter "MODELE" "$MODELE"
noter "COMPATIBLE" "$COMPATIBLE"
noter "CPU_HW" "$CPU_HW"
noter "PROP_DEVICE" "$PROP_DEVICE"
noter "PROP_PLATFORM" "$PROP_PLATFORM"
noter "RAM_KO" "$RAM_KO"

# ── 2. Configuration noyau (/proc/config.gz ou /boot/config-*) ───────────────
section "2. Options noyau du Blindage et du matériel"
CONF_TMP=""
if [ -r /proc/config.gz ] && command -v zcat >/dev/null 2>&1; then
	CONF_TMP="/tmp/codebyr-audit-kconfig-$$"
	zcat /proc/config.gz > "$CONF_TMP" 2>/dev/null || CONF_TMP=""
elif [ -r "/boot/config-$NOYAU" ]; then
	CONF_TMP="/boot/config-$NOYAU"
fi

if [ -n "$CONF_TMP" ] && [ -r "$CONF_TMP" ]; then
	printf '  Source config noyau : disponible\n'
	noter "KCONFIG_SOURCE" "oui"
else
	printf '  Source config noyau : ABSENTE (/proc/config.gz illisible)\n'
	noter "KCONFIG_SOURCE" "non"
fi

lire_kconfig() {
	opt="$1"
	if [ -z "$CONF_TMP" ] || [ ! -r "$CONF_TMP" ]; then
		echo "inconnu"
		return
	fi
	if grep -q "^${opt}=y$" "$CONF_TMP"; then
		echo "y"
	elif grep -q "^${opt}=m$" "$CONF_TMP"; then
		echo "m"
	elif grep -q "^# ${opt} is not set$" "$CONF_TMP"; then
		echo "n"
	else
		echo "absent"
	fi
}

for opt in \
	CONFIG_NAMESPACES CONFIG_USER_NS CONFIG_PID_NS CONFIG_NET_NS CONFIG_IPC_NS \
	CONFIG_UTS_NS CONFIG_CGROUPS CONFIG_MEMCG CONFIG_CGROUP_PIDS \
	CONFIG_CGROUP_FREEZER CONFIG_SECCOMP CONFIG_SECCOMP_FILTER \
	CONFIG_BPF_SYSCALL CONFIG_TMPFS_POSIX_ACL CONFIG_EXT4_FS_POSIX_ACL \
	CONFIG_EXT4_FS_SECURITY CONFIG_EXT4_FS_XATTR CONFIG_SECURITY_APPARMOR \
	CONFIG_SECURITY_LANDLOCK CONFIG_SECURITY_SELINUX CONFIG_NF_TABLES \
	CONFIG_ANDROID_PARANOID_NETWORK CONFIG_ANDROID_BINDER_IPC \
	CONFIG_ANDROID_BINDERFS CONFIG_ASHMEM CONFIG_ION CONFIG_DMABUF_HEAPS \
	CONFIG_DM_CRYPT CONFIG_CRYPTO_XTS CONFIG_EXT4_ENCRYPTION \
	CONFIG_FS_ENCRYPTION CONFIG_ZRAM
do
	etat="$(lire_kconfig "$opt")"
	printf '  %-34s : %s\n' "$opt" "$etat"
	noter "$opt" "$etat"
done

case "$CONF_TMP" in
	/tmp/codebyr-audit-kconfig-*) rm -f "$CONF_TMP" ;;
esac

# État noyau en cours d'exécution (sysctl / LSM).
USERNS_SYSCTL="$(cat /proc/sys/kernel/unprivileged_userns_clone 2>/dev/null || echo absent)"
APPARMOR_ACTIF="$(cat /sys/module/apparmor/parameters/enabled 2>/dev/null || echo N)"
SELINUX_ACTIF="$(cat /sys/fs/selinux/enforce 2>/dev/null || echo absent)"
LSM_LISTE="$(cat /sys/kernel/security/lsm 2>/dev/null || echo inconnu)"
printf '  sysctl unprivileged_userns_clone   : %s\n' "$USERNS_SYSCTL"
printf '  AppArmor actif                     : %s\n' "$APPARMOR_ACTIF"
printf '  SELinux enforce                    : %s\n' "$SELINUX_ACTIF"
printf '  LSM actifs                         : %s\n' "$LSM_LISTE"
noter "USERNS_SYSCTL" "$USERNS_SYSCTL"
noter "APPARMOR_ACTIF" "$APPARMOR_ACTIF"
noter "SELINUX_ACTIF" "$SELINUX_ACTIF"
noter "LSM_LISTE" "$LSM_LISTE"

# ── 3. Périphériques GPU, Binder, Modem et groupes Android ───────────────────
section "3. Périphériques GPU, Binder et Modem"
sonder_dev() {
	cle="$1"
	shift
	trouves=""
	for chemin in "$@"; do
		if [ -e "$chemin" ]; then
			info="$(ls -ld "$chemin" 2>/dev/null | awk '{ print $1 ":" $3 ":" $4 }' || echo present)"
			trouves="${trouves}${trouves:+,}${chemin}(${info})"
		fi
	done
	printf '  %-18s : %s\n' "$cle" "${trouves:-aucun}"
	noter "DEV_${cle}" "${trouves:-aucun}"
}

sonder_dev "DRI" /dev/dri/renderD* /dev/dri/card*
sonder_dev "MALI" /dev/mali* /dev/ged /dev/mtk_cmdq
sonder_dev "ADRENO" /dev/kgsl-3d*
sonder_dev "MEM_GPU" /dev/ion /dev/dma_heap/*
sonder_dev "BINDER" /dev/binder /dev/hwbinder /dev/vndbinder /dev/binderfs/*
sonder_dev "MODEM" /dev/wwan* /dev/cdc-wdm* /dev/ccci_md* /dev/ttyC0 /dev/socket/rild /run/ofono

# Groupes Android éventuellement présents.
GID_INET="$(awk -F: '$3 == 3003 { print $1; exit }' /etc/group 2>/dev/null || true)"
GID_GRAPHICS="$(awk -F: '$3 == 1003 { print $1; exit }' /etc/group 2>/dev/null || true)"
printf '  Groupe GID 3003    : %s\n' "${GID_INET:-absent}"
printf '  Groupe GID 1003    : %s\n' "${GID_GRAPHICS:-absent}"
noter "GID_3003" "${GID_INET:-absent}"
noter "GID_1003" "${GID_GRAPHICS:-absent}"

# ── 4. Épreuves réelles non destructives (unshare, bubblewrap, setfacl) ──────
section "4. Épreuves réelles d'isolation (non destructives)"
tester_cmd() {
	cle="$1"
	libelle="$2"
	shift 2
	if "$@" >/dev/null 2>&1; then
		printf '  [OK]    %s\n' "$libelle"
		noter "$cle" "ok"
	else
		printf '  [ECHEC] %s\n' "$libelle"
		noter "$cle" "echec"
	fi
}

if command -v unshare >/dev/null 2>&1; then
	tester_cmd "TEST_UNSHARE_USER" "unshare --user --map-root-user" \
		unshare --user --map-root-user /bin/true
	tester_cmd "TEST_UNSHARE_NET" "unshare --user --map-root-user --net" \
		unshare --user --map-root-user --net /bin/true
	tester_cmd "TEST_UNSHARE_PID" "unshare --user --map-root-user --pid --fork" \
		unshare --user --map-root-user --pid --fork /bin/true
else
	printf '  [INFO]  unshare absent sur ce système\n'
	noter "TEST_UNSHARE_USER" "absent"
	noter "TEST_UNSHARE_NET" "absent"
	noter "TEST_UNSHARE_PID" "absent"
fi

if command -v bwrap >/dev/null 2>&1; then
	tester_cmd "TEST_BWRAP" "bubblewrap (user+pid+net+cap-drop+new-session)" \
		bwrap --ro-bind /usr /usr --ro-bind /etc /etc --symlink usr/bin /bin \
			--symlink usr/lib /lib --proc /proc --dev /dev --tmpfs /tmp \
			--unshare-user --unshare-pid --unshare-net --cap-drop ALL \
			--new-session -- /bin/true
else
	printf '  [INFO]  bubblewrap absent (sera éprouvé dans le chroot Debian trixie)\n'
	noter "TEST_BWRAP" "absent"
fi

if command -v setfacl >/dev/null 2>&1; then
	F_ACL="/tmp/codebyr-audit-acl-$$"
	: > "$F_ACL"
	if setfacl -m u:0:rw "$F_ACL" >/dev/null 2>&1; then
		printf '  [OK]    POSIX ACL (setfacl sur /tmp)\n'
		noter "TEST_SETFACL" "ok"
	else
		printf '  [ECHEC] POSIX ACL (setfacl refusé sur /tmp)\n'
		noter "TEST_SETFACL" "echec"
	fi
	rm -f "$F_ACL"
else
	printf '  [INFO]  setfacl absent sur ce système\n'
	noter "TEST_SETFACL" "absent"
fi

printf '\nAudit terminé sans aucune modification du téléphone.\n'
if [ -n "$SORTIE" ]; then
	printf 'Rapport enregistré dans : %s\n' "$SORTIE"
fi
