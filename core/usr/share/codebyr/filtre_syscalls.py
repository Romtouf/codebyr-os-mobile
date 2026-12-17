"""Filtre seccomp complémentaire du Blindage ; échec fermé si indisponible.

Liste de refus volontairement limitée aux interfaces de privilèges et
d'inspection interprocessus. Ce n'est pas une liste exhaustive d'appels sûrs.
libseccomp génère les contrôles d'architecture et le BPF, jamais un assemblage
manuel dépendant des numéros de syscalls de la machine.

── UNE LISTE D'AUTORISATION, DEPUIS LA 1.16.4 ──────────────────────────────
Partir de « tout est permis » laissait passer, par défaut, l'appel qu'un futur
noyau ajoutera. Le filtre n'autorise plus que les appels CONNUS, moins les
refus et les écartés. La bascule a été préparée en MESURANT ce que les
applications réelles des Espaces appellent (MESURE, tools/mesurer_seccomp.py),
et le même outil sert à mesurer une application nouvelle.
"""
import ctypes
import errno
import os
import platform
import sys

from traduction import _

REFUSES = (
    "ptrace", "process_vm_readv", "process_vm_writev", "kcmp",
    "bpf", "perf_event_open", "userfaultfd", "open_by_handle_at",
    "init_module", "finit_module", "delete_module", "kexec_load",
    "kexec_file_load", "reboot", "swapon", "swapoff",
    "add_key", "request_key", "keyctl",
    # io_uring : deux raisons, et la seconde vide le filtre de son sens.
    #
    # C'est d'abord l'une des principales sources de failles d'elevation de
    # privileges du noyau de ces dernieres annees - ChromeOS et Android l'ont
    # desactive pour cela.
    #
    # Surtout, il CONTOURNE seccomp : les operations soumises dans l'anneau
    # (ouvrir, lire, ecrire, se connecter) ne passent pas par les appels
    # systeme correspondants, que le filtre ne voit donc jamais. Laisser
    # io_uring ouvert revient a offrir un second chemin vers tout ce que les
    # lignes precedentes refusent.
    "io_uring_setup", "io_uring_enter", "io_uring_register",
    # Voler un descripteur ouvert a un autre processus : meme famille que
    # process_vm_readv, refuse juste au-dessus.
    "pidfd_getfd",
    # Rejoindre l'espace de noms d'un autre processus - la sortie de bac a
    # sable la plus directe si un descripteur de namespace fuit.
    "setns",
)

# « unshare » n'est VOLONTAIREMENT pas refuse : Firefox construit son propre
# bac a sable avec, et le bloquer desactiverait une protection du navigateur
# pour en ajouter une ici. On ne troque pas une defense contre une autre.
# Les vignettes de Fichiers et les applications Electron s'en servent aussi
# (un bwrap imbriqué, le bac à sable de Chromium). Interdire seulement le
# réseau imbriqué casserait Firefox : il croirait les espaces de noms
# disponibles, puis échouerait à lancer ses onglets.

# ── LES SOCKETS, DEPUIS LA 1.20.0 ───────────────────────────────────────────
# Ce qu'un processus gagne en créant ses propres espaces de noms, c'est
# CAP_NET_ADMIN sur un réseau à lui — et, par là, les parties du noyau les
# plus visées par les failles d'élévation de privilèges de ces dernières
# années : nf_tables (pare-feu, par netlink), x_tables (par une socket brute),
# AF_PACKET, et des protocoles rares que le noyau charge à la demande à la
# première socket ouverte (SCTP, DCCP, TIPC, RDS, AF_ALG, VSOCK…). Aucune
# application d'un Espace n'en a l'usage. « socket » n'est donc plus permis
# sans condition : seules les familles ci-dessous passent, tout autre appel
# reçoit ENOSYS (voir SECURITY.md, « Analyse externe »).
#
# Ce qui reste ouvert, et SECURITY.md le dit : dans un réseau qu'il a créé,
# un processus peut encore régler la gestion du trafic (tc) par NETLINK_ROUTE,
# dont les interfaces réseau et la résolution de noms ont besoin.
AF_UNIX, AF_INET, AF_INET6, AF_NETLINK = 1, 2, 10, 16
SOCK_STREAM, SOCK_DGRAM = 1, 2
SOCK_TYPE_MASK = 0xf        # SOCK_NONBLOCK et SOCK_CLOEXEC vivent au-dessus
NETLINK_ROUTE, NETLINK_KOBJECT_UEVENT = 0, 15
SOCKETS_PERMIS = (
    # (famille, type, protocole) ; None : quel qu'il soit
    (AF_UNIX, None, None),
    (AF_INET, SOCK_STREAM, 0), (AF_INET, SOCK_STREAM, 6),         # TCP
    (AF_INET, SOCK_DGRAM, 0), (AF_INET, SOCK_DGRAM, 17),          # UDP
    (AF_INET, SOCK_DGRAM, 1),                                      # ping (ICMP)
    (AF_INET6, SOCK_STREAM, 0), (AF_INET6, SOCK_STREAM, 6),
    (AF_INET6, SOCK_DGRAM, 0), (AF_INET6, SOCK_DGRAM, 17),
    (AF_INET6, SOCK_DGRAM, 58),                                    # ping (ICMPv6)
    (AF_NETLINK, None, NETLINK_ROUTE),            # interfaces et adresses
    (AF_NETLINK, None, NETLINK_KOBJECT_UEVENT),   # événements udev
)
SOUS_CONDITION = ("socket",)

