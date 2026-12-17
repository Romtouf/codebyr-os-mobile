// Codebyr OS Mobile — containment natif d'accueil Plasma Mobile 6 pour le lanceur Luma Linux.
import QtQuick
import org.kde.plasma.plasmoid
import org.kde.plasma.private.mobileshell as MobileShell
import org.kde.plasma.private.mobileshell.state as MobileShellState
import org.kde.plasma.private.mobileshell.windowplugin as WindowPlugin

ContainmentItem {
    id: root

    Component.onCompleted: {
        forceActiveFocus();
    }

    Plasmoid.onActivated: {
        if (MobileShellState.ShellDBusClient.isActionDrawerOpen) {
            MobileShellState.ShellDBusClient.closeActionDrawer();
        }
        if (!WindowPlugin.WindowUtil.isShowingDesktop && windowMaximizedTracker.showingWindow) {
            lumaRoot.fermerOverlays();
            WindowPlugin.WindowUtil.isShowingDesktop = true;
        } else if (lumaRoot.overlayActif !== "NONE") {
            lumaRoot.fermerOverlays();
        } else {
            lumaRoot.overlayActif = "APPS";
        }
    }

    WindowPlugin.WindowMaximizedTracker {
        id: windowMaximizedTracker
        screenGeometry: Plasmoid.containment.screenGeometry
    }

    MobileShell.HomeScreen {
        id: homeScreen
        anchors.fill: parent
        plasmoidItem: root

        onResetHomeScreenPosition: lumaRoot.fermerOverlays()
        onHomeTriggered: lumaRoot.fermerOverlays()

        contentItem: LumaLauncherRoot {
            id: lumaRoot
            anchors.fill: parent
            topInset: homeScreen.topMargin
            bottomInset: homeScreen.bottomMargin
        }
    }
}
