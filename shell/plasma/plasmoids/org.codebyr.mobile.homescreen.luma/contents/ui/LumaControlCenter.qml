// Codebyr OS Mobile — Centre de contrôle tactile Luma + Bouclier Codebyr.
import QtQuick
import QtQuick.Layouts
import "LumaCatalog.js" as Catalog

Rectangle {
    id: centre
    property var settings: ({})
    property var palette: Catalog.resolvePalette("EDITORIAL_COPPER", "")
    property var spaces: []
    property var stats: ({ usedRamMb: 0, totalRamMb: 0, freeStorageGb: 0, totalStorageGb: 0, networkName: "", ipAddress: "", volumePercent: 50, isMuted: false })
    property real bottomInset: 22

    signal adjustVolume(string action)
    signal launchSpace(string spaceId)
    signal runCommand(string cmd)
    signal toggleLanguage()
    signal openGallery()
    signal openStudio()
    signal closeRequested()

    readonly property bool estFr: !settings.language || settings.language === "fr"

    color: Qt.rgba(0, 0, 0, 0.56)

    MouseArea {
        anchors.fill: parent
        onClicked: centre.closeRequested()
    }

    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: Math.min(parent.height * 0.84, 680)
        radius: 26
        color: Catalog.qmlAlpha(centre.palette.surface, 0.96)
        border.width: 1.5
        border.color: centre.palette.accent

        // Empêche la fermeture quand on touche l'intérieur du panneau.
        MouseArea { anchors.fill: parent }

        ColumnLayout {
            anchors.fill: parent
            anchors.leftMargin: 18
            anchors.rightMargin: 18
            anchors.topMargin: 16
            anchors.bottomMargin: Math.max(14, centre.bottomInset + 8)
            spacing: 12

            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                LumaIcon { Layout.preferredWidth: 22; Layout.preferredHeight: 22; iconName: "CONTROL"; tint: centre.palette.accent }
                Text {
                    Layout.fillWidth: true
                    text: Catalog.tr(centre.estFr, "Centre de contrôle", "Control Center")
                    color: centre.palette.onSurface
                    font.pixelSize: 20
                    font.bold: true
                }
                Rectangle {
                    Layout.preferredHeight: 32
                    Layout.preferredWidth: 52
                    radius: 16
                    color: centre.palette.elevated
                    border.width: 1
                    border.color: centre.palette.accent
                    Text { anchors.centerIn: parent; text: centre.estFr ? "FR" : "EN"; color: centre.palette.accent; font.pixelSize: 12; font.bold: true }
                    MouseArea { anchors.fill: parent; onClicked: centre.toggleLanguage() }
                }
                Rectangle {
                    Layout.preferredHeight: 32
                    Layout.preferredWidth: 32
                    radius: 16
                    color: centre.palette.elevated
                    border.width: 1
                    border.color: centre.palette.border
                    LumaIcon { anchors.centerIn: parent; width: 16; height: 16; iconName: "CLOSE"; tint: centre.palette.onSurface }
                    MouseArea { anchors.fill: parent; onClicked: centre.closeRequested() }
                }
            }

            Flickable {
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentHeight: pileContenu.implicitHeight
                clip: true

                ColumnLayout {
                    id: pileContenu
                    width: parent.width
                    spacing: 12

                    // 1. Volume PipeWire.
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 56
                        radius: 16
                        color: centre.palette.elevated
                        border.width: 1
                        border.color: centre.palette.border

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 10
                            LumaIcon {
                                Layout.preferredWidth: 20; Layout.preferredHeight: 20
                                iconName: centre.stats.isMuted ? "MUTE" : "VOLUME"
                                tint: centre.palette.accent
                            }
                            Text {
                                Layout.fillWidth: true
                                text: Catalog.tr(centre.estFr, "Volume", "Volume") + " · " + (centre.stats.isMuted ? Catalog.tr(centre.estFr, "Muet", "Muted") : (centre.stats.volumePercent + "%"))
                                color: centre.palette.onSurface
                                font.pixelSize: 13
                                font.weight: Font.Medium
                            }
                            Repeater {
                                model: [
                                    { act: "moins", lbl: "−" },
                                    { act: "muet", lbl: centre.estFr ? "Muet" : "Mute" },
                                    { act: "plus", lbl: "+" }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    Layout.preferredHeight: 34
                                    Layout.preferredWidth: modelData.act === "muet" ? 56 : 38
                                    radius: 10
                                    color: centre.palette.surface
                                    border.width: 1
                                    border.color: centre.palette.border
                                    Text { anchors.centerIn: parent; text: modelData.lbl; color: centre.palette.onSurface; font.pixelSize: 13; font.bold: true }
                                    MouseArea { anchors.fill: parent; onClicked: centre.adjustVolume(modelData.act) }
                                }
                            }
                        }
                    }

                    // 2. Bouclier Codebyr (actions rapides tactiles).
                    Text {
                        text: Catalog.tr(centre.estFr, "BOUCLIER CODEBYR", "CODEBYR SHIELD")
                        color: centre.palette.accent
                        font.pixelSize: 11
                        font.bold: true
                        font.letterSpacing: 1.4
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 2
                        rowSpacing: 8
                        columnSpacing: 8

                        Repeater {
                            model: [
                                { fr: "Sceau Codebyr", en: "Codebyr Seal", cmd: "/usr/bin/codebyr-mobile-sceau", col: centre.palette.accent },
                                { fr: "Ouvrir en Jetable", en: "Open Disposable", cmd: "SPACE:jetable", col: "#E25551" },
                                { fr: "Multitâche coloré", en: "Colored Recents", cmd: "/usr/bin/codebyr-mobile-multitache", col: "#4E8FEF" },
                                { fr: "Mode invité", en: "Guest Mode", cmd: "/usr/bin/codebyr-mobile-invite --basculer", col: "#BF7600" },
                                { fr: "Configuration Codebyr", en: "Codebyr Settings", cmd: "/usr/bin/codebyr-mobile-config", col: "#2FA36B" },
                                { fr: "Assistant sécurité", en: "Security Assistant", cmd: "/usr/bin/codebyr-mobile-assistant", col: "#8F6CF0" },
                                { fr: "Paramètres système", en: "System Settings", cmd: "/usr/bin/plasma-settings", col: "#64B5F6" },
                                { fr: "Boutique Discover", en: "Discover Store", cmd: "/usr/bin/plasma-discover", col: "#2DD4BF" }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                Layout.fillWidth: true
                                Layout.preferredHeight: 48
                                radius: 14
                                color: centre.palette.elevated
                                border.width: 1
                                border.color: modelData.col

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    spacing: 8
                                    Rectangle { Layout.preferredWidth: 9; Layout.preferredHeight: 9; radius: 4.5; color: modelData.col }
                                    Text {
                                        Layout.fillWidth: true
                                        text: centre.estFr ? modelData.fr : modelData.en
                                        color: centre.palette.onSurface
                                        font.pixelSize: 12
                                        font.weight: Font.Medium
                                        elide: Text.ElideRight
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: {
                                        if (modelData.cmd.indexOf("SPACE:") === 0) {
                                            centre.launchSpace(modelData.cmd.slice(6));
                                        } else {
                                            centre.runCommand(modelData.cmd);
                                        }
                                        centre.closeRequested();
                                    }
                                }
                            }
                        }
                    }

                    // 3. Moniteur Linux en direct.
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 62
                        radius: 16
                        color: centre.palette.elevated
                        border.width: 1
                        border.color: centre.palette.border

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 3
                            Text {
                                text: Catalog.tr(centre.estFr, "Système Linux (aarch64)", "Linux System (aarch64)") + " · " + (centre.stats.networkName || "—")
                                color: centre.palette.accent
                                font.pixelSize: 12
                                font.bold: true
                            }
                            Text {
                                font.family: "monospace"
                                font.pixelSize: 11
                                color: centre.palette.onSurface
                                text: "RAM " + centre.stats.usedRamMb + "/" + centre.stats.totalRamMb + " Mo · " +
                                    centre.stats.freeStorageGb + "/" + centre.stats.totalStorageGb + " Go" +
                                    (centre.stats.ipAddress ? (" · " + centre.stats.ipAddress) : "")
                            }
                        }
                    }

                    // 4. Raccourcis Luma Studio & Galerie.
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 46
                            radius: 14
                            color: centre.palette.accent
                            Text { anchors.centerIn: parent; text: Catalog.tr(centre.estFr, "Studio Luma", "Luma Studio"); color: "#141210"; font.pixelSize: 13; font.bold: true }
                            MouseArea { anchors.fill: parent; onClicked: { centre.closeRequested(); centre.openStudio(); } }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 46
                            radius: 14
                            color: centre.palette.elevated
                            border.width: 1
                            border.color: centre.palette.accent
                            Text { anchors.centerIn: parent; text: Catalog.tr(centre.estFr, "Galerie & Veille", "Gallery & Nightstand"); color: centre.palette.onSurface; font.pixelSize: 13; font.weight: Font.Medium }
                            MouseArea { anchors.fill: parent; onClicked: { centre.closeRequested(); centre.openGallery(); } }
                        }
                    }
                }
            }
        }
    }
}
