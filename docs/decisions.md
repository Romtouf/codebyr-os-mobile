# Fiches de décision — l'histoire des règles du code

Le code de Codebyr dit **la règle** et **sa raison**, au présent. Ce qui a été
constaté, quand, et comment on y est arrivé vit ici : un commentaire n'est pas
un journal (analyse externe du 01/10/2026, point 2.3). Les failles de sécurité,
elles, sont décrites dans [SECURITY.md](../SECURITY.md), et chaque version
dans le [CHANGELOG](../CHANGELOG.md).

Une règle du code qui paraît excessive a souvent son histoire ci-dessous :
lisez-la avant de la retirer.

---

## Le service des comptes d'Espaces (`usr/lib/codebyr/codebyr-uid`)

**Ne jamais ouvrir le dossier d'exécution du bureau** — mesuré le 14/09/2026 :
l'ouvrir rendait joignable le bus de session du bureau, donc `systemd --user`,
donc l'exécution hors du bac à sable.

**S'arrêter au repos** — constaté le 14/09/2026 sur la machine d'essai : le
service restait en mémoire jusqu'au redémarrage dès qu'un Espace avait été
ouvert une fois.

**Le premier processus annonce qu'il écoute** — constaté le 14/09/2026 : un
premier processus mort au lancement ne se voyait nulle part, la socket
d'ordres (créée par root) acceptant les connexions sans que personne y
réponde ; le bureau attendait indéfiniment.

**Tout ou rien à la préparation** — constaté le 14/09/2026 : le premier
processus refusait de démarrer alors que le socket Wayland était déjà monté
chez l'Espace et le droit déjà accordé ; rien n'était défait, et l'essai
suivant a monté un second socket par-dessus le premier.

**Retirer les montages empilés avant d'en poser un** — constaté le 14/09/2026 :
la fermeture n'en retirait qu'un, et le dossier survivait à l'Espace.

**Ne taire aucun démontage refusé** — constaté le 14/09/2026 : la fermeture se
disait réussie en laissant le montage en place.

**L'Espace écrit dans son dossier d'exécution sans prise sur les sockets
présentés** — mesuré le 15/09/2026 : un montage lié ne peut être ni supprimé,
ni renommé, ni remplacé par un lien, fût-ce par le propriétaire du dossier.

**La carte graphique par droit nominatif** — mesuré le 15/09/2026 : sans lui,
un Espace sous compte séparé dessine avec le processeur.

**N'attendre que les enfants directs du premier processus** — constaté le
15/09/2026, au journal : « abandonné par un service arrêté, mais encore
utilisé : conservé », la fenêtre venant d'être fermée. Les portails et
auxiliaires Flatpak démarrés par le bus survivent aux fenêtres.

**Refermer les Espaces abandonnés** — constaté le 15/09/2026 sur la machine
d'essai : un Espace fermé depuis longtemps gardait l'accès à
`/dev/dri/renderD128`, après un arrêt du service pendant qu'il était ouvert.

**Ouvrir les sockets du bureau sans suivre de lien, et travailler sur le
descripteur** — reproduit le 29/09/2026 : un lien `wayland-9` → `/etc/shadow`
dans le dossier d'exécution du bureau faisait de tout compte du bureau un root
(SECURITY.md, 1.16.2). `/proc/self/fd/N` mène au fichier ouvert sans relire son
nom : mesuré le même jour avec mount (util-linux 2.41) et setfacl (acl 2.3.2) ;
sans `--no-canonicalize`, mount atterrissait sur la cible d'un lien posé à la
destination.

**Reconnaître un montage par la table du noyau** — trouvé le 02/10/2026 par le
banc d'essai du service (`tests/uid_harnais.py`) : `os.path.ismount` ne voit
pas un montage lié venu du même système de fichiers ; sur un `/run` d'un seul
tenant, la fermeture laissait le montage et le droit sur le socket du bureau
(SECURITY.md, 1.21.0).

## Le lanceur des Espaces (`usr/bin/codebyr-space`) et ses modules

**Créer le dossier du journal des refus avant le filtre** — constaté le
14/09/2026 : pour un Espace à compte dédié, personne ne le créait ; les refus
de la Banque n'étaient notés nulle part, et Configuration ne pouvait plus
proposer d'autoriser le domaine manquant.

**Vérifier les associations de fichiers posées, pas l'absence d'erreur** —
constaté le 14/09/2026 : elles n'étaient pas posées et la préparation se disait
réussie ; ce sont elles qui ouvrent sous cloche un fichier venu d'ailleurs.

**Poser les droits des boîtes par le descripteur, jamais par une ACL par
défaut** — reproduit dans le WSL avec deux comptes sans privilège le
14/09/2026 : le masque d'une ACL suit le mode de création (« effective: --- »),
et le bureau ne pouvait rien relever, sans que rien ne le dise.

