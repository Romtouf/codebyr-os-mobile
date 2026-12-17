import org.kde.plasma.private.mobileshell.quicksettingsplugin as QS
import org.kde.plasma.plasma5support as Plasma5Support

QS.QuickSetting {
    id: racine
    text: "Micro"
    status: enabled ? "Coupé" : "Actif"
    icon: enabled ? "microphone-sensitivity-muted" : "microphone-sensitivity-high"
    enabled: false

    Plasma5Support.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []
        onNewData: function (src) { disconnectSource(src); }
    }

    function toggle() {
        racine.enabled = !racine.enabled;
        exec.connectSource("/usr/bin/wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle");
    }
}
