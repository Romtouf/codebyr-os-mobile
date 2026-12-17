# Empaquetage Debian `arm64` — Codebyr OS Mobile

`packaging/build-mobile-deb.sh` assemble les paquets `.deb` (`arm64`) reproductibles dans `packaging/dist/` :

- `codebyr-mobile-core_<version>_arm64.deb` — moteur d'Espaces, Blindage `seccomp` `aarch64`, comptes Unix dédiés, bouclier anti-hameçonnage, filtre réseau et traductions `.mo` ;
- `codebyr-mobile-shell_<version>_arm64.deb` — shell Plasma Mobile façon Android, KWin anti-usurpation UID, Sceau, Multitâche, Configuration, Assistant local, Tour de bienvenue, Mode invité ;
- `codebyr-backend-mainline_<version>_arm64.deb` — Linux *mainline* générique (QEMU, Panfrost…) ;
- `codebyr-backend-mainline-snapdragon_<version>_arm64.deb` — Linux *mainline* Snapdragon (Mesa Freedreno, ModemManager/QMI, QRTR) ;
- `codebyr-backend-halium-mediatek_<version>_arm64.deb` — Halium MediaTek (Mali `udev 0660`, Binder, oFono/RIL) ;
- `codebyr-backend-halium-snapdragon_<version>_arm64.deb` — Halium Snapdragon (Adreno `udev 0660`, Binder, oFono/RIL).

## Construire les paquets

```bash
SOURCE_DATE_EPOCH=1760000000 bash packaging/build-mobile-deb.sh
```

## Mettre à jour les traductions (`po/en.po`)

```bash
python3 packaging/traductions.py extraire
```