**Oublier une seule fois les échecs de vignettes** — constaté le 29/09/2026 sur
la VM : 45 échecs, tous antérieurs à l'arrivée de l'outil qui les fabrique.

**Flatpak et le dossier d'exécution** — mesuré le 15/09/2026 : Flatpak monte un
bac à sable sous le dossier d'exécution, et échoue s'il n'est pas à la place
attendue (`/run/user/<uid>`) ; sous un chemin de notre invention, il remontait
jusqu'à un dossier de root (« Failed to sync »). D'où, en 1.16.0, le dossier
d'exécution canonique de chaque Espace (`comptes.py`, `bac_a_sable.py`), et le
bus de l'Espace à sa place, sur lequel le portail démarre de lui-même
(`codebyr-espace-init`).

**La carte graphique : le nœud de rendu seul** — mesuré le 15/09/2026 : il
suffit à l'accélération matérielle, et c'est le seul que logind ouvre à une
application ordinaire.

**Démarrer dans le dossier de l'Espace** (`--chdir`) — 28/09/2026 : sous compte
séparé, un terminal s'ouvrait dans `/`, et `ls` montrait le système.

**Un shell dans le bac à sable** (`codebyr-espace-init`) — constaté le
28/09/2026, quand le compte séparé est devenu le défaut : tout terminal lançait
`nologin` et « moulinait » sans jamais s'afficher.

**La vérification d'isolation refuse de tourner depuis un Espace** — lancée
depuis Banque le 12/09/2026, elle a annoncé « aucun réseau » pour un Espace
ordinaire, puis « ne publiez pas cette version ».

**Ouvrir les dossiers intermédiaires en O_PATH** (`fichiers_surs.py`) —
constaté le 14/09/2026 : toute écriture dans le dossier d'un Espace à compte
dédié échouait, le compte ne pouvant lire `/var/lib/codebyr/espaces/<uid>`.

**Refermer toujours le bout transmis d'un ordre** (`ordres_espace.py`) — vu dans
le WSL le 14/09/2026 : le fil attendait à jamais un correspondant disparu. La
marque « compte séparé retiré » : relevé le 01/10/2026 en relisant le code (un
Espace rouvert vide après le retrait du réglage).

**Déposer dans SA boîte** (`envois.py`) — constaté le 24/08/2026 : « Envoyer »
copiait dans un dossier fantôme du bac à sable et annonçait « Copié ». Le
14/09/2026, un silence cachait qu'aucun envoi ne partait d'un Espace à compte
dédié.

**Les liens qui restent dans l'instantané** (`archives.py`) — constaté le
12/09/2026 sur une VM : « Revenir à un instantané » échouait toujours sur une
archive produite par Codebyr (le profil Firefox contient des liens).

**Les identifiants d'Espace** (`registre.py`) — constaté le 29/09/2026 :
« 2025 Projets » donnait un identifiant qu'un compte Unix refuse ; l'Espace se
créait, puis refusait de s'ouvrir sous compte séparé.

**Le profil de Firefox où poser le bouclier** (`navigateur.py`) — constaté le
29/09/2026 sur la VM : écrire dans `codebyr.default` posait le bouclier dans un
profil que personne n'ouvrait, et le bouclier, déposé à la main, était muet
depuis la 1.6.0 ; la copie déposée se retire, Firefox la réinstalle par la
politique avec son droit (mesuré le même jour).

**Le filtre d'appels système** (`filtre_syscalls.py`) — liste des appels
connus relevée le 29/09/2026 (libseccomp 2.6.0) ; écartés établis par deux
mesures sur la VM le même jour (Firefox et une vidéo, Fichiers et ses
vignettes, une application Flatpak, la console). Sockets restreintes le
02/10/2026 (SECURITY.md, 1.20.0).

**L'autotest du poste** (`autotest.py`) — le 20/08/2026, « Ouvrir en Jetable »
a été livré, testé, empaqueté — et ne fonctionnait pas : le greffon n'était
pas installé. Le même jour, l'ajout d'une sous-clé a rendu le trousseau apt de
tout le parc obsolète.

## Le bureau

**L'identité des fenêtres** (`codebyr-config`, `codebyr-bienvenue`,
`codebyr-assistant`) — constaté le 13/09/2026 sur une installation réelle :
sans `GLib.set_prgname`, l'icône générique (un losange gris) dans le dock, la
vue d'ensemble et Alt+Tab. Le cache d'icônes rafraîchi par le postinst : même
date, même losange, sur une machine où apt avait créé le cache avant l'icône.

