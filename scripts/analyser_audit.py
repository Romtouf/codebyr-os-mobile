#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Analyseur du rapport d'audit matériel (MediaTek ET Snapdragon).

Lit le fichier clé=valeur généré par scripts/audit-materiel.sh, identifie
automatiquement le backend recommandé (mainline, halium-mediatek,
halium-snapdragon), vérifie chaque primitive du Blindage en échec fermé et
produit le fragment de defconfig noyau manquant si nécessaire.
"""
import argparse
import json
import sys

# Options noyau obligatoires pour le Blindage et les comptes séparés.
OBLIGATOIRES = (
    "CONFIG_NAMESPACES",
    "CONFIG_USER_NS",
    "CONFIG_PID_NS",
    "CONFIG_NET_NS",
    "CONFIG_IPC_NS",
    "CONFIG_UTS_NS",
    "CONFIG_CGROUPS",
    "CONFIG_MEMCG",
    "CONFIG_CGROUP_PIDS",
    "CONFIG_CGROUP_FREEZER",
    "CONFIG_SECCOMP",
    "CONFIG_SECCOMP_FILTER",
    "CONFIG_TMPFS_POSIX_ACL",
    "CONFIG_EXT4_FS_POSIX_ACL",
    "CONFIG_EXT4_FS_XATTR",
    "CONFIG_NF_TABLES",
)

RECOMMANDEES = (
    "CONFIG_SECURITY_APPARMOR",
    "CONFIG_SECURITY_LANDLOCK",
    "CONFIG_DM_CRYPT",
    "CONFIG_CRYPTO_XTS",
    "CONFIG_ZRAM",
)


def lire_rapport(texte):
    mesures = {}
    for ligne in (texte or "").splitlines():
        ligne = ligne.strip()
        if not ligne or ligne.startswith("#") or "=" not in ligne:
            continue
        cle, valeur = ligne.split("=", 1)
        mesures[cle.strip()] = valeur.strip()
    return mesures


def detecter_backend(mesures):
    """Déduit le backend recommandé à partir des périphériques et du SoC observés."""
    dev_dri = mesures.get("DEV_DRI", "aucun")
    dev_mali = mesures.get("DEV_MALI", "aucun")
    dev_adreno = mesures.get("DEV_ADRENO", "aucun")
    dev_binder = mesures.get("DEV_BINDER", "aucun")
    signature = " ".join([
        mesures.get("COMPATIBLE", ""),
        mesures.get("CPU_HW", ""),
        mesures.get("PROP_PLATFORM", ""),
        mesures.get("MODELE", ""),
    ]).lower()

    est_qcom = any(s in signature for s in ("qcom", "qualcomm", "sdm", "sm8", "sm7", "snapdragon"))
    est_mtk = any(m in signature for m in ("mediatek", "mt67", "mt68", "mt69", "helio", "dimensity"))

    if dev_dri != "aucun" and dev_binder == "aucun":
        return "mainline-snapdragon" if est_qcom else "mainline"
    if dev_mali != "aucun" or est_mtk:
        return "halium-mediatek"
    if dev_adreno != "aucun" or est_qcom:
        return "halium-snapdragon" if dev_binder != "aucun" else "mainline-snapdragon"
    return "mainline" if dev_dri != "aucun" else "inconnu"


def version_noyau_tuple(noyau):
    morceaux = (noyau or "").split("-", 1)[0].split(".")
    try:
        return int(morceaux[0]), int(morceaux[1])
    except (ValueError, IndexError):
        return (0, 0)


def analyser(mesures):
    """Évalue l'audit en échec fermé : blocages réels, limites assumées, diff defconfig."""
    backend = detecter_backend(mesures)
    blocages = []
    limites = []
    defconfig_manquants = []

    arch = mesures.get("ARCH", "")
    if arch and arch not in ("aarch64", "arm64"):
        blocages.append("Architecture non aarch64 (%s)" % arch)

    if mesures.get("KCONFIG_SOURCE") == "oui":
        for opt in OBLIGATOIRES:
            val = mesures.get(opt, "inconnu")
            if val not in ("y", "m"):
                blocages.append("Option noyau requise absente : %s=%s" % (opt, val))
                defconfig_manquants.append("%s=y" % opt)
        for opt in RECOMMANDEES:
            val = mesures.get(opt, "inconnu")
            if val not in ("y", "m"):
                limites.append("Option recommandée absente : %s=%s" % (opt, val))
                defconfig_manquants.append("%s=y" % opt)
        if mesures.get("CONFIG_ANDROID_PARANOID_NETWORK") == "y":
            limites.append(
                "CONFIG_ANDROID_PARANOID_NETWORK=y actif : GID 3003 (aid_inet) requis "
                "par le backend Halium (ou à désactiver dans le defconfig)."
            )
    else:
        limites.append("Configuration noyau (/proc/config.gz) illisible : vérification partielle.")

    if mesures.get("USERNS_SYSCTL") == "0":
        blocages.append("kernel.unprivileged_userns_clone=0 bloque bubblewrap")
    if mesures.get("TEST_UNSHARE_USER") == "echec":
        blocages.append("unshare --user non privilégié refusé par le noyau")
    if mesures.get("TEST_UNSHARE_NET") == "echec":
        blocages.append("unshare --net refusé par le noyau (coupure réseau impossible)")
    if mesures.get("TEST_BWRAP") == "echec":
        blocages.append("bubblewrap échoue sur ce noyau")
    if mesures.get("TEST_SETFACL") == "echec":
        blocages.append("setfacl (POSIX ACL) refusé — requis par codebyr-uid")

    majeur, mineur = version_noyau_tuple(mesures.get("NOYAU", ""))
    if (majeur, mineur) != (0, 0) and (majeur, mineur) < (6, 12):
        limites.append(
            "Noyau Linux %d.%d < 6.12 : cloison Landlock ABI 6 indisponible "
            "(signalée honnêtement dans codebyr-space isolation ; session pure Wayland requise)."
            % (majeur, mineur)
        )
    if (majeur, mineur) != (0, 0) and (majeur, mineur) < (5, 3):
        limites.append(
            "Noyau Linux %d.%d < 5.3 : pidfd_open absent (repli actif dans codebyr-espace-init)."
            % (majeur, mineur)
        )
    if mesures.get("APPARMOR_ACTIF") != "Y":
        limites.append("AppArmor inactif sur ce noyau (signalé dans codebyr-space isolation).")

    return {
        "backend_recommande": backend,
        "pret_pour_blindage": len(blocages) == 0,
        "blocages": blocages,
        "limites": limites,
        "defconfig_manquants": defconfig_manquants,
    }