# Tous les appels x86_64 que connaît libseccomp 2.6.0 (Debian 13). Liste
# FIGÉE, et c'est tout son intérêt : lue à l'exécution,
# elle grandirait avec chaque bibliothèque et laisserait entrer les appels de
# demain. Le Blindage n'autorise que ceux-ci, moins les refus et les écartés :
# un appel ajouté par un futur noyau reçoit ENOSYS, la réponse qui
# fait se rabattre la glibc sur l'appel plus ancien qu'elle sait remplacer.
CONNUS = (
    "read", "write", "open", "close", "stat", "fstat", "lstat", "poll",
    "lseek", "mmap", "mprotect", "munmap", "brk", "rt_sigaction",
    "rt_sigprocmask", "rt_sigreturn", "ioctl", "pread64", "pwrite64", "readv",
    "writev", "access", "pipe", "select", "sched_yield", "mremap", "msync",
    "mincore", "madvise", "shmget", "shmat", "shmctl", "dup", "dup2", "pause",
    "nanosleep", "getitimer", "alarm", "setitimer", "getpid", "sendfile",
    "socket", "connect", "accept", "sendto", "recvfrom", "sendmsg", "recvmsg",
    "shutdown", "bind", "listen", "getsockname", "getpeername", "socketpair",
    "setsockopt", "getsockopt", "clone", "fork", "vfork", "execve", "exit",
    "wait4", "kill", "uname", "semget", "semop", "semctl", "shmdt", "msgget",
    "msgsnd", "msgrcv", "msgctl", "fcntl", "flock", "fsync", "fdatasync",
    "truncate", "ftruncate", "getdents", "getcwd", "chdir", "fchdir", "rename",
    "mkdir", "rmdir", "creat", "link", "unlink", "symlink", "readlink",
    "chmod", "fchmod", "chown", "fchown", "lchown", "umask", "gettimeofday",
    "getrlimit", "getrusage", "sysinfo", "times", "ptrace", "getuid", "syslog",
    "getgid", "setuid", "setgid", "geteuid", "getegid", "setpgid", "getppid",
    "getpgrp", "setsid", "setreuid", "setregid", "getgroups", "setgroups",
    "setresuid", "getresuid", "setresgid", "getresgid", "getpgid", "setfsuid",
    "setfsgid", "getsid", "capget", "capset", "rt_sigpending",
    "rt_sigtimedwait", "rt_sigqueueinfo", "rt_sigsuspend", "sigaltstack",
    "utime", "mknod", "uselib", "personality", "ustat", "statfs", "fstatfs",
    "sysfs", "getpriority", "setpriority", "sched_setparam", "sched_getparam",
    "sched_setscheduler", "sched_getscheduler", "sched_get_priority_max",
    "sched_get_priority_min", "sched_rr_get_interval", "mlock", "munlock",
    "mlockall", "munlockall", "vhangup", "modify_ldt", "pivot_root", "_sysctl",
    "prctl", "arch_prctl", "adjtimex", "setrlimit", "chroot", "sync", "acct",
    "settimeofday", "mount", "umount2", "swapon", "swapoff", "reboot",
    "sethostname", "setdomainname", "iopl", "ioperm", "create_module",
    "init_module", "delete_module", "get_kernel_syms", "query_module",
    "quotactl", "nfsservctl", "getpmsg", "putpmsg", "afs_syscall", "tuxcall",
    "security", "gettid", "readahead", "setxattr", "lsetxattr", "fsetxattr",
    "getxattr", "lgetxattr", "fgetxattr", "listxattr", "llistxattr",
    "flistxattr", "removexattr", "lremovexattr", "fremovexattr", "tkill",
    "time", "futex", "sched_setaffinity", "sched_getaffinity",
    "set_thread_area", "io_setup", "io_destroy", "io_getevents", "io_submit",
    "io_cancel", "get_thread_area", "lookup_dcookie", "epoll_create",
    "epoll_ctl_old", "epoll_wait_old", "remap_file_pages", "getdents64",
    "set_tid_address", "restart_syscall", "semtimedop", "fadvise64",
    "timer_create", "timer_settime", "timer_gettime", "timer_getoverrun",
    "timer_delete", "clock_settime", "clock_gettime", "clock_getres",
    "clock_nanosleep", "exit_group", "epoll_wait", "epoll_ctl", "tgkill",
    "utimes", "vserver", "mbind", "set_mempolicy", "get_mempolicy", "mq_open",
    "mq_unlink", "mq_timedsend", "mq_timedreceive", "mq_notify",
    "mq_getsetattr", "kexec_load", "waitid", "add_key", "request_key",
    "keyctl", "ioprio_set", "ioprio_get", "inotify_init", "inotify_add_watch",
    "inotify_rm_watch", "migrate_pages", "openat", "mkdirat", "mknodat",
    "fchownat", "futimesat", "newfstatat", "unlinkat", "renameat", "linkat",
    "symlinkat", "readlinkat", "fchmodat", "faccessat", "pselect6", "ppoll",
    "unshare", "set_robust_list", "get_robust_list", "splice", "tee",
    "sync_file_range", "vmsplice", "move_pages", "utimensat", "epoll_pwait",
    "signalfd", "timerfd_create", "eventfd", "fallocate", "timerfd_settime",
    "timerfd_gettime", "accept4", "signalfd4", "eventfd2", "epoll_create1",
    "dup3", "pipe2", "inotify_init1", "preadv", "pwritev", "rt_tgsigqueueinfo",
    "perf_event_open", "recvmmsg", "fanotify_init", "fanotify_mark",
    "prlimit64", "name_to_handle_at", "open_by_handle_at", "clock_adjtime",
    "syncfs", "sendmmsg", "setns", "getcpu", "process_vm_readv",
    "process_vm_writev", "kcmp", "finit_module", "sched_setattr",
    "sched_getattr", "renameat2", "seccomp", "getrandom", "memfd_create",
    "kexec_file_load", "bpf", "execveat", "userfaultfd", "membarrier",
    "mlock2", "copy_file_range", "preadv2", "pwritev2", "pkey_mprotect",
    "pkey_alloc", "pkey_free", "statx", "io_pgetevents", "rseq", "uretprobe",
    "pidfd_send_signal", "io_uring_setup", "io_uring_enter",
    "io_uring_register", "open_tree", "move_mount", "fsopen", "fsconfig",
    "fsmount", "fspick", "pidfd_open", "clone3", "close_range", "openat2",
    "pidfd_getfd", "faccessat2", "process_madvise", "epoll_pwait2",
    "mount_setattr", "quotactl_fd", "landlock_create_ruleset",
    "landlock_add_rule", "landlock_restrict_self", "memfd_secret",
    "process_mrelease", "futex_waitv", "set_mempolicy_home_node", "cachestat",
    "fchmodat2", "map_shadow_stack", "futex_wake", "futex_wait",
    "futex_requeue", "statmount", "listmount", "lsm_get_self_attr",
    "lsm_set_self_attr", "lsm_list_modules", "mseal", "setxattrat",
    "getxattrat", "listxattrat", "removexattrat",
)