**L'extension GNOME** — l'étiquette du nom, enfant du liseré, a cessé de
s'afficher pendant six semaines (constaté le 13/09/2026) ; l'étiquette posée
sur Fichiers en haut d'écran recouvrait son premier bouton (même jour) ; la
variante de l'icône du Sceau retenue à l'aperçu du 15/09/2026 ; « Autres
applications… » muette par une variable qui masquait `remplir` (vu le
01/10/2026) ; la session ouverte sur la vue d'ensemble, dont le dock et
l'icône sous les fenêtres recouvraient le bouton « Suivant » de Bienvenue (même
jour).

**La colonne « Provenance »** (`codebyr-provenance.py`) — une soirée perdue le
23/08/2026 sur des emblèmes d'icônes qui ne se chargeaient pas, sans message.

## Le démarrage

**L'écran de démarrage** (`codebyr.script`) — l'invite de phrase de passe
restait invisible sur la première installation chiffrée (13/09/2026) ; le logo
glissait au changement de définition (01/10/2026, sur la VM).

**GRUB** (`91-codebyr-demarrage.cfg`) — essayé sur la VM le 01/10/2026 : F4
ouvre le menu, Maj maintenue ne fait rien sous VMware, Échap mène au menu de
VMware ou à l'invite `grub>` ; `piix4_smbus … SMBus base address
uninitialized` s'affichait avant le logo malgré « quiet ».

**L'espace d'échange chiffré** (`codebyr-durcir-poste`) — constaté le
28/09/2026 sur une installation neuve de la 1.16.0.

## Le paquet

**Copier, et non déplacer, à la déviation** (`codebyr-tools.preinst`) —
constaté le 28/09/2026 : dpkg signalait « dangereux, utilisez --no-rename ».
La déviation de l'avatar éprouvée le 01/10/2026 sur une copie du système de
l'ISO 1.16.8.

**Le profil AppArmor du service** (`etc/apparmor.d/codebyr-uid`) — constaté
sur la machine d'essai le 14/09/2026 : sans la lecture de `/usr/share/codebyr`,
le service ne démarrait pas, AppArmor refusant en silence ; sans `capability
kill`, la fermeture échouait en silence (même jour) ; sans `/proc`, le
rangement des Espaces abandonnés échouait (15/09/2026).

## Le dock

**Variante A** — choisie sur maquette le 02/10/2026 parmi trois (A : toujours
visible, une pastille par fenêtre ; B : une icône par Espace ; C : un dock qui
se cache). La B s'allongeait d'une icône par Espace et par application ; la C
cachait la couleur des Espaces la plupart du temps.

**Dash to Dock, avec l'indicateur de GNOME** — ses propres points se dessinent
d'une seule couleur, dans une classe qu'il n'expose pas. Les pastilles sont
posées par l'extension Codebyr sur `AppDisplay.AppIcon`, dont ses icônes
héritent : quand le dock change, les pastilles restent.

**Firefox sans identifiant par Espace** — vu sur la VM le 02/10/2026 : ses
fenêtres d'Espace apparaissaient à part, sous une icône générique.
`MOZ_APP_REMOTINGNAME` et `--class codebyr-<Espace>` (deux restes de la 1.0,
quand l'extension reconnaissait un Espace à sa classe) fixaient chacun
l'identifiant ; retirer le premier ne suffisait pas.

**Des pastilles de même taille** — une pastille plus grande pour la fenêtre
active passait pour une erreur (vu sur la VM le même jour) ; elle est
seulement cerclée de blanc.

**Alt+Tab : les mêmes pastilles, et le nom de l'Espace sous chaque vignette**
— Alt+Tab a ses propres icônes (`altTab.js`), qui n'héritent pas de
`AppDisplay.AppIcon`. Elles sont décorées à l'ouverture, une fois : GNOME y
fige lui-même la liste des fenêtres. Sous les vignettes, le nom en clair, car
la couleur seule ne se lit pas par tout le monde. Points d'accroche relevés
dans GNOME Shell 48.7, celui de Debian 13 ; une erreur de l'extension n'y
prive jamais d'Alt+Tab.

## Firefox sans contenu sponsorisé ni articles recommandés

Vu sur la VM le 02/10/2026 : raccourcis sponsorisés (Amazon, Temu…) sur le
nouvel onglet. Coupés par politique d'entreprise, dans le fichier déjà livré
pour le bouclier : elle vaut pour tous les profils, ceux des Espaces compris.
Les articles recommandés aussi, à la demande de l'utilisateur après l'essai.
Rien n'est verrouillé : l'utilisateur garde la main. `Stories` et
`SponsoredStories` n'existent qu'à partir de Firefox 141 ; Firefox 140 ESR
ignore une clé inconnue sans rejeter les autres (`allowAdditionalProperties`),
elles serviront avec Firefox 153 ESR.

## Le nom de code de Debian

`VERSION_CODENAME` reste celui de Debian (`trixie`), dans `/etc/os-release` et
`/etc/lsb-release`. De la 1.0 à la 1.20.0, Codebyr y mettait `codebyr` :
unattended-upgrades, qui désigne les archives Debian permises par
`codename=${distro_codename}` (lu par `lsb_release -c`), n'en acceptait plus
aucune, et rien de Debian ne s'installait seul, sécurité comprise. Trouvé le
08/10/2026 en faisant tourner unattended-upgrades sur la VM, de 1.20.0 vers
1.21.0~essai6 : le dock, exigé par le paquet, restait « kept back ».
Le nom de code est corrigé plutôt que les origines permises (des motifs
`codename=trixie` dans le fichier 51) : il est lu aussi par les instructions
des dépôts tiers.

**Le dock attend la 1.21.1** — le correctif voyage dans `codebyr-tools`, et une
machine non corrigée refuse toute version qui exige un paquet Debian qu'elle
n'a pas ; apt ne visant que la version la plus récente, elle y resterait
bloquée pour toujours. La 1.21.0 corrige donc sans rien exiger de nouveau ; la
1.21.1, une semaine plus tard au moins, exigera le dock. Avant elle, une
nouvelle image : celles jusqu'à la 1.18.2 portent le défaut, et une machine
fraîchement installée depuis l'une d'elles serait bloquée de même. Un
« Recommends » ne contourne rien : unattended-upgrades suit aussi les
recommandations (`follow_deps`).

## Liste de banques

Lue le 13/11/2026 sur le site officiel de chaque banque : la page d'accueil,
et, quand la page le contient, l'hôte du lien « Espace client ». Domaine retenu :
le domaine enregistré de cet hôte (`monespace.lcl.fr` → `lcl.fr`), que la
configuration étend à ses sous-domaines. Lien de connexion lu pour 14 banques ;
pour Caisse d'Épargne, Banque Populaire et Crédit Mutuel, seule la page
d'accueil (le lien n'est pas dans le HTML servi). BNP Paribas, Hello bank! et
Revolut refusent la lecture automatique (HTTP 403) : absentes, faute de
vérification, plutôt que devinées. Un domaine manquant pour la connexion se
voit dans « Sites bloqués », que la configuration propose d'ajouter.

## L'écran de connexion

GNOME 48 n'a aucun réglage pour son fond, qui vient du thème de GNOME Shell
(`#lockDialogGroup`). Remplacer ce thème (`gnome-shell-theme.gresource`)
changerait toute l'interface et casserait à chaque version — refusé, comme le
thème GTK sur mesure. Une extension système qui ne déclare que le mode
« gdm » ajoute sa feuille de style ; la session de l'écran de connexion lit
`enabled-extensions` par défaut comme les autres. Fond : celui de l'écran de
verrouillage (`codebyr-sombre.png`), sur lequel le texte clair de GDM reste
lisible.

