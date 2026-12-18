#!/bin/sh
# Codebyr OS Mobile — pont Wayland Halium Snapdragon (hwcomposer/libhybris -> kwin_wayland).
#
# Installé uniquement par codebyr-backend-halium-snapdragon dans /usr/lib/codebyr/session-halium-wayland.
# Garantit :
#   · zéro Xwayland (Wayland pur) ;
#   · exposition canonique de wayland-0 dans $XDG_RUNTIME_DIR pour codebyr-uid ;
#   · isolation du rendu hwcomposer sur l'hôte (les Espaces sans GPU dessinent
#     en rendu logiciel sur wayland-0 sans toucher à /dev/kgsl-3d0 ni Binder).
set -eu

export XDG_SESSION_TYPE=wayland
export XDG_CURRENT_DESKTOP=KDE
export QT_QPA_PLATFORM=wayland
export GDK_BACKEND=wayland
export KWIN_DRM_NO_AMS=1
export QT_WAYLAND_DISABLE_WINDOWDECORATION=1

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

if [ -n "${HALIUM_PARENT_WAYLAND:-}" ] && [ -S "${XDG_RUNTIME_DIR:-}/$HALIUM_PARENT_WAYLAND" ]; then
	export WAYLAND_DISPLAY="$HALIUM_PARENT_WAYLAND"
	export EGL_PLATFORM=wayland
	export HYBRIS_EGLPLATFORM=wayland
	exec /usr/bin/dbus-run-session -- \
		/usr/bin/kwin_wayland --socket wayland-0 --exit-with-session=/usr/bin/codebyr-mobile-session
fi

if [ -e /usr/lib/aarch64-linux-gnu/qt6/plugins/org.kde.kwin.waylandbackends/KWinWaylandHwcomposerBackend.so ] \
		|| [ -e /usr/lib/aarch64-linux-gnu/qt5/plugins/org.kde.kwin.waylandbackends/KWinWaylandHwcomposerBackend.so ]; then
	export EGL_PLATFORM=hwcomposer
	export HYBRIS_EGLPLATFORM=hwcomposer
	exec /usr/bin/dbus-run-session -- \
		/usr/bin/kwin_wayland --hwcomposer --socket wayland-0 --exit-with-session=/usr/bin/codebyr-mobile-session
fi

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

printf 'codebyr : aucun backend Wayland hwcomposer détecté sur cet appareil Halium Snapdragon.\n' >&2
printf '          Installez le greffon hwcomposer ou démarrez le pont HALIUM_PARENT_WAYLAND.\n' >&2
exit 1