# Écartés : connus, mais qu'aucune application des Espaces n'a appelés pendant
# les mesures sur la VM (voir docs/decisions.md : Firefox et une vidéo, Fichiers et
# ses vignettes, une application Flatpak, la console). Ils reçoivent ENOSYS,
# comme un appel inconnu. Six candidats de départ ont servi, et restent donc
# permis : quotactl (Firefox, pour la place disque), mount et pivot_root (bwrap
# imbriqué : Flatpak, vignettes de Fichiers — avec eux toute la famille des
# montages, que libmount 2.41 emploie aussi), name_to_handle_at, fanotify_init
# et fanotify_mark (localsearch, la recherche de fichiers de GNOME). Et
# personality, jamais vu, reste permis : il ne sert qu'à lire ou régler un
# modèle d'exécution, et quelques programmes anciens le demandent.
ECARTES = (
    # administration de la machine : heure, noyau, quotas, journal, console
    "acct", "adjtimex", "clock_adjtime", "clock_settime", "settimeofday",
    "sethostname", "setdomainname", "iopl", "ioperm", "modify_ldt",
    "quotactl_fd", "syslog", "vhangup", "lookup_dcookie",
    "sysfs", "_sysctl", "ustat", "uselib",
    # mémoire NUMA et placement de pages d'autres processus
    "mbind", "set_mempolicy", "get_mempolicy", "set_mempolicy_home_node",
    "migrate_pages", "move_pages", "remap_file_pages",
    # mémoire secrète, attributs LSM
    "memfd_secret", "lsm_set_self_attr",
    # jamais implémentés par Linux : ENOSYS quoi qu'il arrive
    "create_module", "get_kernel_syms", "query_module", "nfsservctl",
    "getpmsg", "putpmsg", "afs_syscall", "tuxcall", "security", "vserver",
    "epoll_ctl_old", "epoll_wait_old",
)

