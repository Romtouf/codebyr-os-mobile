// Codebyr OS Mobile — 8 styles d'horloges Luma (portage QML de ClockWidgets.kt).
import QtQuick
import QtQuick.Layouts
import "LumaCatalog.js" as Catalog

Item {
    id: horloge
    property string clockStyle: "EDITORIAL_SERIF"
    property bool use24Hour: true
    property bool showSeconds: false
    property bool showDate: true
    property bool showGreeting: true
    property bool estFr: true
    property real scaleFactor: 0.92
    property var palette: ({ onBg: "#F6F2EC", onSurface: "#F2EDE6", surface: "#171A22", muted: "#A29B92", accent: "#E8A87C", border: "#33F6E3D2" })
    property date maintenant: new Date()

    implicitHeight: contenu.implicitHeight
    implicitWidth: contenu.implicitWidth

    function pad2(n) { return n < 10 ? ("0" + n) : String(n); }

    function salutation(d) {
        var h = d.getHours();
        if (h >= 5 && h <= 11) { return estFr ? "Bonjour." : "Good morning."; }
        if (h >= 12 && h <= 17) { return estFr ? "Bon après-midi." : "Good afternoon."; }
        if (h >= 18 && h <= 22) { return estFr ? "Bonsoir." : "Good evening."; }
        return estFr ? "Bonne nuit." : "Good night.";
    }

    function heureTxt(d) {
        var h = d.getHours();
        var suf = "";
        if (!use24Hour) {
            suf = h >= 12 ? " PM" : " AM";
            h = h % 12;
            if (h === 0) { h = 12; }
        }
        return pad2(h) + ":" + pad2(d.getMinutes()) + (showSeconds ? (":" + pad2(d.getSeconds())) : "") + suf;
    }

    function dateTxt(d) {
        var jFr = ["Dim", "Lun", "Mar", "Mer", "Jeu", "Ven", "Sam"];
        var mFr = ["janvier", "février", "mars", "avril", "mai", "juin",
                   "juillet", "août", "septembre", "octobre", "novembre", "décembre"];
        var jEn = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"];
        var mEn = ["January", "February", "March", "April", "May", "June",
                   "July", "August", "September", "October", "November", "December"];
        if (estFr) {
            return jFr[d.getDay()] + ", " + d.getDate() + " " + mFr[d.getMonth()];
        }
        return jEn[d.getDay()] + ", " + mEn[d.getMonth()] + " " + d.getDate();
    }

    function heureNewYork(d) {
        var utc = d.getTime() + d.getTimezoneOffset() * 60000;
        var ny = new Date(utc - 5 * 3600000);
        return pad2(ny.getHours()) + ":" + pad2(ny.getMinutes());
    }

    Item {
        id: contenu
        width: horloge.width
        implicitWidth: Math.max(200, Math.max(blocEditorial.implicitWidth, blocAnalog.implicitWidth))
        implicitHeight: {
            if (horloge.clockStyle === "ANALOG_DIAL") { return blocAnalog.implicitHeight; }
            if (horloge.clockStyle === "FLIP_CLOCK") { return blocFlip.implicitHeight; }
            if (horloge.clockStyle === "VERTICAL_ZEN") { return blocZen.implicitHeight; }
            if (horloge.clockStyle === "DUAL_WORLD") { return blocDual.implicitHeight; }
            if (horloge.clockStyle === "COMPACT") { return blocCompact.implicitHeight; }
            return blocEditorial.implicitHeight;
        }

        // EDITORIAL_SERIF / CLEAN_SANS / MINIMAL_DIGITAL
        ColumnLayout {
            id: blocEditorial
            visible: horloge.clockStyle === "EDITORIAL_SERIF" || horloge.clockStyle === "CLEAN_SANS" || horloge.clockStyle === "MINIMAL_DIGITAL"
            width: parent.width
            spacing: 2

            Text {
                visible: horloge.showGreeting && horloge.clockStyle !== "MINIMAL_DIGITAL"
                text: horloge.salutation(horloge.maintenant)
                color: horloge.clockStyle === "CLEAN_SANS" ? horloge.palette.muted : horloge.palette.accent
                font.family: horloge.clockStyle === "EDITORIAL_SERIF" ? "serif" : "sans-serif"
                font.pixelSize: Math.round(15 * horloge.scaleFactor)
                font.letterSpacing: 0.8
            }

            Text {
                text: horloge.heureTxt(horloge.maintenant)
                color: horloge.palette.onBg
                font.family: horloge.clockStyle === "MINIMAL_DIGITAL" ? "monospace"
                    : (horloge.clockStyle === "EDITORIAL_SERIF" ? "serif" : "sans-serif")
                font.pixelSize: Math.round((horloge.clockStyle === "MINIMAL_DIGITAL" ? 46 : 54) * horloge.scaleFactor)
                font.weight: horloge.clockStyle === "CLEAN_SANS" ? Font.Bold : Font.Light
                font.letterSpacing: horloge.clockStyle === "MINIMAL_DIGITAL" ? 3.5 : -1.2
            }

            Text {
                visible: horloge.showDate
                text: horloge.clockStyle === "MINIMAL_DIGITAL"
                    ? horloge.dateTxt(horloge.maintenant).toUpperCase()
                    : horloge.dateTxt(horloge.maintenant)
                color: horloge.clockStyle === "CLEAN_SANS" ? horloge.palette.accent : horloge.palette.muted
                font.pixelSize: Math.round((horloge.clockStyle === "MINIMAL_DIGITAL" ? 11.5 : 14) * horloge.scaleFactor)
                font.letterSpacing: horloge.clockStyle === "MINIMAL_DIGITAL" ? 2.2 : 1.0
            }
        }

        // ANALOG_DIAL
        RowLayout {
            id: blocAnalog
            visible: horloge.clockStyle === "ANALOG_DIAL"
            spacing: 14

            Canvas {
                id: cadranMini
                Layout.preferredWidth: Math.round(82 * horloge.scaleFactor)
                Layout.preferredHeight: Math.round(82 * horloge.scaleFactor)
                property date ref: horloge.maintenant
                onRefChanged: requestPaint()
                onPaint: {
                    var ctx = getContext("2d");
                    ctx.reset();
                    var r = Math.min(width, height) / 2.0 - 2;
                    var cx = width / 2.0;
                    var cy = height / 2.0;
                    ctx.fillStyle = horloge.palette.surface;
                    ctx.beginPath(); ctx.arc(cx, cy, r, 0, Math.PI * 2); ctx.fill();
                    ctx.strokeStyle = Catalog.cssColor(horloge.palette.border);
                    ctx.lineWidth = 2;
                    ctx.stroke();
                    for (var i = 0; i < 12; i++) {
                        var a = (i * 30 - 90) * Math.PI / 180.0;
                        var inn = i % 3 === 0 ? r * 0.76 : r * 0.85;
                        ctx.strokeStyle = i % 3 === 0 ? horloge.palette.accent : horloge.palette.muted;
                        ctx.lineWidth = i % 3 === 0 ? 2.4 : 1.2;
                        ctx.beginPath();
                        ctx.moveTo(cx + Math.cos(a) * inn, cy + Math.sin(a) * inn);
                        ctx.lineTo(cx + Math.cos(a) * (r * 0.93), cy + Math.sin(a) * (r * 0.93));
                        ctx.stroke();
                    }
                    var hr = ref.getHours() % 12;
                    var mn = ref.getMinutes();
                    var sc = ref.getSeconds();
                    var ha = ((hr + mn / 60.0) * 30 - 90) * Math.PI / 180.0;
                    var ma = ((mn + sc / 60.0) * 6 - 90) * Math.PI / 180.0;
                    var sa = (sc * 6 - 90) * Math.PI / 180.0;
                    ctx.lineCap = "round";
                    ctx.strokeStyle = horloge.palette.onBg;
                    ctx.lineWidth = 3.5;
                    ctx.beginPath(); ctx.moveTo(cx, cy); ctx.lineTo(cx + Math.cos(ha) * r * 0.50, cy + Math.sin(ha) * r * 0.50); ctx.stroke();
                    ctx.lineWidth = 2.4;
                    ctx.beginPath(); ctx.moveTo(cx, cy); ctx.lineTo(cx + Math.cos(ma) * r * 0.72, cy + Math.sin(ma) * r * 0.72); ctx.stroke();
                    ctx.strokeStyle = horloge.palette.accent;
                    ctx.lineWidth = 1.4;
                    ctx.beginPath(); ctx.moveTo(cx, cy); ctx.lineTo(cx + Math.cos(sa) * r * 0.78, cy + Math.sin(sa) * r * 0.78); ctx.stroke();
                    ctx.fillStyle = horloge.palette.accent;
                    ctx.beginPath(); ctx.arc(cx, cy, 3, 0, Math.PI * 2); ctx.fill();
                }
            }

            ColumnLayout {
                spacing: 2
                Text { visible: horloge.showGreeting; text: horloge.salutation(horloge.maintenant); color: horloge.palette.accent; font.family: "serif"; font.pixelSize: 14 }
                Text { text: horloge.heureTxt(horloge.maintenant); color: horloge.palette.onBg; font.pixelSize: 28; font.weight: Font.Medium }
                Text { visible: horloge.showDate; text: horloge.dateTxt(horloge.maintenant); color: horloge.palette.muted; font.pixelSize: 13 }
            }
        }

        // FLIP_CLOCK
        ColumnLayout {
            id: blocFlip
            visible: horloge.clockStyle === "FLIP_CLOCK"
            spacing: 6

            RowLayout {
                spacing: 8
                Rectangle {
                    Layout.preferredWidth: 74; Layout.preferredHeight: 62; radius: 10
                    color: horloge.palette.surface; border.width: 1; border.color: horloge.palette.border
                    Text { anchors.centerIn: parent; text: horloge.pad2(horloge.maintenant.getHours()); color: horloge.palette.onSurface; font.family: "monospace"; font.pixelSize: 36; font.bold: true }
                }
                Text { text: ":"; color: horloge.palette.accent; font.pixelSize: 34; font.bold: true }
                Rectangle {
                    Layout.preferredWidth: 74; Layout.preferredHeight: 62; radius: 10
                    color: horloge.palette.surface; border.width: 1; border.color: horloge.palette.border
                    Text { anchors.centerIn: parent; text: horloge.pad2(horloge.maintenant.getMinutes()); color: horloge.palette.onSurface; font.family: "monospace"; font.pixelSize: 36; font.bold: true }
                }
            }
            Text { visible: horloge.showDate; text: horloge.dateTxt(horloge.maintenant); color: horloge.palette.muted; font.pixelSize: 13 }
        }

        // VERTICAL_ZEN
        ColumnLayout {
            id: blocZen
            visible: horloge.clockStyle === "VERTICAL_ZEN"
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 2

            Text { Layout.alignment: Qt.AlignHCenter; text: horloge.pad2(horloge.maintenant.getHours()); color: horloge.palette.onBg; font.pixelSize: 44; font.weight: Font.Light }
            Rectangle { Layout.alignment: Qt.AlignHCenter; Layout.preferredWidth: 26; Layout.preferredHeight: 2; color: horloge.palette.accent }
            Text { Layout.alignment: Qt.AlignHCenter; text: horloge.pad2(horloge.maintenant.getMinutes()); color: horloge.palette.accent; font.pixelSize: 44; font.weight: Font.Light }
            Text { visible: horloge.showDate; Layout.alignment: Qt.AlignHCenter; text: horloge.dateTxt(horloge.maintenant); color: horloge.palette.muted; font.pixelSize: 12 }
        }

        // DUAL_WORLD
        RowLayout {
            id: blocDual
            visible: horloge.clockStyle === "DUAL_WORLD"
            spacing: 18

            ColumnLayout {
                spacing: 2
                Text { text: "LOCAL"; color: horloge.palette.accent; font.pixelSize: 10; font.letterSpacing: 2.0 }
                Text { text: horloge.heureTxt(horloge.maintenant); color: horloge.palette.onBg; font.pixelSize: 38; font.weight: Font.DemiBold }
                Text { visible: horloge.showDate; text: horloge.dateTxt(horloge.maintenant); color: horloge.palette.muted; font.pixelSize: 12 }
            }
            Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 46; color: horloge.palette.border }
            ColumnLayout {
                spacing: 2
                Text { text: "NEW YORK"; color: horloge.palette.muted; font.pixelSize: 10; font.letterSpacing: 2.0 }
                Text { text: horloge.heureNewYork(horloge.maintenant); color: horloge.palette.onBg; opacity: 0.85; font.pixelSize: 28; font.weight: Font.Light }
            }
        }

        // COMPACT
        Rectangle {
            id: blocCompact
            visible: horloge.clockStyle === "COMPACT"
            height: 36
            width: rowCompact.implicitWidth + 28
            radius: 18
            color: horloge.palette.surface
            border.width: 1
            border.color: horloge.palette.border

            RowLayout {
                id: rowCompact
                anchors.centerIn: parent
                spacing: 8
                Text { text: horloge.heureTxt(horloge.maintenant); color: horloge.palette.onBg; font.pixelSize: 17; font.weight: Font.DemiBold }
                Text { visible: horloge.showDate; text: "·"; color: horloge.palette.accent; font.pixelSize: 16 }
                Text { visible: horloge.showDate; text: horloge.dateTxt(horloge.maintenant); color: horloge.palette.muted; font.pixelSize: 13 }
            }
        }
    }
}
