// Codebyr OS Mobile — tuile d'application Atelier Icônes Luma (10 collections, 6 formes).
import QtQuick
import QtQuick.Layouts

Item {
    id: carte
    property var app: ({ id: "", name: "", iconPath: "", isCodebyr: false })
    property var palette: ({ surface: "#171A22", elevated: "#212632", onBg: "#F6F2EC", onSurface: "#F2EDE6", accent: "#E8A87C", accentDark: "#8D5533", border: "#33F6E3D2" })
    property string iconCollection: "ORIGINAL"
    property string iconShape: "ROUNDED_SQUARE"
    property bool showLabel: true
    property real tileSize: 56
    property bool polaroid: false
    property real tiltAngle: 0

    signal clicked()
    signal pressAndHold()

    implicitWidth: tileSize + (polaroid ? 18 : 16)
    implicitHeight: tileSize + (showLabel ? 24 : 6) + (polaroid ? 14 : 0)

    function rayonForme() {
        if (iconShape === "CIRCLE") { return tileSize / 2; }
        if (iconShape === "CONTINUOUS") { return Math.round(tileSize * 0.36); }
        if (iconShape === "SQUARE") { return 4; }
        if (iconShape === "SOFT_PEBBLE") { return Math.round(tileSize * 0.42); }
        if (iconShape === "BEVELLED") { return 10; }
        return 16;
    }

    function couleurFondPlaque() {
        if (iconCollection === "FOUNDRY") { return "#262223"; }
        if (iconCollection === "PAPER_WORKSHOP") { return "#EDE6D8"; }
        if (iconCollection === "GLASS_PRISM") { return Qt.rgba(1, 1, 1, 0.16); }
        if (iconCollection === "MONOCHROME_INK") { return "#1C1E24"; }
        if (iconCollection === "NEON_PULSE") { return "#110D1F"; }
        if (iconCollection === "MARBLE_STUDIO") { return "#E7E0D5"; }
        if (iconCollection === "RETRO_CRT") { return "#0E211A"; }
        if (iconCollection === "PASTEL_CLAY") { return "#D6CFE4"; }
        if (iconCollection === "WALLPAPER_ADAPTIVE") { return palette.accentDark; }
        return palette.elevated;
    }

    function couleurBordPlaque() {
        if (zone.pressed) { return palette.accent; }
        if (iconCollection === "FOUNDRY") { return "#B87A54"; }
        if (iconCollection === "NEON_PULSE") { return palette.accent; }
        if (iconCollection === "MARBLE_STUDIO") { return "#D4B670"; }
        if (iconCollection === "GLASS_PRISM") { return Qt.rgba(1, 1, 1, 0.38); }
        return palette.border;
    }

    rotation: polaroid ? tiltAngle : 0
    scale: zone.pressed ? 0.93 : 1.0
    Behavior on scale { NumberAnimation { duration: 110 } }

    Rectangle {
        anchors.fill: parent
        visible: carte.polaroid
        radius: 5
        color: "#F6F2E9"
    }

    ColumnLayout {
        anchors.centerIn: parent
        spacing: 5

        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: carte.tileSize
            Layout.preferredHeight: carte.tileSize
            radius: carte.rayonForme()
            color: carte.couleurFondPlaque()
            border.width: zone.pressed ? 2 : 1
            border.color: carte.couleurBordPlaque()
            clip: true

            Image {
                id: iconeImg
                anchors.centerIn: parent
                width: carte.tileSize * 0.64
                height: carte.tileSize * 0.64
                source: (carte.app && carte.app.iconPath)
                    ? (carte.app.iconPath.indexOf("://") >= 0 ? carte.app.iconPath : ("file://" + carte.app.iconPath))
                    : ""
                fillMode: Image.PreserveAspectFit
                smooth: true
            }

            Text {
                anchors.centerIn: parent
                visible: iconeImg.status !== Image.Ready
                text: ((carte.app && carte.app.name) ? carte.app.name.slice(0, 2) : "AP").toUpperCase()
                color: (carte.iconCollection === "PAPER_WORKSHOP" || carte.iconCollection === "MARBLE_STUDIO" || carte.iconCollection === "PASTEL_CLAY")
                    ? "#1E1B18" : carte.palette.onSurface
                font.pixelSize: Math.round(carte.tileSize * 0.30)
                font.bold: true
            }

            // Pastille discrète Codebyr sur les outils du bouclier.
            Rectangle {
                visible: Boolean(carte.app && carte.app.isCodebyr)
                width: 8
                height: 8
                radius: 4
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 5
                color: carte.palette.accent
            }
        }

        Text {
            visible: carte.showLabel
            Layout.alignment: Qt.AlignHCenter
            Layout.maximumWidth: carte.tileSize + 12
            text: (carte.app && carte.app.name) ? carte.app.name : ""
            color: carte.polaroid ? "#1F1B18" : carte.palette.onBg
            opacity: zone.pressed ? 1.0 : 0.84
            font.pixelSize: 11
            font.weight: zone.pressed ? Font.DemiBold : Font.Normal
            elide: Text.ElideRight
            horizontalAlignment: Text.AlignHCenter
        }
    }

    MouseArea {
        id: zone
        anchors.fill: parent
        onClicked: carte.clicked()
        onPressAndHold: carte.pressAndHold()
    }
}