# ── ARM64 (aarch64, table asm-generic Linux 6.12 / libseccomp 2.6.0) ─────────
# Liste FIGÉE distincte de CONNUS (x86_64) : l'architecture aarch64 n'a aucun
# appel POSIX hérité antérieur aux variantes *at (open, stat, poll, fork,
# pipe, dup2…) ni les appels spécifiques x86 (arch_prctl, iopl, modify_ldt,
# uretprobe, map_shadow_stack). Tout appel ajouté par un futur noyau reçoit
# ENOSYS, exactement comme sur PC.
CONNUS_AARCH64 = (
    "io_setup", "io_destroy", "io_submit", "io_cancel", "io_getevents",
    "setxattr", "lsetxattr", "fsetxattr", "getxattr", "lgetxattr", "fgetxattr",
    "listxattr", "llistxattr", "flistxattr", "removexattr", "lremovexattr",
    "fremovexattr", "getcwd", "lookup_dcookie", "eventfd2", "epoll_create1",
    "epoll_ctl", "epoll_pwait", "dup", "dup3", "fcntl", "inotify_init1",
    "inotify_add_watch", "inotify_rm_watch", "ioctl", "ioprio_set",
    "ioprio_get", "flock", "mknodat", "mkdirat", "unlinkat", "symlinkat",
    "linkat", "renameat", "umount2", "mount", "pivot_root", "nfsservctl",
    "statfs", "fstatfs", "truncate", "ftruncate", "fallocate", "faccessat",
    "chdir", "fchdir", "chroot", "fchmod", "fchmodat", "fchownat", "fchown",
    "openat", "close", "vhangup", "pipe2", "quotactl", "getdents64", "lseek",
    "read", "write", "readv", "writev", "pread64", "pwrite64", "preadv",
    "pwritev", "sendfile", "pselect6", "ppoll", "signalfd4", "vmsplice",
    "splice", "tee", "readlinkat", "newfstatat", "fstat", "sync", "fsync",
    "fdatasync", "sync_file_range", "timerfd_create", "timerfd_settime",
    "timerfd_gettime", "utimensat", "acct", "capget", "capset", "personality",
    "exit", "exit_group", "waitid", "set_tid_address", "unshare", "futex",
    "set_robust_list", "get_robust_list", "nanosleep", "getitimer",
    "setitimer", "kexec_load", "init_module", "delete_module", "timer_create",
    "timer_gettime", "timer_getoverrun", "timer_settime", "timer_delete",
    "clock_settime", "clock_gettime", "clock_getres", "clock_nanosleep",
    "syslog", "ptrace", "sched_setparam", "sched_setscheduler",
    "sched_getscheduler", "sched_getparam", "sched_setaffinity",
    "sched_getaffinity", "sched_yield", "sched_get_priority_max",
    "sched_get_priority_min", "sched_rr_get_interval", "restart_syscall",
    "kill", "tkill", "tgkill", "sigaltstack", "rt_sigsuspend", "rt_sigaction",
    "rt_sigprocmask", "rt_sigpending", "rt_sigtimedwait", "rt_sigqueueinfo",
    "rt_sigreturn", "setpriority", "getpriority", "reboot", "setregid",
    "setgid", "setreuid", "setuid", "setresuid", "getresuid", "setresgid",
    "getresgid", "setfsuid", "setfsgid", "times", "setpgid", "getpgid",
    "getsid", "setsid", "getgroups", "setgroups", "uname", "sethostname",
    "setdomainname", "getrlimit", "setrlimit", "getrusage", "umask", "prctl",
    "getcpu", "gettimeofday", "settimeofday", "adjtimex", "getpid", "getppid",
    "getuid", "geteuid", "getgid", "getegid", "gettid", "sysinfo", "mq_open",
    "mq_unlink", "mq_timedsend", "mq_timedreceive", "mq_notify",
    "mq_getsetattr", "msgget", "msgctl", "msgrcv", "msgsnd", "semget",
    "semctl", "semtimedop", "semop", "shmget", "shmctl", "shmat", "shmdt",
    "socket", "socketpair", "bind", "listen", "accept", "connect",
    "getsockname", "getpeername", "sendto", "recvfrom", "setsockopt",
    "getsockopt", "shutdown", "sendmsg", "recvmsg", "readahead", "brk",
    "munmap", "mremap", "add_key", "request_key", "keyctl", "clone", "execve",
    "mmap", "fadvise64", "swapon", "swapoff", "mprotect", "msync", "mlock",
    "munlock", "mlockall", "munlockall", "mincore", "madvise",
    "remap_file_pages", "mbind", "get_mempolicy", "set_mempolicy",
    "migrate_pages", "move_pages", "rt_tgsigqueueinfo", "perf_event_open",
    "accept4", "recvmmsg", "wait4", "prlimit64", "fanotify_init",
    "fanotify_mark", "name_to_handle_at", "open_by_handle_at", "clock_adjtime",
    "syncfs", "setns", "sendmmsg", "process_vm_readv", "process_vm_writev",
    "kcmp", "finit_module", "sched_setattr", "sched_getattr", "renameat2",
    "seccomp", "getrandom", "memfd_create", "bpf", "execveat", "userfaultfd",
    "membarrier", "mlock2", "copy_file_range", "preadv2", "pwritev2",
    "pkey_mprotect", "pkey_alloc", "pkey_free", "statx", "io_pgetevents",
    "rseq", "kexec_file_load", "pidfd_send_signal", "io_uring_setup",
    "io_uring_enter", "io_uring_register", "open_tree", "move_mount",
    "fsopen", "fsconfig", "fsmount", "fspick", "pidfd_open", "clone3",
    "close_range", "openat2", "pidfd_getfd", "faccessat2", "process_madvise",
    "epoll_pwait2", "mount_setattr", "quotactl_fd", "landlock_create_ruleset",
    "landlock_add_rule", "landlock_restrict_self", "memfd_secret",
    "process_mrelease", "futex_waitv", "set_mempolicy_home_node", "cachestat",
    "fchmodat2", "futex_wake", "futex_wait", "futex_requeue", "statmount",
    "listmount", "lsm_get_self_attr", "lsm_set_self_attr", "lsm_list_modules",
    "mseal", "setxattrat", "getxattrat", "listxattrat", "removexattrat",
)