## Mode sombre

Clair par défaut, comme GNOME — décidé le 13/11/2026. Les applications
Codebyr suivent le réglage (libadwaita), le fond d'écran a ses deux versions,
et la barre de GNOME reste sombre dans les deux cas.

## Microcode et redémarrage

Le microcode est EXIGÉ par le paquet. D'abord seulement recommandé, par
crainte d'une machine sans la section non-free-firmware dans ses sources :
essayé sur la VM le 13/11/2026, la mise à jour automatique n'installe pas les
recommandations nouvelles — le microcode n'arrivait sur aucune machine
installée. Or l'image écrit non-free-firmware dans les sources de toute
machine depuis la 1.0 (`--archive-areas`) : l'exiger est sûr, et un test le
vérifie. Le redémarrage attendu se lit dans `/run/reboot-required`, que le
hook noyau d'unattended-upgrades écrit déjà : pas de détection maison.

## Clés USB

Un document ouvert depuis une clé USB inconnue part dans le Jetable (1.22.0).
Mesuré dans l'image le 17/11/2026 avant d'être bâti : un `mimeapps.list` posé
dans `/etc/xdg` passe bien devant le `gnome-mimeapps.list` de GNOME, et la
liste de secours de GNOME place le Jetable devant Evince pour un PDF — d'où
`associations.py`, qui relit les préférences en sautant celles de Codebyr au
lieu de redemander à GNOME. Écartés : un réglage par type de fichier ne peut
pas dépendre de l'endroit où vit le fichier, et Fichiers n'offre aucun moyen
d'intercepter un double-clic. Les archives restent hors du fichier système :
Fichiers ne les décompresse lui-même que s'il en est l'application par
défaut. La confiance se donne clé par clé, sur le modèle de « Ce fichier
m'appartient », pour que la fonction ne soit pas coupée par ceux dont la clé
est la leur.

## Codebyr OS Mobile — socle arm64 et séparation multi-SoC

