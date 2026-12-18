#!/bin/sh
# Codebyr OS Mobile — pont Wayland Halium (hwcomposer/libhybris -> kwin_wayland).
#
# Installé uniquement par codebyr-backend-halium-* dans /usr/lib/codebyr/session-halium-wayland.
# Garantit :
#   · zéro Xwayland (Wayland pur) ;
#   · exposition canonique de wayland-0 dans $XDG_RUNTIME_DIR pour codebyr-uid ;
#   · isolation du rendu hwcomposer sur l'hôte (les Espaces sans GPU dessinent
#     en rendu logiciel sur wayland-0 sans toucher à /dev/mali* ni Binder).
set -eu

export XDG_SESSION_TYPE=wayland
export XDG_CURRENT_DESKTOP=KDE
export QT_QPA_PLATFORM=wayland
export GDK_BACKEND=wayland
export KWIN_DRM_NO_AMS=1
export QT_WAYLAND_DISABLE_WINDOWDECORATION=1

# Mode 0a : compositeur Wayland pour l'écran de connexion SDDM (hwcomposer sans KMS).
# phoc est lui-même le compositeur hwcomposer : il doit utiliser EGL_PLATFORM=hwcomposer
# (jamais wayland, qui le ferait se comporter en client Wayland).
if [ "${1:-}" = "--greeter" ]; then
	if [ -x /usr/bin/phoc ] && [ -f /etc/codebyr/phoc-hwcomposer.ini ]; then
		export WLR_BACKENDS=hwcomposer
		export EGL_PLATFORM=hwcomposer
		export HYBRIS_EGLPLATFORM=hwcomposer
		exec /usr/bin/phoc -C /etc/codebyr/phoc-hwcomposer.ini
	fi
	printf 'codebyr : phoc hwcomposer introuvable pour le greeter SDDM.\n' >&2
	exit 1
fi

# Mode 0b : démarrage de la session Plasma Mobile imbriquée sur la socket parente
# isolée de phoc ; startplasma-wayland lance un unique kwin_wayland (sans Xwayland)
# qui publie wayland-0 dans le XDG_RUNTIME_DIR canonique sans collision.
if [ "${1:-}" = "--nested-kwin" ]; then
	export XDG_RUNTIME_DIR="${CODEBYR_ORIG_XDG:-$XDG_RUNTIME_DIR}"
	export WAYLAND_DISPLAY="${CODEBYR_HWC_XDG}/${WAYLAND_DISPLAY:-wayland-0}"
	export EGL_PLATFORM=wayland
	export HYBRIS_EGLPLATFORM=wayland
	if command -v systemctl >/dev/null 2>&1; then
		systemctl --user import-environment WAYLAND_DISPLAY EGL_PLATFORM HYBRIS_EGLPLATFORM QT_QPA_PLATFORM 2>/dev/null || true
	fi
	exec /usr/bin/codebyr-mobile-session
fi

# 1. Si un compositeur hwcomposer externe (ex. wlroots-hwc / phoc-hwc) sert déjà
#    une socket parente, kwin_wayland tourne imbriqué et publie wayland-0.
if [ -n "${HALIUM_PARENT_WAYLAND:-}" ] && [ -S "${XDG_RUNTIME_DIR:-}/$HALIUM_PARENT_WAYLAND" ]; then
	export WAYLAND_DISPLAY="$HALIUM_PARENT_WAYLAND"
	export EGL_PLATFORM=wayland
	export HYBRIS_EGLPLATFORM=wayland
	exec /usr/bin/dbus-run-session -- \
		/usr/bin/kwin_wayland --socket wayland-0 --exit-with-session=/usr/bin/codebyr-mobile-session
fi

# 2. Si kwin_wayland dispose du greffon hwcomposer (paquet Halium/Droidian),
#    démarrage direct sans couche intermédiaire.
if [ -e /usr/lib/aarch64-linux-gnu/qt6/plugins/org.kde.kwin.waylandbackends/KWinWaylandHwcomposerBackend.so ] \
		|| [ -e /usr/lib/aarch64-linux-gnu/qt5/plugins/org.kde.kwin.waylandbackends/KWinWaylandHwcomposerBackend.so ]; then
	export EGL_PLATFORM=hwcomposer
	export HYBRIS_EGLPLATFORM=hwcomposer
	exec /usr/bin/dbus-run-session -- \
		/usr/bin/kwin_wayland --hwcomposer --socket wayland-0 --exit-with-session=/usr/bin/codebyr-mobile-session
fi

# 3. Pont Wayland wlroots/hwcomposer (phoc sans Xwayland) dans un sous-répertoire
#    runtime privé, hébergeant kwin_wayland qui expose wayland-0 dans $XDG_RUNTIME_DIR.
if [ -x /usr/bin/phoc ] && [ -f /etc/codebyr/phoc-hwcomposer.ini ]; then
	export WLR_BACKENDS=hwcomposer
	export EGL_PLATFORM=hwcomposer
	export HYBRIS_EGLPLATFORM=hwcomposer
	CODEBYR_ORIG_XDG="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
	CODEBYR_HWC_XDG="${CODEBYR_ORIG_XDG}/codebyr-hwc"
	mkdir -p "$CODEBYR_HWC_XDG"
	chmod 700 "$CODEBYR_HWC_XDG"
	export CODEBYR_ORIG_XDG CODEBYR_HWC_XDG
	export XDG_RUNTIME_DIR="$CODEBYR_HWC_XDG"
	exec /usr/bin/phoc -C /etc/codebyr/phoc-hwcomposer.ini -E \
		"/usr/lib/codebyr/session-halium-wayland --nested-kwin"
fi

# 4. Échec fermé : pas de repli silencieux vers X11.
printf 'codebyr : aucun backend Wayland hwcomposer détecté sur cet appareil Halium.\n' >&2
printf '          Installez le greffon hwcomposer ou démarrez le pont HALIUM_PARENT_WAYLAND.\n' >&2
exit 1