ECARTES_AARCH64 = (
    # administration de la machine : heure, noyau, quotas, journal, console
    "acct", "adjtimex", "clock_adjtime", "clock_settime", "settimeofday",
    "sethostname", "setdomainname", "quotactl_fd", "syslog", "vhangup",
    "lookup_dcookie",
    # mémoire NUMA et placement de pages d'autres processus
    "mbind", "set_mempolicy", "get_mempolicy", "set_mempolicy_home_node",
    "migrate_pages", "move_pages", "remap_file_pages",
    # mémoire secrète, attributs LSM, appel jamais implémenté
    "memfd_secret", "lsm_set_self_attr", "nfsservctl",
)

# ── PROFILS HALIUM (Binder ioctl) ───────────────────────────────────────────
# Jamais activés sur bureau ni sur mobile mainline. Sur un noyau Android/Halium,
# le bus IPC Binder utilise le caractère magique 'b' (0x62, bits 8..15 de
# l'argument request d'ioctl).
#   · halium-sans-gpu (Banque, Coffre, Jetable) : tout ioctl 'b' reçoit EPERM,
#     en défense en profondeur au-delà de l'absence de montage /dev/binder*.
#   · halium-gpu (Personnel, Travail, Navigation) : seuls les ioctl client
#     nécessaires à libhybris/libgbinder passent ; les ioctl d'administration
#     (BINDER_SET_CONTEXT_MGR*, BINDER_FREEZE) reçoivent EPERM.
PROFILS = ("mainline", "halium-gpu", "halium-sans-gpu")
BINDER_IOC_MAGIC = 0x62
BINDER_IOC_MASK = 0xff00
BINDER_IOC_VAL = BINDER_IOC_MAGIC << 8
BINDER_IOCTLS_REFUSES = (
    0x40046207,  # BINDER_SET_CONTEXT_MGR
    0x4018620d,  # BINDER_SET_CONTEXT_MGR_EXT
    0x400c620e,  # BINDER_FREEZE
)
BINDER_IOCTLS_PERMIS = (
    0xc0306201,  # BINDER_WRITE_READ (64 bits)
    0x40086203,  # BINDER_SET_IDLE_TIMEOUT
    0x40046205,  # BINDER_SET_MAX_THREADS
    0x40046206,  # BINDER_SET_IDLE_PRIORITY
    0x40046208,  # BINDER_THREAD_EXIT
    0xc0046209,  # BINDER_VERSION
    0x40046210,  # BINDER_ENABLE_ONEWAY_SPAM_DETECTION
    0xc00c6211,  # BINDER_GET_EXTENDED_ERROR
)

