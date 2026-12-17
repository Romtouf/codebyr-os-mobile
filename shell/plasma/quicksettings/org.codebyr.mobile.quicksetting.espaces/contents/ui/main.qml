import org.kde.plasma.private.mobileshell.quicksettingsplugin as QS
import org.kde.plasma.plasma5support as Plasma5Support

QS.QuickSetting {
    id: racine
    text: "Espaces"
    status: "Sceau"
    icon: "codebyr-logo"
    enabled: false

    Plasma5Support.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []
        onNewData: function (src) { disconnectSource(src); }
    }

    function toggle() {
        exec.connectSource("sh -c 'setsid -f /usr/bin/codebyr-mobile-sceau >/dev/null 2>&1 || (/usr/bin/codebyr-mobile-sceau >/dev/null 2>&1 &)'");
    }
}
