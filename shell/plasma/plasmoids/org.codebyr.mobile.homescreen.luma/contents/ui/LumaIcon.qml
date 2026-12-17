// Codebyr OS Mobile — icônes vectorielles légères Luma (portage QML de LumaIcons.kt).
import QtQuick

Canvas {
    id: icone
    property string iconName: "APPS"
    property color tint: "#E8A87C"
    property real strokeWeight: 2.0

    width: 22
    height: 22

    onIconNameChanged: requestPaint()
    onTintChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    onPaint: {
        var ctx = getContext("2d");
        ctx.reset();
        var w = width;
        var h = height;
        var u = Math.min(w, h) / 24.0;
        var s = u * strokeWeight;
        ctx.strokeStyle = tint;
        ctx.fillStyle = tint;
        ctx.lineWidth = s;
        ctx.lineCap = "round";
        ctx.lineJoin = "round";

        if (iconName === "APPS") {
            for (var r = 0; r < 3; r++) {
                for (var c = 0; c < 3; c++) {
                    ctx.beginPath();
                    ctx.arc((5.5 + c * 6.5) * u, (5.5 + r * 6.5) * u, 1.85 * u, 0, Math.PI * 2);
                    ctx.fill();
                }
            }
        } else if (iconName === "SETTINGS") {
            ctx.beginPath();
            ctx.arc(12 * u, 12 * u, 4.2 * u, 0, Math.PI * 2);
            ctx.stroke();
            for (var i = 0; i < 8; i++) {
                var a = i * (Math.PI / 4.0);
                ctx.beginPath();
                ctx.moveTo(12 * u + Math.cos(a) * 7.2 * u, 12 * u + Math.sin(a) * 7.2 * u);
                ctx.lineTo(12 * u + Math.cos(a) * 10.0 * u, 12 * u + Math.sin(a) * 10.0 * u);
                ctx.stroke();
            }
        } else if (iconName === "CONTROL") {
            var ys = [6.5, 12.0, 17.5];
            var xs = [9.0, 15.5, 10.5];
            for (var j = 0; j < 3; j++) {
                ctx.beginPath();
                ctx.moveTo(3.5 * u, ys[j] * u);
                ctx.lineTo(20.5 * u, ys[j] * u);
                ctx.stroke();
                ctx.beginPath();
                ctx.arc(xs[j] * u, ys[j] * u, 2.3 * u, 0, Math.PI * 2);
                ctx.fill();
            }
        } else if (iconName === "GALLERY") {
            ctx.strokeRect(3 * u, 4 * u, 18 * u, 16 * u);
            ctx.beginPath();
            ctx.arc(8.5 * u, 9.2 * u, 1.8 * u, 0, Math.PI * 2);
            ctx.fill();
            ctx.beginPath();
            ctx.moveTo(4 * u, 17.5 * u);
            ctx.lineTo(9.5 * u, 12.8 * u);
            ctx.lineTo(13.5 * u, 16 * u);
            ctx.lineTo(16.5 * u, 13 * u);
            ctx.lineTo(20 * u, 17.5 * u);
            ctx.stroke();
        } else if (iconName === "SHIELD") {
            ctx.beginPath();
            ctx.moveTo(12 * u, 2.8 * u);
            ctx.lineTo(19.5 * u, 6.0 * u);
            ctx.lineTo(19.5 * u, 12.2 * u);
            ctx.quadraticCurveTo(19.5 * u, 18.2 * u, 12 * u, 21.2 * u);
            ctx.quadraticCurveTo(4.5 * u, 18.2 * u, 4.5 * u, 12.2 * u);
            ctx.lineTo(4.5 * u, 6.0 * u);
            ctx.closePath();
            ctx.stroke();
            ctx.beginPath();
            ctx.arc(12 * u, 11.8 * u, 2.2 * u, 0, Math.PI * 2);
            ctx.fill();
        } else if (iconName === "SEARCH") {
            ctx.beginPath();
            ctx.arc(10.5 * u, 10.5 * u, 6.2 * u, 0, Math.PI * 2);
            ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(15.2 * u, 15.2 * u);
            ctx.lineTo(20.5 * u, 20.5 * u);
            ctx.stroke();
        } else if (iconName === "CLOSE") {
            ctx.beginPath();
            ctx.moveTo(6 * u, 6 * u);
            ctx.lineTo(18 * u, 18 * u);
            ctx.moveTo(18 * u, 6 * u);
            ctx.lineTo(6 * u, 18 * u);
            ctx.stroke();
        } else if (iconName === "VOLUME") {
            ctx.beginPath();
            ctx.moveTo(4 * u, 9.5 * u);
            ctx.lineTo(8 * u, 9.5 * u);
            ctx.lineTo(13 * u, 5.5 * u);
            ctx.lineTo(13 * u, 18.5 * u);
            ctx.lineTo(8 * u, 14.5 * u);
            ctx.lineTo(4 * u, 14.5 * u);
            ctx.closePath();
            ctx.stroke();
            ctx.beginPath();
            ctx.arc(13.5 * u, 12 * u, 4.2 * u, -0.7, 0.7);
            ctx.stroke();
        } else if (iconName === "MUTE") {
            ctx.beginPath();
            ctx.moveTo(4 * u, 9.5 * u);
            ctx.lineTo(8 * u, 9.5 * u);
            ctx.lineTo(13 * u, 5.5 * u);
            ctx.lineTo(13 * u, 18.5 * u);
            ctx.lineTo(8 * u, 14.5 * u);
            ctx.lineTo(4 * u, 14.5 * u);
            ctx.closePath();
            ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(16 * u, 9.5 * u);
            ctx.lineTo(21 * u, 14.5 * u);
            ctx.moveTo(21 * u, 9.5 * u);
            ctx.lineTo(16 * u, 14.5 * u);
            ctx.stroke();
        } else if (iconName === "SUN") {
            ctx.beginPath();
            ctx.arc(12 * u, 12 * u, 4.5 * u, 0, Math.PI * 2);
            ctx.stroke();
            for (var k = 0; k < 8; k++) {
                var ang = k * Math.PI / 4.0;
                ctx.beginPath();
                ctx.moveTo(12 * u + Math.cos(ang) * 7.2 * u, 12 * u + Math.sin(ang) * 7.2 * u);
                ctx.lineTo(12 * u + Math.cos(ang) * 9.8 * u, 12 * u + Math.sin(ang) * 9.8 * u);
                ctx.stroke();
            }
        } else if (iconName === "CLOUD" || iconName === "RAIN" || iconName === "STORM" || iconName === "SNOW" || iconName === "FOG") {
            ctx.beginPath();
            ctx.arc(9 * u, 12 * u, 4 * u, Math.PI * 0.5, Math.PI * 1.6);
            ctx.arc(14 * u, 10.5 * u, 4.8 * u, Math.PI * 1.1, Math.PI * 0.15);
            ctx.lineTo(18 * u, 16 * u);
            ctx.lineTo(7 * u, 16 * u);
            ctx.closePath();
            ctx.stroke();
        } else if (iconName === "MOON") {
            ctx.beginPath();
            ctx.arc(12.5 * u, 12 * u, 7 * u, 0.4, Math.PI * 1.65);
            ctx.stroke();
        } else if (iconName === "MONITOR") {
            ctx.strokeRect(3 * u, 4.5 * u, 18 * u, 12.5 * u);
            ctx.beginPath();
            ctx.moveTo(8 * u, 20 * u);
            ctx.lineTo(16 * u, 20 * u);
            ctx.moveTo(12 * u, 17 * u);
            ctx.lineTo(12 * u, 20 * u);
            ctx.stroke();
        } else if (iconName === "ARROW_LEFT") {
            ctx.beginPath();
            ctx.moveTo(15 * u, 5 * u);
            ctx.lineTo(8 * u, 12 * u);
            ctx.lineTo(15 * u, 19 * u);
            ctx.stroke();
        } else if (iconName === "ARROW_RIGHT") {
            ctx.beginPath();
            ctx.moveTo(9 * u, 5 * u);
            ctx.lineTo(16 * u, 12 * u);
            ctx.lineTo(9 * u, 19 * u);
            ctx.stroke();
        } else if (iconName === "LOCK") {
            ctx.strokeRect(5.5 * u, 10.5 * u, 13 * u, 9.5 * u);
            ctx.beginPath();
            ctx.arc(12 * u, 10.5 * u, 4.2 * u, Math.PI, Math.PI * 2);
            ctx.stroke();
        } else if (iconName === "USER") {
            ctx.beginPath();
            ctx.arc(12 * u, 8 * u, 3.8 * u, 0, Math.PI * 2);
            ctx.stroke();
            ctx.beginPath();
            ctx.arc(12 * u, 21 * u, 7 * u, Math.PI * 1.15, Math.PI * 1.85);
            ctx.stroke();
        } else {
            ctx.beginPath();
            ctx.arc(12 * u, 12 * u, 5 * u, 0, Math.PI * 2);
            ctx.stroke();
        }
    }
}