# Mode mesure, posé par l'administrateur (« sudo touch »), jamais par un
# Espace : /etc y est en lecture seule. Les écartés — et tout appel absent de
# CONNUS — y sont PERMIS, mais le noyau journalise chaque appel (SCMP_ACT_LOG) :
# on voit ce qu'une application nouvelle réclamerait, sans rien casser ni
# recourir à ptrace, que ce filtre refuse justement. Les refus, eux, tiennent.
MESURE = "/etc/codebyr/seccomp-mesure"

SCMP_ACT_ALLOW = 0x7fff0000
SCMP_ACT_LOG = 0x7ffc0000
SCMP_ACT_ERRNO = 0x00050000
SCMP_FLTATR_CTL_OPTIMIZE = 8
SCMP_CMP_EQ = 4
SCMP_CMP_MASKED_EQ = 7


class _Comparaison(ctypes.Structure):
    """struct scmp_arg_cmp de libseccomp."""
    _fields_ = [("arg", ctypes.c_uint), ("op", ctypes.c_int),
                ("datum_a", ctypes.c_uint64), ("datum_b", ctypes.c_uint64)]


def architecture_courante():
    """Architecture normalisée de la machine courante (x86_64 ou aarch64)."""
    machine = platform.machine().lower()
    if machine in ("aarch64", "arm64"):
        return "aarch64"
    return "x86_64"


def connus_pour(arch="x86_64"):
    """Table figée des appels système connus pour l'architecture demandée."""
    if arch in ("aarch64", "arm64"):
        return CONNUS_AARCH64
    if arch in ("x86_64", "amd64"):
        return CONNUS
    raise ValueError("architecture seccomp non prise en charge : %r" % (arch,))


def ecartes_pour(arch="x86_64"):
    """Appels écartés pour l'architecture demandée."""
    if arch in ("aarch64", "arm64"):
        return ECARTES_AARCH64
    if arch in ("x86_64", "amd64"):
        return ECARTES
    raise ValueError("architecture seccomp non prise en charge : %r" % (arch,))


