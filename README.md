# Codebyr OS Mobile

**Codebyr OS Mobile** est un système d'exploitation smartphone Debian `trixie` (`arm64` / `aarch64`) basé sur la compartimentation stricte par **Espaces isolés**, dérivé de [Codebyr OS](https://os.codebyr.dev/) et publié sous licence **GPL-3.0**.

Il vise une **parité fonctionnelle complète** avec Codebyr OS Desktop (système d'Espaces, comptes Unix séparés, Blindage `bubblewrap` + `seccomp` `aarch64`, bouclier anti-hameçonnage Manifest V3, filtre réseau par liste blanche, Mode Jetable, marquage d'origine et cloche USB-C OTG/microSD, Instantanés et Espace portable, Mode invité, Assistant de sécurité 100 % local, `verifier-isolation`) dans une **ergonomie tactile native de smartphone moderne façon Android** (Plasma Mobile 6 + KWin Wayland + clavier AZERTY Maliit).

---

## Architecture autonome (3 couches indépendantes du SoC)

Aucune dépendance matérielle (MediaTek, Snapdragon, Mali, Adreno, Halium ou *mainline*) n'est codée en dur dans le cœur ni dans le shell :

- **`core/`** — cœur générique `arm64` (`codebyr-space`, `codebyr-uid`, `codebyr-espace-init`, `filtre_syscalls.py` `aarch64`, `plateforme.py`, `bac_a_sable.py`, bouclier anti-hameçonnage Firefox, `nftables`, profils AppArmor, registre `espaces.json`, `packages.list`).
- **`shell/`** — interface tactile Plasma Mobile façon Android :
  - bandeau d'Espace permanent **non recouvrable** (plein écran bloqué par KWin Wayland) dont la couleur repose uniquement sur l'UID noyau vérifié via `SO_PEERCRED` (`codebyr-shell-identite`) ;
  - Sceau tactile + état du poste intégré, multitâche en cartes colorées, tuiles rapides, menu de partage / KIO Jetable & OTG, *Configuration Codebyr*, *Assistant de sécurité* local, *Tour de bienvenue* et *Mode invité*.
- **`backends/`** — abstraction matérielle modulaire (4 paquets mutuellement exclusifs) :
  - `mainline` (Linux *mainline* générique : QEMU `virtio-gpu`, Panfrost…) ;
  - `mainline-snapdragon` (Mesa Freedreno + ModemManager/QMI + `rmtfs`/`tqftpserv`/`pd-mapper`/`qrtr` + `unl0kr` LUKS2) ;
  - `halium-mediatek` (Mali `/dev/mali*` verrouillé `0660 root:1003`, Binder, `seccomp` `halium-sans-gpu`/`halium-gpu`, oFono/RIL) ;
  - `halium-snapdragon` (Adreno `/dev/kgsl-3d0` verrouillé `0660 root:1003`, Binder, `seccomp` `halium-sans-gpu`/`halium-gpu`, oFono/RIL).
- **`devices/`** — profils d'appareils (`qemu-arm64`, `begonia`, `oneplus-enchilada`, `oneplus-fajita`, `snapdragon-halium-modele`).
- **`scripts/`** — chaîne reproductible `mmdebstrap` (`build-rootfs.sh`, `build-qemu-image.sh`, `build-all.sh`, `run-qemu.sh`, `verifier-qemu.sh`, `audit-materiel.sh`, `analyser_audit.py`).
- **`packaging/`** — construction des 6 paquets `.deb` `arm64` (`build-mobile-deb.sh`) et traductions bilingues FR/EN (`traductions.py` + `po/en.po`).

---

## Cibles et état honnête de vérification

| Cible | SoC / Pile | Backend | Statut |
| :--- | :--- | :--- | :--- |
| `qemu-arm64` | Virt ARM64 / Linux 6.12 | `mainline` | Référence émulée |
| `begonia` (Xiaomi Redmi Note 8 Pro) | MediaTek MT6785 / Halium 10 (4.14) | `halium-mediatek` | Prêt pour banc physique |
| `oneplus-enchilada` (OnePlus 6) | Snapdragon SDM845 / Linux *mainline* | `mainline-snapdragon` | Structuré et compilable |
| `oneplus-fajita` (OnePlus 6T) | Snapdragon SDM845 / Linux *mainline* | `mainline-snapdragon` | Structuré et compilable |
| `snapdragon-halium-modele` | Snapdragon Adreno / Halium 10/11 | `halium-snapdragon` | Structuré et compilable |

> Les cibles marquées **Structuré et compilable** ou **Prêt pour banc physique** ne passent au statut `verifie-materiel` qu'après exécution réussie de `codebyr-space verifier-isolation` sur le matériel physique. Voir [SECURITY.md](SECURITY.md) et [docs/porter-un-appareil.md](docs/porter-un-appareil.md).

---

## Démarrage rapide (hôte Linux avec `mmdebstrap`, `qemu-user-static`, `dpkg-dev`, `e2fsprogs`)

```bash
# 1. Lister les cibles disponibles et leurs statuts
./scripts/build-all.sh --list

# 2. Construire la référence QEMU arm64 reproductible
SOURCE_DATE_EPOCH=1760000000 ./scripts/build-all.sh --targets qemu-arm64

# 3. Démarrer le prototype tactile dans QEMU aarch64
./scripts/run-qemu.sh --dir build/release/qemu-arm64

# 4. Auditer un smartphone réel (MediaTek ou Snapdragon, strictement non destructif)
adb push scripts/audit-materiel.sh /tmp/audit-materiel.sh
adb shell sh /tmp/audit-materiel.sh --sortie /tmp/audit-appareil.env
adb pull /tmp/audit-appareil.env .
python3 scripts/analyser_audit.py audit-appareil.env

# 5. Lancer la suite de tests
python3 -B -m unittest discover -s tests -v
```

---

## Documentation

- [SECURITY.md](SECURITY.md) — modèle de sécurité, règle **aucun repli sans isolation** (*fail-closed*) et limites assumées (`mainline` vs Halium).
- [docs/porter-un-appareil.md](docs/porter-un-appareil.md) — porter Codebyr OS Mobile sur un nouvel appareil MediaTek ou Snapdragon.
- [docs/decisions.md](docs/decisions.md) — journal des choix structurants et arbitrages mobiles.
- [docs/registre.md](docs/registre.md) — format du registre des Espaces (`/etc/codebyr/espaces.json`).
- [packaging/README.md](packaging/README.md) — empaquetage `.deb` `arm64` et traductions `po/`.

## Licence

GNU General Public License v3.0 — voir [LICENSE](LICENSE).