Portage sur Debian trixie `arm64` (`aarch64`) sans dupliquer le cœur de Codebyr
et sans aucune dépendance matérielle en dur dans `usr/share/codebyr/`,
`codebyr-space` ni `codebyr-uid`.

- **Abstraction plateforme (`/etc/codebyr/backend.json`, `plateforme.py`)** :
  le cœur lit un profil matériel validé par liste blanche stricte de
  périphériques (`/dev/dri`, `/dev/mali*`, `/dev/kgsl-3d*`, `/dev/ion`,
  `/dev/dma_heap`, `/dev/*binder*`). En l'absence de fichier (tout PC
  existant), le profil bureau `mainline` s'applique à l'identique. Un fichier
  présent mais mal formé ou hors liste blanche échoue fermé (`ValueError`).
  Trois paquets mutuellement exclusifs (`Provides/Conflicts: codebyr-backend`)
  fournissent `mainline`, `halium-mediatek` et `halium-snapdragon`.
- **Shell graphique mobile retenu** : **Plasma Mobile 6 (`kwin-wayland` +
  QML/Kirigami)** + `firefox-esr` avec `firefox-esr-mobile-config` (qui
  conserve le bouclier anti-hameçonnage signé Mozilla et `policies.json`).
  GNOME Shell on Mobile est écarté en raison de son absence de packaging
  Debian trixie stable et de son support Halium/`libhybris` non industrialisé.
- **Filtre seccomp `aarch64` et profils Halium** : table figée distincte
  `CONNUS_AARCH64` (321 appels `asm-generic` de Linux 6.12 / libseccomp 2.6.0,
  sans les appels POSIX pré-`*at` ni x86). Sur `mainline` (PC et mobile),
  `ioctl` reste inchangé. Sur Halium uniquement, une partition exacte en
  8 règles masquées disjointes sépare les `ioctl` hors Binder (`'b'` = `0x62`) :
  `halium-sans-gpu` (Banque, Coffre, Jetable) refuse tout `ioctl` Binder par
  `EPERM` ; `halium-gpu` n'autorise que les 8 `ioctl` client nécessaires à
  `libhybris`/`libgbinder` et refuse explicitement `BINDER_SET_CONTEXT_MGR*`
  et `BINDER_FREEZE` par `EPERM`.
- **Groupes noyau Android (`CONFIG_ANDROID_PARANOID_NETWORK`)** : sur un noyau
  Halium où `AF_INET`/`AF_INET6` exige le GID `3003` (`aid_inet`), `codebyr-uid`
  peut passer un ensemble minimal de GID validés (`1..65533`) à `setpriv --groups`
  au lieu de `--clear-groups`. Ce GID n'est jamais accordé à un Espace hors-ligne
  (Coffre, pièce jointe) ; il reste accordé à Banque car son relais local
  (`relais_reseau.py`) ouvre une socket `AF_INET` sur `127.0.0.1` à l'intérieur
  du namespace réseau isolé `--unshare-net` (qui ne contient aucune interface
  externe). Le GID GPU (`1003`, `aid_graphics`) n'est jamais accordé quand
  `gpu=false`.
- **Confinement AppArmor sur Halium** : le profil de base `/etc/apparmor.d/codebyr-uid`
  n'est élargi que de la lecture `/etc/codebyr/backend.json r,`. Les lectures
  des périphériques Mali/Adreno/Binder ne sont installées que dans
  `/etc/apparmor.d/local/codebyr-uid` par les paquets `codebyr-backend-halium-*`.
- **Empaquetage mobile dédié (`packaging/build-mobile-deb.sh`)** : construit
  `codebyr-mobile-core_<ver>_arm64.deb` (sans `intel-microcode`, `amd64-microcode`,
  `python3-nautilus`, `dashtodock` ni GRUB) et les trois paquets `codebyr-backend-*`,
  sans modifier `packaging/build-deb.sh` ni régresser la chaîne PC.

## Codebyr OS Mobile — image QEMU arm64 et anti-usurpation KWin Wayland

- **Chaîne d'image reproductible sans root (`mmdebstrap` + `mke2fs -d`)** :
  `scripts/build-rootfs.sh` assemble `core/packages.list`,
  `backends/<backend>/packages.list` et `devices/<codename>/packages.list`
  avec `APT::Install-Recommends "false"` et `SOURCE_DATE_EPOCH`. L'image disque
  QEMU (`scripts/build-qemu-image.sh`) est fabriquée en espace utilisateur
  via `mke2fs -d`, sans montage loopback privilégié, et amorcée en géométrie
  smartphone verticale (`540x1170`, `virtio-gpu-pci` + `virtio-tablet-pci`).
