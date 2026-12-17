# Porter Codebyr OS Mobile sur un nouvel appareil (MediaTek ou Snapdragon)

Codebyr OS Mobile sépare strictement **trois couches** afin d'éviter toute dépendance matérielle en dur dans le cœur :

1. **Cœur générique `arm64`** (`core/usr/share/codebyr/`, `core/`, `shell/`) — identique pour tous les smartphones. Aucun nom de SoC, de pilote GPU ou d'appareil n'y est toléré.
2. **Backend matériel** (`backends/<backend>/`) — définit la famille noyau/GPU/modem/seccomp :
   - `mainline` : Linux *mainline* générique (QEMU `virtio-gpu`, MediaTek Panfrost/Panthor, etc., `/dev/dri/renderD*`, ModemManager).
   - `mainline-snapdragon` : Linux *mainline* Qualcomm (Mesa Freedreno/Turnip, ModemManager + QMI/QRTR : `rmtfs`, `tqftpserv`, `pd-mapper`, `unl0kr` LUKS2).
   - `halium-mediatek` : noyau Android/Halium MediaTek (`/dev/mali*`, `/dev/ion`, Binder, `udev` `0660 root:1003`, oFono/RIL, `seccomp` `halium-sans-gpu` / `halium-gpu`).
   - `halium-snapdragon` : noyau Android/Halium Qualcomm (`/dev/kgsl-3d0`, `/dev/ion`, Binder, `udev` `0660 root:1003`, oFono/RIL, `seccomp` `halium-sans-gpu` / `halium-gpu`).
3. **Profil appareil** (`devices/<codename>/`) — décrit le modèle précis (écran, RAM, DTB ou fragment `defconfig`, paquets complémentaires, script de fabrication `boot.img` ou `rootfs.img`).

---

## Étape 1 — Audit matériel non destructif (obligatoire avant tout code)

Exécutez le script universel [audit-materiel.sh](../scripts/audit-materiel.sh) sur le téléphone cible (via ADB, recovery TWRP, ou SSH depuis un Linux mobile déjà installé). Il n'écrit sur aucune partition :

```bash
adb push scripts/audit-materiel.sh /tmp/audit-materiel.sh
adb shell sh /tmp/audit-materiel.sh --sortie /tmp/audit-appareil.env
adb pull /tmp/audit-appareil.env .
python3 scripts/analyser_audit.py audit-appareil.env
```

`analyser_audit.py` :
- détecte automatiquement le backend recommandé (`mainline`, `mainline-snapdragon`, `halium-mediatek` ou `halium-snapdragon`) ;
- applique la règle **aucun repli sans isolation** (*fail-closed*) : si une option obligatoire (`CONFIG_USER_NS`, `CONFIG_SECCOMP_FILTER`, `CONFIG_TMPFS_POSIX_ACL`, `CONFIG_EXT4_FS_POSIX_ACL`, `CONFIG_NF_TABLES`, `CONFIG_CGROUP_PIDS`, etc.) ou une sonde réelle (`unshare`, `bwrap`, `setfacl`) échoue, il renvoie le code `1` et produit le fragment `defconfig` manquant ;
- liste honnêtement les limites assumées (ex. noyau < 6.12 sans Landlock ABI 6, noyau < 5.3 sans `pidfd_open`, `CONFIG_ANDROID_PARANOID_NETWORK=y`, AppArmor inactif).

---

## Étape 2 — Créer le profil appareil `devices/<codename>/`

Prenez modèle sur la cible la plus proche :

| Type de téléphone | Modèle de départ à copier | Backend |
| :--- | :--- | :--- |
| Snapdragon *mainline* (SDM845, SM8250, SC7180…) | `devices/oneplus-enchilada/` | `mainline-snapdragon` |
| MediaTek Halium (Helio, Dimensity sous Halium) | `devices/begonia/` | `halium-mediatek` |
| Snapdragon Halium (Adreno `/dev/kgsl-3d0`) | `devices/snapdragon-halium-modele/` | `halium-snapdragon` |
| MediaTek *mainline* (Panfrost/Panthor) ou autre *mainline* | `devices/qemu-arm64/` | `mainline` |

Fichiers minimaux à fournir dans `devices/<codename>/` :

1. **`device.json`** :
   - `"schema": 1`, `"codename": "<codename>"`, `"architecture": "arm64"`, `"backend": "<backend>"`.
   - `"statut": "structure-et-compilable"` tant que l'appareil physique n'a pas passé `verifier-isolation`.
   - Section `"ecran"` (`largeur`, `hauteur`, `echelle`), `"materiel"` (RAM, GPU, modem), `"noyau"` (DTB et `cmdline` en *mainline*, ou chemin vers le fragment `defconfig` en Halium).