def main(argv=None):
    ap = argparse.ArgumentParser(description="Analyse d'un rapport audit-materiel.sh")
    ap.add_argument("fichier", help="Chemin du rapport clé=valeur produit par audit-materiel.sh")
    ap.add_argument("--json", action="store_true", help="Sortie JSON")
    args = ap.parse_args(argv)

    with open(args.fichier, encoding="utf-8", errors="replace") as f:
        mesures = lire_rapport(f.read())
    res = analyser(mesures)
    if args.json:
        print(json.dumps(res, ensure_ascii=False, indent=2))
    else:
        print("Backend recommandé : %s" % res["backend_recommande"])
        print("Blindage prêt      : %s" % ("OUI" if res["pret_pour_blindage"] else "NON (blocages noyau)"))
        if res["blocages"]:
            print("\nBlocages (échec fermé) :")
            for b in res["blocages"]:
                print("  - %s" % b)
        if res["limites"]:
            print("\nLimites assumées à documenter :")
            for lim in res["limites"]:
                print("  - %s" % lim)
        if res["defconfig_manquants"]:
            print("\nFragment defconfig recommandé :")
            for opt in res["defconfig_manquants"]:
                print("  %s" % opt)
    return 0 if res["pret_pour_blindage"] else 1


if __name__ == "__main__":
    sys.exit(main())
