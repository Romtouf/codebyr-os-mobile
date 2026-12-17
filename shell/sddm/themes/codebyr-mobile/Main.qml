// Codebyr OS Mobile — écran de verrouillage et de connexion tactile SDDM (Qt6).
// Ergonomie smartphone moderne (horloge centrale, carte obsidienne, pavé PIN tactile,
// clavier virtuel complet, Mode invité en un appui, session Wayland pure).
import QtQuick
import QtQuick.Layouts

Rectangle {
    id: racine
    width: 540
    height: 1170
    color: "#0E1015"

    readonly property bool estFr: !Qt.locale().name || Qt.locale().name.toLowerCase().indexOf("en") !== 0
    readonly property color couleurFond: "#0E1015"
    readonly property color couleurSurface: "#171A22"
    readonly property color couleurChamp: "#10131A"
    readonly property color couleurBord: "#33F6E3D2"
    readonly property color couleurAccent: (typeof config !== "undefined" && config.accent) ? config.accent : "#E8A87C"
    readonly property color couleurAction: "#8D5533"
    readonly property color couleurActionPressee: "#E8A87C"
    readonly property color couleurTexte: "#F6F2EC"
    readonly property color couleurSecondaire: "#A29B92"
    readonly property color couleurErreur: "#E25551"

    property date maintenant: new Date()
    property bool enCours: false
    property bool masquerMdp: true
    property bool afficherPave: height >= 760
    property string messageErreur: ""
    property int indexUtilisateur: 0
    property int indexSession: 0
    property bool aCompteInvite: false

    // Liste filtrée des utilisateurs principaux (le compte « invite » a son propre bouton dédié).
    property var utilisateursPrincipaux: []
    property var sessionsDisponibles: []

    function t(fr, en) {
        return estFr ? fr : en;
    }

    function resoudreUrl(chemin, defaut) {
        var c = chemin ? String(chemin) : defaut;
        if (c.indexOf("://") >= 0) {
            return c;
        }
        return c.charAt(0) === "/" ? ("file://" + c) : c;
    }

    function formaterHeure(d) {
        var h = String(d.getHours());
        var m = String(d.getMinutes());
        if (h.length < 2) { h = "0" + h; }
        if (m.length < 2) { m = "0" + m; }
        return h + ":" + m;
    }

    function salutation(d) {
        var h = d.getHours();
        if (h >= 5 && h <= 11) { return t("Bonjour.", "Good morning."); }
        if (h >= 12 && h <= 17) { return t("Bon après-midi.", "Good afternoon."); }
        if (h >= 18 && h <= 22) { return t("Bonsoir.", "Good evening."); }
        return t("Bonne nuit.", "Good night.");
    }

    function formaterDate(d) {
        var joursFr = ["dimanche", "lundi", "mardi", "mercredi", "jeudi", "vendredi", "samedi"];
        var moisFr = ["janvier", "février", "mars", "avril", "mai", "juin",
                      "juillet", "août", "septembre", "octobre", "novembre", "décembre"];
        var joursEn = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"];
        var moisEn = ["January", "February", "March", "April", "May", "June",
                      "July", "August", "September", "October", "November", "December"];
        if (estFr) {
            return joursFr[d.getDay()] + " " + d.getDate() + " " + moisFr[d.getMonth()];
        }
        return joursEn[d.getDay()] + ", " + moisEn[d.getMonth()] + " " + d.getDate();
    }

    function utilisateurCourant() {
        if (utilisateursPrincipaux.length > 0 && indexUtilisateur < utilisateursPrincipaux.length) {
            return utilisateursPrincipaux[indexUtilisateur];
        }
        return { login: "mobile", nom: "mobile" };
    }

    function nomSessionCourante() {
        if (sessionsDisponibles.length > 0) {
            for (var i = 0; i < sessionsDisponibles.length; i++) {
                if (sessionsDisponibles[i].index === indexSession) {
                    return sessionsDisponibles[i].nom;
                }
            }
        }
        return "Codebyr Wayland";
    }

    function libelleSessionCourte() {
        var nom = nomSessionCourante();
        if (nom.indexOf("Halium") >= 0) {
            return "Codebyr · Halium";
        }
        if (nom.toLowerCase().indexOf("codebyr") >= 0) {
            return "Codebyr · Wayland";
        }
        return nom;
    }

    function reconstruireListes() {
        var uListe = [];
        var inviteVu = false;
        var dernier = (typeof userModel !== "undefined" && userModel.lastUser) ? String(userModel.lastUser) : "";
        var idxChoisi = 0;

        for (var i = 0; i < collecteurUtilisateurs.count; i++) {
            var item = collecteurUtilisateurs.itemAt(i);
            if (!item || !item.uLogin) {
                continue;
            }
            if (item.uLogin === "invite") {
                inviteVu = true;
                continue;
            }
            if (item.uLogin.indexOf("cbyr-") === 0) {
                continue;
            }
            var entree = {
                login: item.uLogin,
                nom: item.uNom && item.uNom.length > 0 ? item.uNom : item.uLogin
            };
            if (dernier && entree.login === dernier) {
                idxChoisi = uListe.length;
            }
            uListe.push(entree);
        }
        if (uListe.length === 0) {
            uListe.push({ login: "mobile", nom: "mobile" });
        }
        utilisateursPrincipaux = uListe;
        indexUtilisateur = Math.min(idxChoisi, uListe.length - 1);
        aCompteInvite = inviteVu;

        var sListe = [];
        var sCodebyr = -1;
        var sDefaut = (typeof sessionModel !== "undefined" && sessionModel.lastIndex >= 0) ? sessionModel.lastIndex : 0;
        for (var j = 0; j < collecteurSessions.count; j++) {
            var sItem = collecteurSessions.itemAt(j);
            if (!sItem) {
                continue;
            }
            var sFile = String(sItem.sFichier || "").toLowerCase();
            var sNom = String(sItem.sNom || "");
            sListe.push({ index: j, nom: sNom, fichier: sFile });
            if (sFile.indexOf("codebyr-halium-mobile") >= 0 || sFile.indexOf("codebyr-mobile") >= 0) {
                sCodebyr = j;
            } else if (sCodebyr < 0 && sNom.toLowerCase().indexOf("codebyr") >= 0) {
                sCodebyr = j;
            }
        }
        sessionsDisponibles = sListe;
        indexSession = sCodebyr >= 0 ? sCodebyr : Math.max(0, sDefaut);
    }

    function lancerConnexion() {
        if (enCours) {
            return;
        }
        var u = utilisateurCourant();
        messageErreur = "";
        enCours = true;
        sddm.login(u.login, champMdp.text, indexSession);
    }

    function lancerInvite() {
        if (enCours) {
            return;
        }
        messageErreur = "";
        enCours = true;
        sddm.login("invite", "", indexSession);
    }

    function basculerSession() {
        if (sessionsDisponibles.length <= 1) {
            return;
        }
        for (var i = 0; i < sessionsDisponibles.length; i++) {
            if (sessionsDisponibles[i].index === indexSession) {
                indexSession = sessionsDisponibles[(i + 1) % sessionsDisponibles.length].index;
                return;
            }
        }
        indexSession = sessionsDisponibles[0].index;
    }

    // Collecteurs discrets pour lire les rôles nommés SDDM sans dépendre d'entiers Qt.UserRole.
    Item {
        visible: false
        Repeater {
            id: collecteurUtilisateurs
            model: typeof userModel !== "undefined" ? userModel : 0
            delegate: Item {
                property string uLogin: typeof model.name !== "undefined" ? String(model.name) : ""
                property string uNom: typeof model.realName !== "undefined" ? String(model.realName) : ""
            }
            onItemAdded: Qt.callLater(racine.reconstruireListes)
            onItemRemoved: Qt.callLater(racine.reconstruireListes)
        }
        Repeater {
            id: collecteurSessions
            model: typeof sessionModel !== "undefined" ? sessionModel : 0
            delegate: Item {
                property string sNom: typeof model.name !== "undefined" ? String(model.name) : ""
                property string sFichier: typeof model.file !== "undefined" ? String(model.file) : ""
            }
            onItemAdded: Qt.callLater(racine.reconstruireListes)
            onItemRemoved: Qt.callLater(racine.reconstruireListes)
        }
    }

    Component.onCompleted: {
        reconstruireListes();
        champMdp.forceActiveFocus();
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: racine.maintenant = new Date()
    }

    Connections {
        target: typeof sddm !== "undefined" ? sddm : null
        function onLoginFailed() {
            racine.enCours = false;
            racine.messageErreur = racine.t(
                "Code ou mot de passe incorrect. Réessayez.",
                "Incorrect PIN or password. Try again."
            );
            champMdp.text = "";
            champMdp.forceActiveFocus();
            secousseErreur.restart();
        }
        function onLoginSucceeded() {
            racine.enCours = false;
            racine.messageErreur = "";
        }
    }

    // Fond plein écran : Crépuscule Cuivre Luma (dégradé + SVG procédural).
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#121017" }
            GradientStop { position: 0.38; color: "#2B1C1E" }
            GradientStop { position: 0.72; color: "#6B392B" }
            GradientStop { position: 1.0; color: "#181112" }
        }
    }

    Image {
        anchors.fill: parent
        source: racine.resoudreUrl(
            typeof config !== "undefined" ? config.background : "",
            "/usr/share/backgrounds/codebyr/luma-copper-dusk.svg"
        )
        fillMode: Image.PreserveAspectCrop
        smooth: true
        asynchronous: false
        opacity: status === Image.Ready ? 0.96 : 0.0
    }

    // Voile subtil façon vignette Luma pour garantir le contraste.
    Rectangle {
        anchors.fill: parent
        color: "#0E1015"
        opacity: 0.36
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: 20
        anchors.rightMargin: 20
        anchors.topMargin: 16
        anchors.bottomMargin: 24
        spacing: 0

        // 1. Barre d'état épurée façon smartphone.
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 34
            spacing: 10

            RowLayout {
                spacing: 8
                Rectangle {
                    Layout.preferredWidth: 8
                    Layout.preferredHeight: 8
                    radius: 4
                    color: racine.couleurAccent
                }
                Text {
                    text: "Codebyr OS Mobile"
                    color: racine.couleurSecondaire
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    font.letterSpacing: 0.6
                }
            }

            Item { Layout.fillWidth: true }

            Rectangle {
                Layout.preferredHeight: 26
                Layout.preferredWidth: etiquetteSession.implicitWidth + 20
                radius: 13
                color: "#171A22"
                border.width: 1
                border.color: racine.couleurBord
                opacity: 0.9

                Text {
                    id: etiquetteSession
                    anchors.centerIn: parent
                    text: racine.libelleSessionCourte()
                    color: racine.couleurSecondaire
                    font.pixelSize: 11
                    font.weight: Font.Medium
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: racine.basculerSession()
                }
            }
        }

        Item { Layout.fillHeight: true; Layout.maximumHeight: 46; Layout.minimumHeight: 10 }

        // 2. Horloge éditoriale Serif façon LumaPhone.
        ColumnLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: 2

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: racine.salutation(racine.maintenant)
                color: racine.couleurAccent
                font.family: "serif"
                font.pixelSize: 16
                font.letterSpacing: 0.8
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: racine.formaterHeure(racine.maintenant)
                color: racine.couleurTexte
                font.family: "serif"
                font.pixelSize: racine.height < 720 ? 48 : 66
                font.weight: Font.Light
                font.letterSpacing: -1.0
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: racine.formaterDate(racine.maintenant)
                color: racine.couleurSecondaire
                font.pixelSize: 14
                font.weight: Font.Normal
                font.letterSpacing: 1.0
            }
        }

        Item { Layout.fillHeight: true; Layout.maximumHeight: 34; Layout.minimumHeight: 12 }

        // 3. Carte de déverrouillage Cuivre Éditorial (verre sombre Luma).
        Rectangle {
            id: carteConnexion
            Layout.alignment: Qt.AlignHCenter
            Layout.fillWidth: true
            Layout.maximumWidth: 380
            Layout.preferredHeight: contenuCarte.implicitHeight + 44
            radius: 26
            color: Qt.rgba(23 / 255, 26 / 255, 34 / 255, 0.90)
            border.width: 1
            border.color: racine.couleurBord

            property real decalageX: 0
            transform: Translate { x: carteConnexion.decalageX }

            SequentialAnimation {
                id: secousseErreur
                NumberAnimation { target: carteConnexion; property: "decalageX"; to: -10; duration: 55 }
                NumberAnimation { target: carteConnexion; property: "decalageX"; to: 10; duration: 55 }
                NumberAnimation { target: carteConnexion; property: "decalageX"; to: -6; duration: 55 }
                NumberAnimation { target: carteConnexion; property: "decalageX"; to: 6; duration: 55 }
                NumberAnimation { target: carteConnexion; property: "decalageX"; to: 0; duration: 55 }
            }

            ColumnLayout {
                id: contenuCarte
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 22
                spacing: 16

                // Identité utilisateur + emblème du Sceau.
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 14

                    Rectangle {
                        Layout.preferredWidth: 48
                        Layout.preferredHeight: 48
                        radius: 24
                        color: "#212632"
                        border.width: 1.5
                        border.color: racine.couleurAccent

                        Image {
                            id: logoSceau
                            anchors.centerIn: parent
                            width: 28
                            height: 28
                            source: racine.resoudreUrl(
                                typeof config !== "undefined" ? config.logo : "",
                                "/usr/share/icons/hicolor/scalable/apps/codebyr-logo.svg"
                            )
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                        }

                        // Repli vectoriel net si le plugin SVG n'est pas encore prêt.
                        Text {
                            anchors.centerIn: parent
                            visible: logoSceau.status !== Image.Ready
                            text: racine.utilisateurCourant().nom.charAt(0).toUpperCase()
                            color: racine.couleurAccent
                            font.pixelSize: 20
                            font.bold: true
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        Text {
                            text: racine.utilisateurCourant().nom
                            color: racine.couleurTexte
                            font.pixelSize: 18
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                        Text {
                            text: racine.t("Espaces isolés · Verrouillé", "Isolated Spaces · Locked")
                            color: racine.couleurSecondaire
                            font.pixelSize: 12
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }

                    // Sélecteur discret uniquement s'il y a plusieurs comptes principaux.
                    RowLayout {
                        visible: racine.utilisateursPrincipaux.length > 1
                        spacing: 6

                        Rectangle {
                            Layout.preferredWidth: 34
                            Layout.preferredHeight: 34
                            radius: 17
                            color: zonePrec.pressed ? "#1D313D" : "#0B161C"
                            border.width: 1
                            border.color: racine.couleurBord
                            Text { anchors.centerIn: parent; text: "‹"; color: racine.couleurTexte; font.pixelSize: 18 }
                            MouseArea {
                                id: zonePrec
                                anchors.fill: parent
                                onClicked: {
                                    var n = racine.utilisateursPrincipaux.length;
                                    racine.indexUtilisateur = (racine.indexUtilisateur - 1 + n) % n;
                                }
                            }
                        }

                        Rectangle {
                            Layout.preferredWidth: 34
                            Layout.preferredHeight: 34
                            radius: 17
                            color: zoneSuiv.pressed ? "#1D313D" : "#0B161C"
                            border.width: 1
                            border.color: racine.couleurBord
                            Text { anchors.centerIn: parent; text: "›"; color: racine.couleurTexte; font.pixelSize: 18 }
                            MouseArea {
                                id: zoneSuiv
                                anchors.fill: parent
                                onClicked: {
                                    var n = racine.utilisateursPrincipaux.length;
                                    racine.indexUtilisateur = (racine.indexUtilisateur + 1) % n;
                                }
                            }
                        }
                    }
                }

                // Champ mot de passe / code PIN.
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 52
                    radius: 14
                    color: racine.couleurChamp
                    border.width: champMdp.activeFocus ? 1.8 : 1
                    border.color: racine.messageErreur.length > 0
                        ? racine.couleurErreur
                        : (champMdp.activeFocus ? racine.couleurAccent : racine.couleurBord)

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 16
                        anchors.rightMargin: 8
                        spacing: 8

                        TextInput {
                            id: champMdp
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            color: racine.couleurTexte
                            selectionColor: racine.couleurAction
                            selectedTextColor: "#FFFFFF"
                            font.pixelSize: 16
                            echoMode: racine.masquerMdp ? TextInput.Password : TextInput.Normal
                            passwordCharacter: "•"
                            verticalAlignment: TextInput.AlignVCenter
                            clip: true
                            enabled: !racine.enCours
                            onTextChanged: {
                                if (racine.messageErreur.length > 0 && text.length > 0) {
                                    racine.messageErreur = "";
                                }
                            }
                            Keys.onReturnPressed: racine.lancerConnexion()
                            Keys.onEnterPressed: racine.lancerConnexion()

                            Text {
                                anchors.fill: parent
                                verticalAlignment: Text.AlignVCenter
                                visible: champMdp.text.length === 0
                                text: racine.t("Code PIN ou mot de passe", "PIN or password")
                                color: "#5D7380"
                                font.pixelSize: 15
                            }
                        }

                        Rectangle {
                            Layout.preferredWidth: etiquetteOeil.implicitWidth + 16
                            Layout.preferredHeight: 36
                            radius: 10
                            color: zoneOeil.pressed ? "#172731" : "transparent"

                            Text {
                                id: etiquetteOeil
                                anchors.centerIn: parent
                                text: racine.masquerMdp ? racine.t("Voir", "Show") : racine.t("Cacher", "Hide")
                                color: racine.couleurSecondaire
                                font.pixelSize: 12
                                font.weight: Font.Medium
                            }

                            MouseArea {
                                id: zoneOeil
                                anchors.fill: parent
                                onClicked: racine.masquerMdp = !racine.masquerMdp
                            }
                        }
                    }
                }

                // Message d'erreur clair (contraste élevé).
                Rectangle {
                    visible: racine.messageErreur.length > 0
                    Layout.fillWidth: true
                    Layout.preferredHeight: texteErreur.implicitHeight + 16
                    radius: 12
                    color: Qt.rgba(226 / 255, 85 / 255, 81 / 255, 0.14)
                    border.width: 1
                    border.color: Qt.rgba(226 / 255, 85 / 255, 81 / 255, 0.55)

                    Text {
                        id: texteErreur
                        anchors.fill: parent
                        anchors.margins: 8
                        text: racine.messageErreur
                        color: "#FFB4AB"
                        font.pixelSize: 13
                        wrapMode: Text.WordWrap
                        horizontalAlignment: Text.AlignHCenter
                    }
                }

                // Bouton principal « Déverrouiller ».
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 52
                    radius: 14
                    color: racine.enCours
                        ? "#173642"
                        : (zoneValider.pressed ? racine.couleurActionPressee : racine.couleurAction)

                    Text {
                        anchors.centerIn: parent
                        text: racine.enCours
                            ? racine.t("Déverrouillage…", "Unlocking…")
                            : racine.t("Déverrouiller", "Unlock")
                        color: "#FFFFFF"
                        font.pixelSize: 16
                        font.weight: Font.DemiBold
                        font.letterSpacing: 0.3
                    }

                    MouseArea {
                        id: zoneValider
                        anchors.fill: parent
                        enabled: !racine.enCours
                        onClicked: racine.lancerConnexion()
                    }
                }

                // Bascule discrète pavé numérique tactile.
                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredHeight: 30
                    Layout.preferredWidth: etiquettePave.implicitWidth + 24
                    radius: 15
                    color: zoneBasculePave.pressed ? "#1A2B36" : "transparent"

                    Text {
                        id: etiquettePave
                        anchors.centerIn: parent
                        text: racine.afficherPave
                            ? racine.t("Masquer le pavé numérique", "Hide numeric keypad")
                            : racine.t("Afficher le pavé numérique", "Show numeric keypad")
                        color: racine.couleurSecondaire
                        font.pixelSize: 12
                    }

                    MouseArea {
                        id: zoneBasculePave
                        anchors.fill: parent
                        onClicked: racine.afficherPave = !racine.afficherPave
                    }
                }
            }
        }

        Item { Layout.fillHeight: true; Layout.maximumHeight: 24; Layout.minimumHeight: 10 }

        // 4. Pavé numérique circulaire tactile façon Android (masqué si le clavier virtuel complet s'ouvre).
        GridLayout {
            visible: racine.afficherPave && !Qt.inputMethod.visible
            Layout.alignment: Qt.AlignHCenter
            columns: 3
            rowSpacing: 12
            columnSpacing: 22

            Repeater {
                model: ["1", "2", "3", "4", "5", "6", "7", "8", "9", "DEL", "0", "OK"]

                delegate: Rectangle {
                    required property string modelData
                    Layout.preferredWidth: 64
                    Layout.preferredHeight: 64
                    radius: 32
                    color: modelData === "OK"
                        ? (zoneTouche.pressed ? racine.couleurActionPressee : racine.couleurAction)
                        : (zoneTouche.pressed ? "#2A303E" : Qt.rgba(23 / 255, 26 / 255, 34 / 255, 0.88))
                    border.width: modelData === "OK" ? 0 : 1
                    border.color: racine.couleurBord

                    Text {
                        anchors.centerIn: parent
                        text: modelData === "DEL" ? "×" : (modelData === "OK" ? "✓" : modelData)
                        color: modelData === "DEL" ? racine.couleurSecondaire : "#FFFFFF"
                        font.pixelSize: (modelData === "DEL" || modelData === "OK") ? 22 : 24
                        font.weight: modelData === "OK" ? Font.Bold : Font.Normal
                    }

                    MouseArea {
                        id: zoneTouche
                        anchors.fill: parent
                        enabled: !racine.enCours
                        onClicked: {
                            if (modelData === "DEL") {
                                if (champMdp.text.length > 0) {
                                    champMdp.text = champMdp.text.slice(0, -1);
                                }
                            } else if (modelData === "OK") {
                                racine.lancerConnexion();
                            } else {
                                champMdp.text = champMdp.text + modelData;
                            }
                            champMdp.forceActiveFocus();
                        }
                    }
                }
            }
        }

        Item { Layout.fillHeight: true; Layout.minimumHeight: 14 }

        // 5. Barre basse : Mode invité en un appui + Redémarrer / Éteindre.
        RowLayout {
            Layout.fillWidth: true
            Layout.maximumWidth: 380
            Layout.alignment: Qt.AlignHCenter
            spacing: 12

            Rectangle {
                visible: racine.aCompteInvite
                Layout.preferredHeight: 46
                Layout.fillWidth: true
                radius: 23
                color: zoneInvite.pressed ? "#2A303E" : Qt.rgba(23 / 255, 26 / 255, 34 / 255, 0.90)
                border.width: 1
                border.color: racine.couleurBord

                RowLayout {
                    anchors.centerIn: parent
                    spacing: 8

                    Rectangle {
                        Layout.preferredWidth: 9
                        Layout.preferredHeight: 9
                        radius: 4.5
                        color: "#BF7600"
                    }

                    Text {
                        text: racine.t("Mode invité", "Guest mode")
                        color: racine.couleurTexte
                        font.pixelSize: 14
                        font.weight: Font.Medium
                    }
                }

                MouseArea {
                    id: zoneInvite
                    anchors.fill: parent
                    enabled: !racine.enCours
                    onClicked: racine.lancerInvite()
                }
            }

            Item {
                visible: !racine.aCompteInvite
                Layout.fillWidth: true
            }

            // Bouton Redémarrer (icône vectorielle nette, zéro glyphe manquant).
            Rectangle {
                visible: typeof sddm === "undefined" || sddm.canReboot
                Layout.preferredWidth: 46
                Layout.preferredHeight: 46
                radius: 23
                color: zoneRedemarrer.pressed ? "#2A303E" : Qt.rgba(23 / 255, 26 / 255, 34 / 255, 0.90)
                border.width: 1
                border.color: racine.couleurBord

                Canvas {
                    anchors.centerIn: parent
                    width: 20
                    height: 20
                    onPaint: {
                        var ctx = getContext("2d");
                        ctx.reset();
                        ctx.strokeStyle = "#93A6B0";
                        ctx.lineWidth = 2;
                        ctx.lineCap = "round";
                        ctx.beginPath();
                        ctx.arc(10, 10, 6.5, 0.4, Math.PI * 1.85, false);
                        ctx.stroke();
                        ctx.beginPath();
                        ctx.moveTo(13.5, 3.5);
                        ctx.lineTo(16.5, 6.5);
                        ctx.lineTo(12.8, 7.8);
                        ctx.stroke();
                    }
                }

                MouseArea {
                    id: zoneRedemarrer
                    anchors.fill: parent
                    onClicked: sddm.reboot()
                }
            }

            // Bouton Éteindre (icône vectorielle nette, zéro glyphe manquant).
            Rectangle {
                visible: typeof sddm === "undefined" || sddm.canPowerOff
                Layout.preferredWidth: 46
                Layout.preferredHeight: 46
                radius: 23
                color: zoneEteindre.pressed ? "#381B1E" : Qt.rgba(23 / 255, 26 / 255, 34 / 255, 0.90)
                border.width: 1
                border.color: racine.couleurBord

                Canvas {
                    anchors.centerIn: parent
                    width: 20
                    height: 20
                    onPaint: {
                        var ctx = getContext("2d");
                        ctx.reset();
                        ctx.strokeStyle = "#E25551";
                        ctx.lineWidth = 2;
                        ctx.lineCap = "round";
                        ctx.beginPath();
                        ctx.arc(10, 10.5, 6.5, -Math.PI * 0.28, Math.PI * 1.28, false);
                        ctx.stroke();
                        ctx.beginPath();
                        ctx.moveTo(10, 2.5);
                        ctx.lineTo(10, 9.5);
                        ctx.stroke();
                    }
                }

                MouseArea {
                    id: zoneEteindre
                    anchors.fill: parent
                    onClicked: sddm.powerOff()
                }
            }
        }
    }

    // Clavier virtuel complet (QtQuick.VirtualKeyboard) chargé sans bloquer si absent.
    Item {
        id: conteneurClavierVirtuel
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        z: 10
        Component.onCompleted: {
            try {
                Qt.createQmlObject(
                    'import QtQuick; import QtQuick.VirtualKeyboard; ' +
                    'InputPanel { anchors.left: parent.left; anchors.right: parent.right; ' +
                    'anchors.bottom: parent.bottom; visible: active }',
                    conteneurClavierVirtuel,
                    "clavierVirtuelSDDM"
                );
            } catch (_e) {
            }
        }
    }
}
