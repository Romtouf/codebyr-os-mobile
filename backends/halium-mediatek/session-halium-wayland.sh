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
export EGL_PLATFORM=wayland
export HYBRIS_EGLPLATFORM=wayland
export KWIN_DRM_NO_AMS=1
export QT_WAYLAND_DISABLE_WINDOWDECORATION=1

# 1. Si un compositeur hwcomposer externe (ex. wlroots-hwc / phoc-hwc) sert déjà
#    une socket parente, kwin_wayland tourne imbriqué et publie wayland-0.
if [ -n "${HALIUM_PARENT_WAYLAND:-}" ] && [ -S "${XDG_RUNTIME_DIR:-}/$HALIUM_PARENT_WAYLAND" ]; then
	export WAYLAND_DISPLAY="$HALIUM_PARENT_WAYLAND"
	exec /usr/bin/dbus-run-session -- \
		/usr/bin/kwin_wayland --socket wayland-0 --exit-with-session=/usr/bin/startplasma-mobile
fi

# 2. Si kwin_wayland dispose du greffon hwcomposer (paquet Halium/Droidian),
#    démarrage direct sans couche intermédiaire.
if [ -e /usr/lib/aarch64-linux-gnu/qt6/plugins/org.kde.kwin.waylandbackends/KWinWaylandHwcomposerBackend.so ] \
		|| [ -e /usr/lib/aarch64-linux-gnu/qt5/plugins/org.kde.kwin.waylandbackends/KWinWaylandHwcomposerBackend.so ]; then
	exec /usr/bin/dbus-run-session -- \
		/usr/bin/kwin_wayland --hwcomposer --socket wayland-0 --exit-with-session=/usr/bin/codebyr-mobile-session
fi

# 3. Pont Wayland wlroots/hwcomposer (phoc sans Xwayland) hébergeant kwin_wayland.
if [ -x /usr/bin/phoc ] && [ -f /etc/codebyr/phoc-hwcomposer.ini ]; then
	export WLR_BACKENDS=hwcomposer
	exec /usr/bin/phoc -C /etc/codebyr/phoc-hwcomposer.ini -E \
		"/usr/bin/dbus-run-session -- /usr/bin/kwin_wayland --socket wayland-0 --exit-with-session=/usr/bin/codebyr-mobile-session"
fi

# 4. Échec fermé : pas de repli silencieux vers X11.
printf 'codebyr : aucun backend Wayland hwcomposer détecté sur cet appareil Halium.\n' >&2
printf '          Installez le greffon hwcomposer ou démarrez le pont HALIUM_PARENT_WAYLAND.\n' >&2
exit 1