- **Identification d'Espace anti-usurpation (`codebyr-shell-identite` + script KWin)** :
  le script KWin Wayland (`codebyr-mobile-espaces`) ne lit que `win.pid`
  (obtenu par KWin auprès du noyau via `SO_PEERCRED` sur le socket Wayland).
  Le service hôte `codebyr-shell-identite` (inaccessible aux Espaces : bus de
  session hôte non monté, socket locale `0600` filtrée par `SO_PEERCRED`) lit
  `Uid:` dans `/proc/<pid>/status` et décompose `cbyr-<uid>-<espace>`. Pour le
  mode invité uniquement, repli sur la filiation noyau (`PPid:` + marqueur hôte
  `pid-<n>`/`birth-<n>`). Le titre de fenêtre, `app_id` et `/proc/<pid>/environ`
  ne sont jamais crus.
- **Zone système non recouvrable** : dès qu'une fenêtre est identifiée comme
  appartenant à un Espace isolé, le script KWin refuse son passage en plein écran
  (`win.fullScreen = false`), ce qui garantit que la barre haute Plasma Mobile
  portant l'applet `org.codebyr.mobile.bandeau` reste toujours visible au-dessus
  de l'application.
- **Ergonomie Android et clavier AZERTY** : Plasma Mobile 6 est réglé par défaut
  en navigation par gestes (`navigationPanelEnabled=false`, option 3 boutons
  conservée), dock fixe bas (Téléphone, Messages, Navigateur, Sceau Codebyr) et
  clavier virtuel Maliit français AZERTY (`95_codebyr_mobile_keyboard.gschema.override`).

## Codebyr OS Mobile — parité UX complète et traductions unifiées

- **Applications tactiles natives (QML/Kirigami + cœur Python testable)** :
  le Sceau complet (`codebyr-mobile-sceau`), le multitâche en cartes colorées
  (`codebyr-mobile-multitache`), le gestionnaire de partage/provenance/OTG
  (`codebyr-mobile-partage`), *Configuration Codebyr* (`codebyr-mobile-config`),
  *Assistant de sécurité* 100 % local (`codebyr-mobile-assistant`), le Mode
  invité (`codebyr-mobile-invite` + service de nettoyage) et le Tour de
  bienvenue (`codebyr-mobile-bienvenue`) réutilisent directement les modules
  partagés du cœur (`registre`, `comptes`, `banques`, `sauvegarde`, `supports`,
  `provenance`, `autotest`, `bac_a_sable`, `plateforme`).
- **Remplacement des extensions Nautilus par le menu de partage et KIO** :
  sur Plasma Mobile, `io.codebyr.MobileJetable.desktop` (cible de partage liens
  et documents) et `codebyr-mobile-actions.desktop` (menu de service KIO/Dolphin)
  assurent la parité de « Ouvrir en Jetable », « Ce fichier m'appartient » et de
  la confiance USB-C OTG / microSD (racines étendues à `/mnt/sdcard` et
  `/run/udisks2`).
- **Protection temporelle du presse-papiers** : `codebyr-shell-identite` vide
  le presse-papiers Wayland (`wl-copy --clear`) à chaque bascule entre deux
  Espaces, sauf présence de la soupape `~/.config/codebyr/presse-papiers-libre`.
- **Catalogue `po/` unifié** : `packaging/traductions.py` extrait également les
  textes `_()`/`n_()` de `shell/` dans le catalogue unique `po/en.po`
  sans modifier `sources()` (zéro régression sur les tests PC). Les vues QML
  reçoivent leurs libellés traduits depuis leur lanceur Python via `gettext`.

## Codebyr OS Mobile — audit matériel universel et portage Halium (`begonia`)

- **Audit matériel non destructif indépendant du SoC** : `scripts/audit-materiel.sh`
  (POSIX `sh` pur, utilisable depuis Android ADB, recovery ou Linux mobile sans
  écrire sur aucune partition) collecte les options `/proc/config.gz`, les
  périphériques GPU/Binder/modem et exécute de vraies sondes `unshare`, `bwrap`
  et `setfacl`. `scripts/analyser_audit.py` choisit automatiquement
  `mainline`, `halium-mediatek` ou `halium-snapdragon`, liste les blocages en
  échec fermé et génère le fragment `defconfig` noyau manquant.
- **Compatibilité Linux 4.14 dans `codebyr-espace-init` (`pidfd_open`)** : les
  noyaux Halium 9/10 (dont `begonia`, MT6785 Linux 4.14) ne disposent pas de
  l'appel système `pidfd_open` (introduit en Linux 5.3). `codebyr-espace-init`
  conserve `os.pidfd_open` sur les noyaux récents et bascule proprement sur une
  boucle `select` + `proc.poll()` uniquement sur `OSError(ENOSYS)`, sans affaiblir
  ni `--die-with-parent` ni l'arrêt de l'Espace à la déconnexion du lanceur.