2. **`packages.list`** : uniquement les paquets propres à cet appareil (ex. `linux-image-arm64`, `qbootctl`, `abootimg`, `e2fsprogs`). Ne dupliquez pas `core/packages.list` ni `backends/<backend>/packages.list`.
3. **Pour Halium (`kernel/codebyr-<codename>.fragment`)** : fragment `defconfig` contenant les 16 options obligatoires du Blindage (reprendre celui de `begonia` ou `snapdragon-halium-modele`), à fusionner avec l'arbre noyau Halium :
   ```bash
   ARCH=arm64 scripts/kconfig/merge_config.sh -m arch/arm64/configs/<codename>_defconfig \
       devices/<codename>/kernel/codebyr-<codename>.fragment
   make ARCH=arm64 olddefconfig
   ```
4. **Ne jamais ajouter de périphérique hors liste blanche** : `plateforme.py` refuse tout chemin hors `/dev/dri*`, `/dev/mali*`, `/dev/kgsl-3d*`, `/dev/ion`, `/dev/dma_heap*` et `/dev/*binder*`, ainsi que le GID `0`. Aucune caméra, aucun disque ni aucun périphérique audio brut ne doit jamais apparaître dans un profil backend.

---

## Étape 3 — Assembler le rootfs Debian `trixie` `arm64` reproductible

Sur une machine Linux équipée de `mmdebstrap`, `qemu-user-static`, `dpkg-dev` et `e2fsprogs` :

```bash
# Cible unique
./scripts/build-rootfs.sh --device <codename>

# Ou lot multi-cibles reproductible avec signature GPG optionnelle
SOURCE_DATE_EPOCH=1760000000 ./scripts/build-all.sh --targets qemu-arm64,<codename>
```

Pour un appareil Halium disposant d'un dépôt APT `libhybris`/oFono, ajoutez `--halium-repo <URL>`. Sans `--halium-repo`, `build-rootfs.sh` produit un rootfs Debian `trixie` `arm64` pur directement testable en chroot.

---

## Étape 4 — Valider le userland en chroot AVANT tout flash

Pour tout appareil Halium (ou déjà sous Linux), éprouvez d'abord l'archive dans un chroot non destructif :

```bash
adb push build/mobile/<codename>/codebyr-mobile-<codename>-*-arm64-rootfs.tar /data/
adb push devices/begonia/tester-chroot-trixie.sh /tmp/
adb shell su -c 'sh /tmp/tester-chroot-trixie.sh --tar /data/codebyr-mobile-<codename>-*-arm64-rootfs.tar'
```

Sur une cible *mainline* à amorçage `fastboot`, testez d'abord en RAM sans écraser la partition `boot` :

```bash
./devices/<codename>/build-bootimg.sh --dir build/mobile/<codename>
fastboot boot build/mobile/<codename>/codebyr-mobile-<codename>-boot.img
```

---

## Étape 5 — Épreuves obligatoires et promotion du statut

Un profil ne passe à `"statut": "verifie-materiel"` dans `device.json` qu'après exécution réelle sur le téléphone physique et consignation des résultats dans `SECURITY.md` :

1. `codebyr-space isolation` — chaque primitive active ou absente reflète honnêtement la réalité du noyau.
2. `codebyr-space verifier-isolation` — code retour `0` : aucune fuite de fichiers entre Espaces, aucune fuite GPU (`/dev/dri`, `/dev/mali*`, `/dev/kgsl-3d0`, `/dev/ion`) ni Binder sur Banque, Coffre et Jetable, blocage `seccomp` `aarch64` vérifié, coupure micro vérifiée.
3. `codebyr-verifier` — poste durci conforme (pare-feu `nftables`, compte `invite` sans privilège réseau, dossiers `0700`).
4. **Anti-usurpation graphique** : une application lancée dans un Espace isolé ne peut pas recouvrir la barre haute couleur (plein écran refusé par KWin) et son badge dépend uniquement de son UID noyau.
5. **Contrôles matériels** : appels/SMS/data, coupure micro Banque/Coffre/Jetable sans casser les appels hôtes, déverrouillage tactile, mise en veille *suspend-to-RAM* et réveil avec au moins deux Espaces ouverts.
6. **Tests automatisés verts** :
   ```bash
   python3 -B -m unittest discover -s tests -p "test_mobile_*.py" -v
   ```
   Toute limite noyau restante (absence de Landlock ABI 6, absence d'AppArmor, absence de LUKS2 géré par Debian sous `halium-boot`, surface Binder des Espaces GPU) **doit** être documentée explicitement dans `SECURITY.md`.