def autorises(arch=None, profil="mainline"):
    """Ce que le Blindage laisse passer sans condition : les appels connus,
    moins refus, écartés, et ceux qui ne passent que sous condition.

    Sans argument, renvoie la liste x86_64 (compatibilité ascendante) ;
    appliquer() passe explicitement l'architecture de la machine courante."""
    if profil not in PROFILS:
        raise ValueError("profil seccomp inconnu : %r" % (profil,))
    cible = "x86_64" if arch is None else arch
    connus = connus_pour(cible)
    ecartes = ecartes_pour(cible)
    conditionnels = set(SOUS_CONDITION)
    if profil != "mainline":
        conditionnels.add("ioctl")
    return [n for n in connus
            if n not in REFUSES and n not in ecartes and n not in conditionnels]


def comparaisons_socket(famille, type_, protocole):
    """Les arguments de socket() à comparer pour une entrée de SOCKETS_PERMIS :
    (numéro d'argument, opérateur, valeur A, valeur B)."""
    resultat = [(0, SCMP_CMP_EQ, famille, 0)]
    if type_ is not None:
        resultat.append((1, SCMP_CMP_MASKED_EQ, SOCK_TYPE_MASK, type_))
    if protocole is not None:
        resultat.append((2, SCMP_CMP_EQ, protocole, 0))
    return resultat


def comparaisons_ioctl_hors_binder():
    """Partition exacte et disjointe en 8 règles masquées de tout ioctl dont
    l'octet magique (bits 8..15) diffère de 'b' (0x62).

    Chaque règle est mutuellement exclusive avec les autres et avec 0x6200,
    ce qui évite tout conflit d'action dans libseccomp."""
    regles = []
    for bit in range(7, -1, -1):
        masque_bit = 1 << (8 + bit)
        masque_prefixe = (((0xff << (bit + 1)) & 0xff) << 8)
        masque = masque_prefixe | masque_bit
        valeur = (BINDER_IOC_VAL & masque_prefixe) | ((~BINDER_IOC_VAL) & masque_bit)
        regles.append((1, SCMP_CMP_MASKED_EQ, masque, valeur))
    return regles


def comparaisons_ioctl_binder():
    """Condition d'appartenance à la famille ioctl Binder ('b', 0x62)."""
    return (1, SCMP_CMP_MASKED_EQ, BINDER_IOC_MASK, BINDER_IOC_VAL)


def _ajouter_regles_ioctl_halium(lib, contexte, profil):
    numero = lib.seccomp_syscall_resolve_name(b"ioctl")
    if numero < 0:
        raise OSError(errno.ENOSYS, "Règle seccomp impossible : %s" % "ioctl")
    for cmp_ in comparaisons_ioctl_hors_binder():
        tableau = (_Comparaison * 1)(_Comparaison(*cmp_))
        rc = lib.seccomp_rule_add_array(contexte, SCMP_ACT_ALLOW, numero, 1, tableau)
        if rc < 0:
            raise OSError(-rc, "Règle seccomp impossible : %s" % "ioctl hors-binder")
    if profil == "halium-sans-gpu":
        tableau = (_Comparaison * 1)(_Comparaison(*comparaisons_ioctl_binder()))
        rc = lib.seccomp_rule_add_array(contexte, SCMP_ACT_ERRNO | errno.EPERM,
                                        numero, 1, tableau)
        if rc < 0:
            raise OSError(-rc, "Règle seccomp impossible : %s" % "ioctl binder refusé")
        return
    for cmd in BINDER_IOCTLS_REFUSES:
        tableau = (_Comparaison * 1)(_Comparaison(1, SCMP_CMP_EQ, cmd, 0))
        rc = lib.seccomp_rule_add_array(contexte, SCMP_ACT_ERRNO | errno.EPERM,
                                        numero, 1, tableau)
        if rc < 0:
            raise OSError(-rc, "Règle seccomp impossible : %s" % ("ioctl 0x%x" % cmd))
    for cmd in BINDER_IOCTLS_PERMIS:
        tableau = (_Comparaison * 1)(_Comparaison(1, SCMP_CMP_EQ, cmd, 0))
        rc = lib.seccomp_rule_add_array(contexte, SCMP_ACT_ALLOW, numero, 1, tableau)
        if rc < 0:
            raise OSError(-rc, "Règle seccomp impossible : %s" % ("ioctl 0x%x" % cmd))