- **Verrouillage udev des nœuds Mali/ION (`0660 root:1003`)** : les noyaux
  Android/Halium exposent souvent `/dev/mali0` et `/dev/ion` en `0666` (ouvert à
  tout UID). Le paquet `codebyr-backend-halium-mediatek` installe
  `99-codebyr-mali.rules` et `sysusers.d` (`aid_graphics=1003`, `aid_inet=3003`)
  afin que seuls l'hôte et les Espaces explicitement autorisés (`gpu: true`)
  puissent ouvrir le GPU ; Banque, Coffre et Jetable sont bloqués par le noyau
  même hors bac à sable.
- **Validation chroot avant tout flash (`begonia`)** : `devices/begonia/tester-chroot-trixie.sh`
  éprouve le userland Debian `trixie` `arm64` (`isolation`, `verifier-isolation`,
  blocage `BINDER_WRITE_READ` sous `halium-sans-gpu`) dans un chroot non
  destructif sur `/data/codebyr-chroot` avant d'exécuter `installer-halium.sh`
  (mode simulation `--dry-run` par défaut, contrôle `ro.product.device == begonia`
  et sauvegarde préalable de `/data/rootfs.img`).

## Codebyr OS Mobile — profils Snapdragon, build multi-cibles et arbitrages mobiles

- **Backend dédié `mainline-snapdragon` et cibles OnePlus 6/6T (`enchilada`/`fajita`)** :
  les téléphones Snapdragon *mainline* (SDM845 et suivants) partagent le même
  modèle de sécurité strict que `mainline` (`/dev/dri/renderD*`, zéro Binder,
  `seccomp` `mainline`, zéro GID Android), tout en nécessitant les services
  Qualcomm (`rmtfs`, `tqftpserv`, `pd-mapper`, `qrtr-ns`, `ModemManager`,
  `alsa-ucm-conf`, `unl0kr`). Isoler ces paquets dans `backends/mainline-snapdragon/`
  permet à `oneplus-enchilada` et `oneplus-fajita` de partager toute la pile
  SDM845 sans duplication ni contamination du cœur ni de `mainline` générique.
