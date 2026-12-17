// Codebyr OS Mobile — moteur de fond procédural (24 œuvres) et 12 Mondes Animés Luma.
import QtQuick

Item {
    id: fond

    property string wallpaperSource: "PROCEDURAL_ART"
    property string artworkId: "COPPER_DUSK"
    property string localImagePath: ""
    property string motionWorld: "AURORA"
    property string motionPerformance: "ECO_30FPS"
    property string weatherCondition: "SUNNY"
    property color accentColor: "#E8A87C"
    property real brightness: 0.88
    property real vignette: 0.45
    property bool autoDim: true
    property bool isIdle: false

    property real phase: 0.18

    readonly property bool doitAnimer: motionWorld !== "NONE" &&
        motionPerformance !== "STILL_FRAME" &&
        !(motionPerformance === "PAUSE_IDLE" && isIdle)

    onArtworkIdChanged: toileOeuvre.requestPaint()
    onWallpaperSourceChanged: toileOeuvre.requestPaint()
    onWeatherConditionChanged: { toileOeuvre.requestPaint(); toileMonde.requestPaint(); }
    onMotionWorldChanged: toileMonde.requestPaint()
    onAccentColorChanged: toileMonde.requestPaint()
    onBrightnessChanged: toileVignette.requestPaint()
    onVignetteChanged: toileVignette.requestPaint()

    Timer {
        interval: fond.motionPerformance === "ECO_30FPS" ? 90 : 45
        running: fond.visible && fond.doitAnimer
        repeat: true
        onTriggered: {
            fond.phase = (fond.phase + (fond.motionPerformance === "ECO_30FPS" ? 0.004 : 0.003)) % 1.0;
            toileMonde.requestPaint();
        }
    }

    // 1. Fond procédural 24 œuvres / Cycle solaire / Météo vivante / OLED noir pur.
    Canvas {
        id: toileOeuvre
        anchors.fill: parent
        visible: !(fond.wallpaperSource === "LOCAL_IMAGE" && imageLocale.status === Image.Ready)
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        function gradV(ctx, h, stops) {
            var g = ctx.createLinearGradient(0, 0, 0, h);
            for (var i = 0; i < stops.length; i++) {
                g.addColorStop(i / Math.max(1, stops.length - 1), stops[i]);
            }
            return g;
        }

        function gradD(ctx, w, h, stops) {
            var g = ctx.createLinearGradient(0, 0, w, h);
            for (var i = 0; i < stops.length; i++) {
                g.addColorStop(i / Math.max(1, stops.length - 1), stops[i]);
            }
            return g;
        }

        function lueur(ctx, cx, cy, r, c0, c1) {
            var g = ctx.createRadialGradient(cx, cy, 0, cx, cy, r);
            g.addColorStop(0, c0);
            g.addColorStop(1, c1 || "rgba(0,0,0,0)");
            ctx.fillStyle = g;
            ctx.beginPath();
            ctx.arc(cx, cy, r, 0, Math.PI * 2);
            ctx.fill();
        }

        function montagne(ctx, w, h, baseY, col, ampFrac, freq) {
            ctx.fillStyle = col;
            ctx.beginPath();
            ctx.moveTo(0, h);
            for (var i = 0; i <= 32; i++) {
                var t = i / 32.0;
                var y = baseY - (Math.sin(t * Math.PI * freq) * h * ampFrac * 0.55 +
                    Math.cos(t * Math.PI * freq * 2.3) * h * ampFrac * 0.35);
                ctx.lineTo(w * t, y);
            }
            ctx.lineTo(w, h);
            ctx.closePath();
            ctx.fill();
        }

        onPaint: {
            var ctx = getContext("2d");
            var w = width;
            var h = height;
            if (w <= 0 || h <= 0) { return; }
            ctx.reset();

            if (fond.wallpaperSource === "SOLID_OLED") {
                ctx.fillStyle = "#000000";
                ctx.fillRect(0, 0, w, h);
                return;
            }

            if (fond.wallpaperSource === "DAYLIGHT_CYCLE") {
                var hr = (new Date()).getHours();
                var cols = hr >= 5 && hr <= 7 ? ["#1F223A", "#6B4C6A", "#E39A72", "#231826"]
                    : (hr >= 8 && hr <= 11 ? ["#1A3A5C", "#3E78A8", "#9AC8E0", "#1D334A"]
                    : (hr >= 12 && hr <= 16 ? ["#102A44", "#285F8C", "#6BA6CC", "#13293D"]
                    : (hr >= 17 && hr <= 19 ? ["#1C172B", "#7D3B46", "#E38B52", "#1A1219"]
                    : ["#05070E", "#0B1224", "#131D38", "#04060A"])));
                ctx.fillStyle = gradV(ctx, h, cols);
                ctx.fillRect(0, 0, w, h);
                lueur(ctx, w * 0.72, h * (hr >= 8 && hr <= 16 ? 0.25 : 0.62), w * 0.48, "rgba(255,212,163,0.34)");
                montagne(ctx, w, h, h * 0.74, "rgba(10,13,22,0.58)", 0.12, 1.3);
                montagne(ctx, w, h, h * 0.85, "rgba(7,9,16,0.85)", 0.08, 2.1);
                return;
            }

            var id = fond.artworkId;
            if (id === "SHEER_CURTAIN") {
                ctx.fillStyle = gradD(ctx, w, h, ["#2A2622", "#5A5248", "#1F1C19"]);
                ctx.fillRect(0, 0, w, h);
                for (var sc = 0; sc < 12; sc++) {
                    var sx = w * (sc / 11.0);
                    ctx.fillStyle = "rgba(255,245,230,0.06)";
                    ctx.fillRect(sx, 0, w * 0.045, h);
                }
                lueur(ctx, w * 0.3, h * 0.35, w * 0.55, "rgba(255,232,200,0.28)");
            } else if (id === "OBSIDIAN_SILK") {
                ctx.fillStyle = gradD(ctx, w, h, ["#090B10", "#181E2B", "#0A0C12"]);
                ctx.fillRect(0, 0, w, h);
                for (var os = 0; os < 5; os++) {
                    ctx.fillStyle = "rgba(159,180,214," + (0.045 + os * 0.012) + ")";
                    ctx.beginPath();
                    ctx.moveTo(0, h * (0.28 + os * 0.13));
                    ctx.bezierCurveTo(w * 0.3, h * (0.08 + os * 0.12), w * 0.7, h * (0.62 - os * 0.04), w, h * (0.35 + os * 0.1));
                    ctx.lineTo(w, h);
                    ctx.lineTo(0, h);
                    ctx.closePath();
                    ctx.fill();
                }
            } else if (id === "WARM_ATELIER") {
                ctx.fillStyle = gradD(ctx, w, h, ["#2D231C", "#47372B", "#1B1511"]);
                ctx.fillRect(0, 0, w, h);
                lueur(ctx, w * 0.25, h * 0.25, w * 0.65, "rgba(255,219,168,0.34)");
                ctx.strokeStyle = "rgba(255,232,199,0.14)";
                ctx.lineWidth = 2;
                ctx.beginPath();
                ctx.moveTo(w * 0.14, 0); ctx.lineTo(w * 0.14, h);
                ctx.moveTo(0, h * 0.68); ctx.lineTo(w, h * 0.68);
                ctx.stroke();
            } else if (id === "ALPINE_MIST") {
                ctx.fillStyle = gradV(ctx, h, ["#162432", "#345066", "#7B99AD", "#1B2B38"]);
                ctx.fillRect(0, 0, w, h);
                montagne(ctx, w, h, h * 0.56, "#2B4254", 0.14, 1.9);
                lueur(ctx, w * 0.5, h * 0.65, w * 0.7, "rgba(220,235,245,0.22)");
                montagne(ctx, w, h, h * 0.72, "#1B2E3D", 0.11, 2.7);
                montagne(ctx, w, h, h * 0.85, "#0E1A24", 0.07, 3.6);
            } else if (id === "COASTAL_HORIZON") {
                ctx.fillStyle = gradV(ctx, h, ["#1B344D", "#46789C", "#D6A885", "#172D40"]);
                ctx.fillRect(0, 0, w, h);
                lueur(ctx, w * 0.5, h * 0.56, w * 0.24, "rgba(255,240,212,0.42)");
                ctx.fillStyle = gradV(ctx, h * 0.4, ["#1B3A54", "#0E2030"]);
                ctx.fillRect(0, h * 0.60, w, h * 0.40);
            } else if (id === "MIDNIGHT_FJORD") {
                ctx.fillStyle = gradV(ctx, h, ["#050A14", "#0F2238", "#1B3D52", "#060E17"]);
                ctx.fillRect(0, 0, w, h);
                lueur(ctx, w * 0.76, h * 0.24, w * 0.28, "rgba(147,216,255,0.26)");
                ctx.fillStyle = "rgba(237,246,255,0.85)";
                ctx.beginPath(); ctx.arc(w * 0.76, h * 0.24, w * 0.04, 0, Math.PI * 2); ctx.fill();
                montagne(ctx, w, h, h * 0.66, "#0B1826", 0.14, 2.2);
                montagne(ctx, w, h, h * 0.79, "#060E18", 0.09, 3.1);
            } else if (id === "DESERT_DUNES") {
                ctx.fillStyle = gradV(ctx, h, ["#261C24", "#7D4B3B", "#D99A6C"]);
                ctx.fillRect(0, 0, w, h);
                lueur(ctx, w * 0.26, h * 0.34, w * 0.26, "rgba(255,231,186,0.34)");
                montagne(ctx, w, h, h * 0.64, "#BA784E", 0.07, 1.4);
                montagne(ctx, w, h, h * 0.75, "#8C4E31", 0.08, 1.9);
                montagne(ctx, w, h, h * 0.87, "#4A2619", 0.06, 2.4);
            } else if (id === "INK_LANDSCAPE") {
                ctx.fillStyle = gradV(ctx, h, ["#E6E0D4", "#D6CEBF", "#C2B9A8"]);
                ctx.fillRect(0, 0, w, h);
                ctx.fillStyle = "rgba(184,66,50,0.8)";
                ctx.beginPath(); ctx.arc(w * 0.74, h * 0.26, w * 0.065, 0, Math.PI * 2); ctx.fill();
                montagne(ctx, w, h, h * 0.60, "rgba(41,42,45,0.35)", 0.13, 1.5);
                montagne(ctx, w, h, h * 0.74, "rgba(31,32,36,0.58)", 0.10, 2.6);
                montagne(ctx, w, h, h * 0.86, "rgba(20,21,24,0.86)", 0.07, 3.8);
            } else if (id === "FOLDED_HORIZON") {
                ctx.fillStyle = gradD(ctx, w, h, ["#282B36", "#3E4554"]);
                ctx.fillRect(0, 0, w, h);
                ctx.fillStyle = "#4D5669";
                ctx.beginPath(); ctx.moveTo(0, h * 0.35); ctx.lineTo(w * 0.52, h * 0.22); ctx.lineTo(w, h * 0.45); ctx.lineTo(w, h); ctx.lineTo(0, h); ctx.closePath(); ctx.fill();
                ctx.fillStyle = "#323947";
                ctx.beginPath(); ctx.moveTo(0, h * 0.58); ctx.lineTo(w * 0.38, h * 0.42); ctx.lineTo(w, h * 0.66); ctx.lineTo(w, h); ctx.lineTo(0, h); ctx.closePath(); ctx.fill();
                ctx.fillStyle = "#1E232D";
                ctx.beginPath(); ctx.moveTo(0, h * 0.78); ctx.lineTo(w * 0.68, h * 0.62); ctx.lineTo(w, h * 0.82); ctx.lineTo(w, h); ctx.lineTo(0, h); ctx.closePath(); ctx.fill();
            } else if (id === "BOTANICAL_SHADOW") {
                ctx.fillStyle = gradD(ctx, w, h, ["#2E3B33", "#4D6154", "#1F2923"]);
                ctx.fillRect(0, 0, w, h);
                ctx.strokeStyle = "rgba(16,26,20,0.22)";
                ctx.lineWidth = w * 0.04;
                for (var bs = 0; bs <= 6; bs++) {
                    var ba = -0.5 + bs * 0.22;
                    ctx.beginPath(); ctx.moveTo(w * 0.08, h); ctx.lineTo(w * 0.15 + Math.cos(ba) * w * 0.6, h * 0.9 - Math.sin(ba + 0.8) * h * 0.62); ctx.stroke();
                }
            } else if (id === "IVORY_TERRACE") {
                ctx.fillStyle = gradV(ctx, h, ["#EBE4D7", "#D9CEBC", "#BBA992"]);
                ctx.fillRect(0, 0, w, h);
                ctx.fillStyle = "rgba(0,0,0,0.14)";
                ctx.fillRect(0, h * 0.62, w, h * 0.38);
                lueur(ctx, w * 0.68, h * 0.38, w * 0.28, "rgba(201,123,72,0.34)");
            } else if (id === "BRUTALIST_ARCH") {
                ctx.fillStyle = gradV(ctx, h, ["#25282D", "#3A3F47", "#191C20"]);
                ctx.fillRect(0, 0, w, h);
                lueur(ctx, w * 0.5, h * 0.38, w * 0.42, "rgba(242,208,164,0.26)");
                ctx.fillStyle = "#14161A";
                ctx.fillRect(w * 0.24, h * 0.36, w * 0.52, h * 0.64);
                ctx.beginPath(); ctx.arc(w * 0.5, h * 0.36, w * 0.26, Math.PI, 0); ctx.fill();
            } else if (id === "KYOTO_WOOD") {
                ctx.fillStyle = gradV(ctx, h, ["#1F1612", "#33231B", "#140D0A"]);
                ctx.fillRect(0, 0, w, h);
                ctx.strokeStyle = "rgba(0,0,0,0.18)";
                ctx.lineWidth = 3;
                for (var kw = 0; kw <= 14; kw++) {
                    var kx = w * (kw / 14.0);
                    ctx.beginPath(); ctx.moveTo(kx, 0); ctx.lineTo(kx, h); ctx.stroke();
                }
                lueur(ctx, w * 0.5, h * 0.45, w * 0.5, "rgba(255,190,120,0.28)");
            } else if (id === "GLASS_ATRIUM") {
                ctx.fillStyle = gradD(ctx, w, h, ["#0E1D2B", "#1C3B52", "#0B141F"]);
                ctx.fillRect(0, 0, w, h);
                ctx.strokeStyle = "rgba(156,216,255,0.14)";
                ctx.lineWidth = 2;
                for (var ga = -1; ga <= 8; ga++) {
                    ctx.beginPath(); ctx.moveTo(w * ga * 0.16, 0); ctx.lineTo(w * (ga * 0.16 + 0.3), h); ctx.stroke();
                }
            } else if (id === "GALLERY_WALL") {
                ctx.fillStyle = gradV(ctx, h, ["#1E1E22", "#2B2B30", "#141418"]);
                ctx.fillRect(0, 0, w, h);
                lueur(ctx, w * 0.5, h * 0.18, w * 0.65, "rgba(255,245,223,0.24)");
            } else if (id === "NOIR_CINEMA") {
                ctx.fillStyle = "#08090D";
                ctx.fillRect(0, 0, w, h);
                lueur(ctx, w * 0.5, h * 0.46, w * 0.65, "rgba(65,70,85,0.45)");
                ctx.strokeStyle = "rgba(255,255,255,0.12)";
                ctx.lineWidth = 1.5;
                ctx.beginPath(); ctx.moveTo(0, h * 0.11); ctx.lineTo(w, h * 0.11); ctx.moveTo(0, h * 0.89); ctx.lineTo(w, h * 0.89); ctx.stroke();
            } else if (id === "PROJECTION_BEAM") {
                ctx.fillStyle = "#090A0F";
                ctx.fillRect(0, 0, w, h);
                ctx.fillStyle = gradD(ctx, w, h, ["rgba(255,232,196,0.24)", "rgba(255,232,196,0.03)"]);
                ctx.beginPath(); ctx.moveTo(w * 0.12, 0); ctx.lineTo(w * 0.24, 0); ctx.lineTo(w * 0.94, h); ctx.lineTo(w * 0.42, h); ctx.closePath(); ctx.fill();
            } else if (id === "VELVET_THEATER") {
                ctx.fillStyle = gradV(ctx, h, ["#260911", "#471220", "#140509"]);
                ctx.fillRect(0, 0, w, h);
                for (var vt = 0; vt <= 10; vt++) {
                    ctx.fillStyle = vt % 2 === 0 ? "rgba(255,143,163,0.08)" : "rgba(0,0,0,0.16)";
                    ctx.fillRect(w * vt / 10.0, 0, w / 10.0, h);
                }
            } else if (id === "RETRO_DRIVEIN") {
                ctx.fillStyle = gradV(ctx, h, ["#120829", "#38125E", "#B52B6E", "#120721"]);
                ctx.fillRect(0, 0, w, h);
                lueur(ctx, w * 0.5, h * 0.54, w * 0.26, "rgba(255,209,102,0.72)", "rgba(255,77,148,0.0)");
                ctx.fillStyle = "#0E061F";
                ctx.fillRect(0, h * 0.62, w, h * 0.38);
                ctx.strokeStyle = "rgba(56,249,215,0.38)";
                ctx.lineWidth = 1.6;
                for (var rd = 1; rd <= 7; rd++) {
                    var ry = h * (0.62 + (rd * rd) / 49.0 * 0.38);
                    ctx.beginPath(); ctx.moveTo(0, ry); ctx.lineTo(w, ry); ctx.stroke();
                }
            } else if (id === "SOLAR_ECLIPSE") {
                ctx.fillStyle = gradV(ctx, h, ["#1B1310", "#09090D", "#030305"]);
                ctx.fillRect(0, 0, w, h);
                lueur(ctx, w * 0.5, h * 0.44, w * 0.34, "rgba(255,173,90,0.58)");
                ctx.fillStyle = "#050507";
                ctx.beginPath(); ctx.arc(w * 0.5, h * 0.44, w * 0.14, 0, Math.PI * 2); ctx.fill();
                ctx.strokeStyle = "rgba(255,213,154,0.72)";
                ctx.lineWidth = 3;
                ctx.beginPath(); ctx.arc(w * 0.5, h * 0.44, w * 0.144, 0, Math.PI * 2); ctx.stroke();
            } else if (id === "LIQUID_AMBER") {
                ctx.fillStyle = gradD(ctx, w, h, ["#1A100A", "#422414", "#170D09"]);
                ctx.fillRect(0, 0, w, h);
                lueur(ctx, w * 0.32, h * 0.36, w * 0.45, "rgba(245,158,11,0.38)");
                lueur(ctx, w * 0.72, h * 0.62, w * 0.48, "rgba(234,88,12,0.32)");
            } else if (id === "NORTHERN_PRISM") {
                ctx.fillStyle = gradD(ctx, w, h, ["#08141C", "#102A3A", "#0C1221"]);
                ctx.fillRect(0, 0, w, h);
                lueur(ctx, w * 0.28, h * 0.32, w * 0.5, "rgba(52,211,153,0.34)");
                lueur(ctx, w * 0.72, h * 0.46, w * 0.52, "rgba(129,140,248,0.28)");
            } else if (id === "STILL_LIFE_VASE") {
                ctx.fillStyle = gradV(ctx, h, ["#28221D", "#3E352D", "#1D1814"]);
                ctx.fillRect(0, 0, w, h);
                ctx.fillStyle = "#181310";
                ctx.fillRect(0, h * 0.72, w, h * 0.28);
                lueur(ctx, w * 0.64, h * 0.28, w * 0.25, "rgba(255,227,184,0.25)");
                ctx.fillStyle = "#C67B53";
                ctx.beginPath();
                ctx.moveTo(w * 0.45, h * 0.40);
                ctx.lineTo(w * 0.55, h * 0.40);
                ctx.bezierCurveTo(w * 0.62, h * 0.52, w * 0.63, h * 0.66, w * 0.54, h * 0.74);
                ctx.lineTo(w * 0.46, h * 0.74);
                ctx.bezierCurveTo(w * 0.37, h * 0.66, w * 0.38, h * 0.52, w * 0.45, h * 0.40);
                ctx.closePath();
                ctx.fill();
            } else {
                // COPPER_DUSK (défaut Luma signature)
                ctx.fillStyle = gradV(ctx, h, ["#121017", "#2B1C1E", "#6B392B", "#181112"]);
                ctx.fillRect(0, 0, w, h);
                lueur(ctx, w * 0.65, h * 0.56, w * 0.56, "rgba(240,163,107,0.42)", "rgba(196,98,56,0.0)");
                montagne(ctx, w, h, h * 0.72, "#1E1315", 0.10, 1.6);
                montagne(ctx, w, h, h * 0.83, "#0E090B", 0.07, 2.4);
            }
        }
    }

    // Photo locale optionnelle choisie par l'utilisateur.
    Image {
        id: imageLocale
        anchors.fill: parent
        visible: fond.wallpaperSource === "LOCAL_IMAGE" && fond.localImagePath.length > 0
        source: fond.localImagePath.length > 0
            ? (fond.localImagePath.indexOf("://") >= 0 ? fond.localImagePath : ("file://" + fond.localImagePath))
            : ""
        fillMode: Image.PreserveAspectCrop
        smooth: true
    }

    // 2. Monde Animé procédural (12 mondes Luma).
    Canvas {
        id: toileMonde
        anchors.fill: parent
        visible: fond.motionWorld !== "NONE"
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        function accentCss(alpha) {
            var r = Math.round(fond.accentColor.r * 255);
            var g = Math.round(fond.accentColor.g * 255);
            var b = Math.round(fond.accentColor.b * 255);
            return "rgba(" + r + "," + g + "," + b + "," + alpha + ")";
        }

        onPaint: {
            var ctx = getContext("2d");
            var w = width;
            var h = height;
            if (w <= 0 || h <= 0) { return; }
            ctx.reset();
            var mw = fond.motionWorld;
            if (mw === "NONE") { return; }
            var t = fond.phase * Math.PI * 2.0;

            if (mw === "AURORA") {
                var cols = [
                    "rgba(52,211,153,0.18)",
                    accentCss(0.20),
                    "rgba(129,140,248,0.15)"
                ];
                for (var idx = 0; idx < 3; idx++) {
                    var yBase = h * (0.18 + idx * 0.11);
                    ctx.beginPath();
                    ctx.moveTo(0, 0);
                    for (var i = 0; i <= 20; i++) {
                        var f = i / 20.0;
                        var wave = Math.sin(f * 5.0 + t + idx * 1.4) * h * 0.07;
                        ctx.lineTo(w * f, yBase + wave);
                    }
                    ctx.lineTo(w, 0);
                    ctx.closePath();
                    var g = ctx.createLinearGradient(0, 0, 0, yBase + h * 0.16);
                    g.addColorStop(0, "rgba(0,0,0,0)");
                    g.addColorStop(0.55, String(cols[idx]));
                    g.addColorStop(1, "rgba(0,0,0,0)");
                    ctx.fillStyle = g;
                    ctx.fill();
                }
            } else if (mw === "FLOATING_LANTERNS") {
                for (var li = 0; li < 10; li++) {
                    var seed = (li * 0.173 + 0.07) % 1.0;
                    var yp = (fond.phase + li * 0.095) % 1.0;
                    var lx = w * seed + Math.sin((yp * 6.0 + li) * Math.PI) * 18;
                    var ly = h * (1.06 - yp * 1.15);
                    var r = 8 + (li % 3) * 4;
                    var lg = ctx.createRadialGradient(lx, ly, 0, lx, ly, r * 3.0);
                    lg.addColorStop(0, "rgba(255,190,107,0.45)");
                    lg.addColorStop(1, "rgba(255,122,61,0)");
                    ctx.fillStyle = lg;
                    ctx.beginPath(); ctx.arc(lx, ly, r * 3.0, 0, Math.PI * 2); ctx.fill();
                    ctx.fillStyle = "rgba(255,215,155,0.85)";
                    ctx.beginPath(); ctx.arc(lx, ly, r * 0.5, 0, Math.PI * 2); ctx.fill();
                }
            } else if (mw === "STARLIGHT") {
                for (var si = 0; si < 32; si++) {
                    var sx = ((si * 97.3) % 100) / 100.0 * w;
                    var sy = ((si * 53.7) % 100) / 100.0 * h * 0.72;
                    var alpha = 0.25 + 0.55 * (0.5 + 0.5 * Math.sin(t * 2.0 + si));
                    ctx.fillStyle = "rgba(246,242,236," + alpha.toFixed(2) + ")";
                    ctx.beginPath(); ctx.arc(sx, sy, 1.3 + (si % 3) * 0.7, 0, Math.PI * 2); ctx.fill();
                }
            } else if (mw === "FIREPLACE") {
                var fg = ctx.createRadialGradient(w * 0.5, h * 0.96, 0, w * 0.5, h * 0.96, w * 0.65);
                fg.addColorStop(0, "rgba(255,132,56,0.30)");
                fg.addColorStop(1, "rgba(217,70,31,0)");
                ctx.fillStyle = fg;
                ctx.fillRect(0, 0, w, h);
                for (var fi = 0; fi < 16; fi++) {
                    var fp = (fond.phase * 1.4 + fi * 0.062) % 1.0;
                    var fx = w * (0.25 + ((fi * 0.041) % 0.5)) + Math.sin(fp * 8 + fi) * 20;
                    var fy = h * (0.98 - fp * 0.72);
                    ctx.fillStyle = "rgba(255,183,102," + ((1 - fp) * 0.75).toFixed(2) + ")";
                    ctx.beginPath(); ctx.arc(fx, fy, 2.2 + (fi % 2), 0, Math.PI * 2); ctx.fill();
                }
            } else if (mw === "RAIN_GLASS" || mw === "LIVING_WEATHER") {
                ctx.strokeStyle = "rgba(210,232,250,0.22)";
                ctx.lineWidth = 1.4;
                for (var ri = 0; ri < 24; ri++) {
                    var rx = ((ri * 73) % 100) / 100.0 * w;
                    var ry = (((fond.phase * 2.5 + ri * 0.09) % 1.0) * (h + 40)) - 20;
                    ctx.beginPath(); ctx.moveTo(rx, ry); ctx.lineTo(rx - 4, ry + 18); ctx.stroke();
                }
            } else if (mw === "BLUEPRINT") {
                ctx.strokeStyle = accentCss(0.11);
                ctx.lineWidth = 1;
                for (var bx = 1; bx <= 6; bx++) {
                    ctx.beginPath(); ctx.moveTo(w * bx / 7.0, 0); ctx.lineTo(w * bx / 7.0, h); ctx.stroke();
                }
                for (var by = 1; by <= 8; by++) {
                    ctx.beginPath(); ctx.moveTo(0, h * by / 9.0); ctx.lineTo(w, h * by / 9.0); ctx.stroke();
                }
            } else {
                // INK_BLOOM / OCEAN_HORIZON / FIREFLY_MEADOW / SILK_WAVES / SOLAR_CYCLE
                for (var mi = 0; mi < 3; mi++) {
                    var loc = (fond.phase + mi * 0.33) % 1.0;
                    var rad = w * (0.10 + loc * 0.44);
                    ctx.strokeStyle = accentCss(((1.0 - loc) * 0.22).toFixed(3));
                    ctx.lineWidth = 2.5 + (1.0 - loc) * 8.0;
                    ctx.beginPath();
                    ctx.arc(w * 0.5, h * 0.62, rad, 0, Math.PI * 2);
                    ctx.stroke();
                }
            }
        }
    }

    // 3. Assombrissement, vignette cinéma et voile bas pour la lisibilité du dock.
    Canvas {
        id: toileVignette
        anchors.fill: parent
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        onPaint: {
            var ctx = getContext("2d");
            var w = width;
            var h = height;
            if (w <= 0 || h <= 0) { return; }
            ctx.reset();
            var dimAlpha = Math.max(0, Math.min(0.75, (1.0 - fond.brightness) + (fond.autoDim ? 0.06 : 0.0)));
            if (dimAlpha > 0.01) {
                ctx.fillStyle = "rgba(0,0,0," + dimAlpha.toFixed(2) + ")";
                ctx.fillRect(0, 0, w, h);
            }
            if (fond.vignette > 0.01) {
                var vg = ctx.createRadialGradient(w * 0.5, h * 0.48, w * 0.15, w * 0.5, h * 0.48, Math.max(w, h) * 0.72);
                vg.addColorStop(0, "rgba(0,0,0,0)");
                vg.addColorStop(1, "rgba(0,0,0," + Math.min(0.82, fond.vignette).toFixed(2) + ")");
                ctx.fillStyle = vg;
                ctx.fillRect(0, 0, w, h);

                var bg = ctx.createLinearGradient(0, h * 0.55, 0, h);
                bg.addColorStop(0, "rgba(0,0,0,0)");
                bg.addColorStop(1, "rgba(0,0,0," + (fond.vignette * 0.72).toFixed(2) + ")");
                ctx.fillStyle = bg;
                ctx.fillRect(0, h * 0.55, w, h * 0.45);
            }
        }
    }
}
