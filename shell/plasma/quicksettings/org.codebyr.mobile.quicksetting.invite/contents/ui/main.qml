import org.kde.plasma.private.mobileshell.quicksettingsplugin as QS
import org.kde.plasma.plasma5support as Plasma5Support

QS.QuickSetting {
    id: racine
    text: "Mode invité"
    status: "Session vierge"
    icon: "user-identity"
    enabled: false

    Plasma5Support.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []
        onNewData: function (src) { disconnectSource(src); }
    }

    function toggle() {
        exec.connectSource("/usr/bin/codebyr-mobile-invite --basculer");
    }
}
