import org.kde.plasma.quicksetting 1.0 as QuickSetting
import org.kde.plasma.plasma5support as Plasma5Support

QuickSetting.QuickSetting {
    id: racine
    text: "Jetable"
    status: "Éphémère"
    icon: "io.codebyr.Jetable"
    enabled: false

    Plasma5Support.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []
        onNewData: function (src) { disconnectSource(src); }
    }

    function toggle() {
        exec.connectSource("/usr/bin/codebyr-mobile-sceau --ouvrir jetable");
    }
}