- **Complétion symétrique de `halium-snapdragon`** : `udev-99-codebyr-adreno.rules`
  verrouille `/dev/kgsl-3d[0-9]*`, `/dev/ion` et `dma_heap` en `0660 root:1003`
  à l'identique du verrouillage Mali sur MediaTek ; `devices/snapdragon-halium-modele/`
  fournit un gabarit prêt à copier et compiler (statut explicite
  `structure-et-compilable` jusqu'à exécution de `verifier-isolation` sur matériel).
- **Recette de build multi-cibles reproductible (`scripts/build-all.sh`)** :
  assemble en un seul lot plusieurs cibles (`qemu-arm64`, `begonia`,
  `oneplus-enchilada`, `oneplus-fajita`) sous un unique `SOURCE_DATE_EPOCH`,
  avec un manifeste `SHA256SUMS` trié en `LC_ALL=C`, `BUILD_INFO.json` et une
  signature détachée GPG optionnelle (`CODEBYR_GPG_KEY`), ainsi qu'un guide de
  portage pas à pas dans `docs/porter-un-appareil.md`.
- **Arbitrages mobiles retenus** :
  1. **Téléphonie** : couche hôte minimale (ModemManager/QMI en *mainline*,
     oFono/RIL en Halium) plutôt qu'un Espace dédié afin de préserver les appels
     d'urgence en veille ; bus modem fermé aux Espaces isolés.
  2. **Audio / micro** : PipeWire partagé sur l'hôte, socket absent des Espaces
     Banque, Coffre et Jetable (coupure micro vérifiée par `verifier-isolation`
     sans perturber la voix cellulaire).
  3. **Caméra, GPS, capteurs et USB-C OTG / microSD** : zéro montage caméra ou
     capteur dans les Espaces par défaut ; tout fichier issu d'un support externe
     inconnu passe automatiquement en Jetable hors-ligne (parité v1.22.0).
  4. **Chiffrement au démarrage** : LUKS2 + `unl0kr` en initramfs sur *mainline*,
     FBE/FDE vendeur assumé sans promesse trompeuse sur Halium.
  5. **RAM et veille (*suspend-to-RAM*)** : `zram` (`zstd` 50 %) + cgroups
     `memory`/`pids`/`freezer` pour tenir 6 à 8 Go de RAM sans dégrader
     l'isolation ni la veille profonde.

## Codebyr OS Mobile — enseignements matériels réels sur Redmi Note 8 Pro (`begonia`, Linux 4.14.141)

- **`bubblewrap 0.12.0` recompilé avec `-Dassume_kernel=4.14.0`** (`packaging/build-bubblewrap-halium.sh`) :
  Debian `trixie` compile `bubblewrap 0.12.0-1~deb13u1` avec `-Dassume_kernel=5.10.0`,
  qui exige `openat2()` (Linux >= 5.6) et renvoie `ENOSYS` sur les noyaux Halium 4.14.
  Un repli sur `bubblewrap 0.8.0` (`bookworm`) désinstallait `flatpak 1.16` et
  `plasma-discover-backend-flatpak` tout en perdant les correctifs `GHSA-pxhw-h44j-8pfx`
  et `CVE-2026-41163`. Recompiler les sources officielles Debian `trixie-security`
  `0.12.0-1~deb13u1` avec l'option Meson officielle `-Dassume_kernel=4.14.0`
  (avec durcissement PIE/RELRO/BINDNOW et `safe_openat.c`) conserve l'intégralité
  des correctifs 0.12.0 et la parité Flatpak/Discover sur Linux 4.14.
- **Contournement propre du montage `/proc` sous noyau `< 5.0`** (`bac_a_sable.py`) :
  sur Linux 4.14, `bwrap --unshare-pid --proc /proc` échoue par `EBUSY` sur la
  visibilité de `/proc` depuis un espace de noms utilisateur non privilégié.
  Uniquement lorsque `uname -r < 5.0`, `bac_a_sable.py` délègue l'espace de noms
  utilisateur + PID à `unshare --user --map-current-user --pid --fork --mount-proc`
  en amont de `bwrap`, sans aucun relâchement d'isolation ni changement sur Linux `>= 5.0`.
- **Pont Wayland `phoc` hwcomposer sans collision de socket ni double `kwin_wayland`**
  (`backends/halium-*/session-halium-wayland.sh`) :
  sur Halium (sans KMS `/dev/dri/card0`), SDDM lance son écran de connexion via
  `session-halium-wayland --greeter` (`phoc` hwcomposer, compte `sddm` membre de
  `aid_graphics` et `aid_input`). La session utilisateur démarre `phoc` dans un
  sous-dossier runtime privé `$XDG_RUNTIME_DIR/codebyr-hwc`, puis exécute
  `codebyr-mobile-session` (`startplasma-wayland`) imbriqué afin qu'un unique
  `kwin_wayland` (sans `Xwayland`) publie la socket canonique `$XDG_RUNTIME_DIR/wayland-0`.
- **Amorçage réversible sans toucher au volume Ubuntu Touch** (`devices/begonia/preparer-boot-halium.py`) :
  la partition `boot` UBports 24.04 de `begonia` (Android boot v2 avec noyau, DTB
  et deux archives CPIO dont LVM `ubports`) force `_syspart=/dev/ubports/rootfs`.
  Ajouter une troisième archive CPIO minimale ne surchargeant que `scripts/halium`
  permet de démarrer `/userdata/rootfs.img` s'il est présent et de retomber
  automatiquement sur Ubuntu Touch sinon, sans altérer ni le noyau, ni le DTB, ni
  les volumes LVM existants.
- **Activation Wi-Fi MediaTek MT6785 isolée dans le profil appareil** (`devices/begonia/overlay/`) :
  le contrôleur Wi-Fi `begonia` exige l'écriture de `S` dans `/dev/wmtWifi` après
  l'initialisation NVRAM Android (`vendor.mtk.nvram.ready=1`). Cette logique reste
  strictement confinée dans `devices/begonia/overlay/` (service `codebyr-begonia-wifi.service`),
  jamais dans `core/` ni `shell/`.
- **Linker Android 10 (`q.so`) et `EGL_PLATFORM=hwcomposer` pour `phoc`**
  (`packaging/build-libhybris-halium.sh`, `backends/halium-*/session-halium-wayland.sh`) :
  au premier démarrage réel sur `begonia` (Android 10 Q, relocations `DT_ANDROID_RELR`
  `0x6fffe000`), la version `libhybris 0.0.5.53-1+droidian0+z6` (sans `q.so`) faisait
  planter (`SIGSEGV`) `waitforservice`, `setprop`, `bluebinder` et `phoc`. La version
  `0.0.5.53-1+droidian1` livre `q.so` sans aucun symbole `GLIBC > 2.38` ni `GLIBC_PRIVATE`
  (seuls les linkers historiques Android 6/7 `mm.so`/`n.so` imposaient `libc6 >> 2.42`).
  `build-libhybris-halium.sh` vérifie l'ABI par `readelf` et assemble un paquet
  `libhybris-common1` natif `glibc 2.41` (`q.so` + `o.so` de `droidian1`, `mm.so` + `n.so`
  de `z6`). De plus, `phoc` reçoit `EGL_PLATFORM=hwcomposer` / `HYBRIS_EGLPLATFORM=hwcomposer`
  en tant que compositeur parent, tandis que `EGL_PLATFORM=wayland` n'est activé que
  pour le greeter et la session imbriquée `kwin_wayland`.