def appliquer(mesure=None, profil="mainline", arch=None):
    """Pose le filtre sur le processus courant ; tout ce qu'il lance en hérite.

    LISTE D'AUTORISATION depuis la 1.16.4 : ce qui n'est pas autorisé reçoit
    ENOSYS, « appel inexistant » — un appel ajouté par un futur noyau comme un
    écarté. ENOSYS plutôt qu'EPERM : c'est la réponse qui fait se rabattre la
    glibc, et les programmes bien écrits, sur l'appel plus ancien qu'ils
    savent remplacer. Les refus, eux, gardent EPERM : ce sont des interdits.
    """
    if profil not in PROFILS:
        raise OSError(errno.EINVAL, _("Profil seccomp inconnu : %s") % profil)
    cible = architecture_courante() if arch is None else arch
    if mesure is None:
        mesure = os.path.exists(MESURE)
    lib = ctypes.CDLL("libseccomp.so.2", use_errno=True)
    lib.seccomp_init.argtypes = [ctypes.c_uint32]
    lib.seccomp_init.restype = ctypes.c_void_p
    lib.seccomp_syscall_resolve_name.argtypes = [ctypes.c_char_p]
    lib.seccomp_syscall_resolve_name.restype = ctypes.c_int
    lib.seccomp_rule_add.argtypes = [ctypes.c_void_p, ctypes.c_uint32,
                                    ctypes.c_int, ctypes.c_uint]
    # La forme « tableau », et non la forme variadique : ctypes ne sait pas
    # passer une structure par valeur à une fonction variadique.
    lib.seccomp_rule_add_array.argtypes = [ctypes.c_void_p, ctypes.c_uint32, ctypes.c_int,
                                          ctypes.c_uint, ctypes.POINTER(_Comparaison)]
    lib.seccomp_attr_set.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_uint32]
    lib.seccomp_load.argtypes = [ctypes.c_void_p]
    lib.seccomp_release.argtypes = [ctypes.c_void_p]
    contexte = lib.seccomp_init(SCMP_ACT_LOG if mesure else SCMP_ACT_ERRNO | errno.ENOSYS)
    if not contexte:
        raise OSError("Création du filtre seccomp impossible")
    try:
        # Plus de trois cents règles : en arbre binaire, chaque appel n'en
        # examine qu'une dizaine au lieu de les parcourir toutes. Sans effet
        # sur ce qui est permis ou refusé ; ignoré si libseccomp ne le sait pas.
        lib.seccomp_attr_set(contexte, SCMP_FLTATR_CTL_OPTIMIZE, 2)
        regles = [(nom, SCMP_ACT_ERRNO | errno.EPERM) for nom in REFUSES]
        regles += [(nom, SCMP_ACT_ALLOW) for nom in autorises(arch=cible, profil=profil)]
        for nom, action in regles:
            numero = lib.seccomp_syscall_resolve_name(nom.encode("ascii"))
            if numero >= 0:
                rc = lib.seccomp_rule_add(contexte, action, numero, 0)
                if rc < 0:
                    raise OSError(-rc, "Règle seccomp impossible : %s" % nom)
        # socket() : une règle par entrée de SOCKETS_PERMIS. Ce qui n'en
        # vérifie aucune reçoit l'action par défaut — ENOSYS, ou un passage
        # noté au journal en mode mesure.
        numero = lib.seccomp_syscall_resolve_name(b"socket")
        for permis in SOCKETS_PERMIS:
            comparaisons = comparaisons_socket(*permis)
            tableau = (_Comparaison * len(comparaisons))(*[_Comparaison(*c) for c in comparaisons])
            rc = lib.seccomp_rule_add_array(contexte, SCMP_ACT_ALLOW, numero,
                                            len(comparaisons), tableau)
            if rc < 0:
                raise OSError(-rc, "Règle seccomp impossible : %s" % ("socket %r" % (permis,)))
        if profil != "mainline":
            _ajouter_regles_ioctl_halium(lib, contexte, profil)
        rc = lib.seccomp_load(contexte)
        if rc < 0:
            raise OSError(-rc, "Chargement seccomp impossible")
    finally:
        lib.seccomp_release(contexte)


def main(args):
    profil = "mainline"
    if len(args) >= 2 and args[0] == "--profil":
        profil, args = args[1], args[2:]
    if args and args[0] == "--":
        args = args[1:]
    if not args:
        return 2
    try:
        appliquer(profil=profil)
        os.execvp(args[0], args)
    except OSError as exc:
        print(_("Blindage indisponible : %s") % exc, file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
