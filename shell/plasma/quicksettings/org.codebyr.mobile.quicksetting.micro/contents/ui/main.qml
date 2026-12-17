import org.kde.plasma.quicksetting 1.0 as QuickSetting
import org.kde.plasma.plasma5support as Plasma5Support

QuickSetting.QuickSetting {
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
