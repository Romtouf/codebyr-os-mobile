#!/usr/bin/env python3
"""Codebyr OS Mobile — prépare une image boot Halium réversible pour begonia.

À partir d'une sauvegarde intacte de la partition boot UBports 24.04 (en-tête
Android boot v2 avec noyau, DTB et initramfs Halium+LVM), ce script :
  1. conserve à l'octet près le noyau Linux, le DTB, la ligne de commande et
     les deux archives CPIO existantes de l'initramfs ;
  2. ajoute une petite archive CPIO finale qui ne surcharge que scripts/halium
     pour démarrer /userdata/rootfs.img s'il existe, et retomber sinon sur le
     volume LVM /dev/$vg/rootfs (Ubuntu Touch intact) ;
  3. recalcule l'empreinte SHA-1 d'en-tête mkbootimg v2 et vérifie le résultat.

Aucun flash n'est effectué par ce script.
"""

import argparse
import gzip
import hashlib
import io
import pathlib
import struct
import sys

MAGIC = b"ANDROID!"
ANCRE_LVM = 'if [ -n "$vg" ] && [ -e "/dev/$vg/rootfs" ]; then'
REMPLACEMENT_CODEBYR = (
    'if [ -e /tmpmnt/rootfs.img ]; then\n'
    '\t\ttell_kmsg "Codebyr OS Mobile : démarrage sur /tmpmnt/rootfs.img"\n'
    '\t\t_syspart=""\n'
    '\telif [ -n "$vg" ] && [ -e "/dev/$vg/rootfs" ]; then'
)


def aligner(taille, page):
    return ((taille + page - 1) // page) * page


def analyser_entete_v2(donnees):
    if len(donnees) < 2048 or donnees[:8] != MAGIC:
        raise ValueError("Image boot invalide : signature ANDROID! absente.")
    (
        ksize, kaddr, rsize, raddr, ssize, saddr, taddr, psize, hvers, osver
    ) = struct.unpack_from("<10I", donnees, 8)
    if hvers != 2:
        raise ValueError(f"Version d'en-tête boot non prise en charge : v{hvers} (attendu v2).")
    if psize < 2048 or (psize & (psize - 1)) != 0:
        raise ValueError(f"Taille de page boot invalide : {psize}.")
    rdtbo_size, rdtbo_off, hsize, dtb_size, dtb_addr = struct.unpack_from("<IQIIQ", donnees, 1632)
    k_off = psize
    r_off = k_off + aligner(ksize, psize)
    s_off = r_off + aligner(rsize, psize)
    rdtbo_p = s_off + aligner(ssize, psize)
    dtb_off = rdtbo_p + aligner(rdtbo_size, psize)
    end_off = dtb_off + aligner(dtb_size, psize)
    if end_off > len(donnees):
        raise ValueError("Image boot tronquée par rapport aux tailles d'en-tête.")
    return {
        "ksize": ksize, "kaddr": kaddr,
        "rsize": rsize, "raddr": raddr,
        "ssize": ssize, "saddr": saddr,
        "taddr": taddr, "psize": psize,
        "hvers": hvers, "osver": osver,
        "rdtbo_size": rdtbo_size, "rdtbo_off": rdtbo_off,
        "hsize": hsize, "dtb_size": dtb_size, "dtb_addr": dtb_addr,
        "header": bytearray(donnees[:psize]),
        "kernel": donnees[k_off:k_off + ksize],
        "ramdisk": donnees[r_off:r_off + rsize],
        "second": donnees[s_off:s_off + ssize],
        "rdtbo": donnees[rdtbo_p:rdtbo_p + rdtbo_size],
        "dtb": donnees[dtb_off:dtb_off + dtb_size],
    }


def extraire_dernier_fichier_cpio(raw, cible):
    """Lit toutes les archives CPIO concaténées et renvoie la dernière version de cible."""
    i = 0
    resultat = None
    mode = 0o100755
    n = len(raw)
    while i < n:
        while i < n and raw[i] == 0:
            i += 1
        if i >= n:
            break
        if raw[i:i + 6] != b"070701":
            raise ValueError(f"En-tête CPIO newc invalide à l'offset {i}.")
        while i < n:
            if raw[i:i + 6] != b"070701":
                raise ValueError(f"Flux CPIO corrompu à l'offset {i}.")
            fmode = int(raw[i + 14:i + 22], 16)
            fsize = int(raw[i + 54:i + 62], 16)
            nsize = int(raw[i + 94:i + 102], 16)
            nom = raw[i + 110:i + 110 + nsize - 1].decode("utf-8", errors="replace")
            d_off = (i + 110 + nsize + 3) & ~3
            contenu = raw[d_off:d_off + fsize]
            i = (d_off + fsize + 3) & ~3
            if nom == "TRAILER!!!":
                break
            if nom == cible:
                resultat = contenu
                mode = fmode
    return resultat, mode


def construire_entree_cpio(nom, contenu, mode=0o100755, ino=1):
    nom_b = nom.encode("utf-8") + b"\x00"
    entete = (
        f"070701"
        f"{ino:08x}{mode:08x}{0:08x}{0:08x}{1:08x}{0:08x}"
        f"{len(contenu):08x}{0:08x}{0:08x}{0:08x}{0:08x}"
        f"{len(nom_b):08x}{0:08x}"
    ).encode("ascii")
    bloc = entete + nom_b
    bloc += b"\x00" * ((4 - (len(bloc) % 4)) % 4)
    bloc += contenu
    bloc += b"\x00" * ((4 - (len(bloc) % 4)) % 4)
    return bloc


def construire_archive_cpio_surcharge(nom, contenu, mode=0o100755):
    donnees = (
        construire_entree_cpio(nom, contenu, mode=mode, ino=777001)
        + construire_entree_cpio("TRAILER!!!", b"", mode=0, ino=0)
    )
    # Aligner sur un bloc CPIO de 512 octets.
    reste = len(donnees) % 512
    if reste:
        donnees += b"\x00" * (512 - reste)
    return donnees


def patcher_scripts_halium(texte):
    if "Codebyr OS Mobile" in texte:
        return texte
    if ANCRE_LVM not in texte:
        raise ValueError(
            "Ancre LVM introuvable dans scripts/halium : image boot incompatible."
        )
    if texte.count(ANCRE_LVM) != 1:
        raise ValueError("Plusieurs occurrences de l'ancre LVM dans scripts/halium.")
    return texte.replace(ANCRE_LVM, REMPLACEMENT_CODEBYR, 1)


def calculer_id_mkbootimg_v2(info, ramdisk_bytes):
    h = hashlib.sha1()
    h.update(info["kernel"])
    h.update(struct.pack("<I", len(info["kernel"])))
    h.update(ramdisk_bytes)
    h.update(struct.pack("<I", len(ramdisk_bytes)))
    h.update(info["second"])
    h.update(struct.pack("<I", len(info["second"])))
    if info["rdtbo_size"] > 0:
        h.update(info["rdtbo"])
        h.update(struct.pack("<I", len(info["rdtbo"])))
    if info["dtb_size"] > 0:
        h.update(info["dtb"])
        h.update(struct.pack("<I", len(info["dtb"])))
    digest = h.digest()
    return digest + b"\x00" * (32 - len(digest))


def preparer_boot(entree, sortie):
    donnees = pathlib.Path(entree).read_bytes()
    info = analyser_entete_v2(donnees)
    raw = gzip.decompress(info["ramdisk"])

    script_b, mode = extraire_dernier_fichier_cpio(raw, "scripts/halium")
    if script_b is None:
        raise ValueError("scripts/halium introuvable dans l'initramfs.")
    script_mod = patcher_scripts_halium(script_b.decode("utf-8")).encode("utf-8")

    # Aligner le flux brut existant sur 4 octets avant d'ajouter la 3e archive CPIO.
    pad = (4 - (len(raw) % 4)) % 4
    surcharge = construire_archive_cpio_surcharge("scripts/halium", script_mod, mode=mode)
    nouveau_raw = raw + (b"\x00" * pad) + surcharge

    buf = io.BytesIO()
    with gzip.GzipFile(filename="", mode="wb", fileobj=buf, compresslevel=6, mtime=0) as gz:
        gz.write(nouveau_raw)
    nouveau_ramdisk = buf.getvalue()

    psize = info["psize"]
    entete = bytearray(info["header"])
    struct.pack_into("<I", entete, 16, len(nouveau_ramdisk))
    entete[576:608] = calculer_id_mkbootimg_v2(info, nouveau_ramdisk)

    def padder(bloc):
        if not bloc:
            return b""
        manque = aligner(len(bloc), psize) - len(bloc)
        return bloc + (b"\x00" * manque)

    sortie_bytes = (
        bytes(entete)
        + padder(info["kernel"])
        + padder(nouveau_ramdisk)
        + padder(info["second"])
        + padder(info["rdtbo"])
        + padder(info["dtb"])
    )

    # Auto-vérification stricte avant d'écrire sur disque.
    verif = analyser_entete_v2(sortie_bytes)
    assert verif["kernel"] == info["kernel"], "Noyau altéré"
    assert verif["dtb"] == info["dtb"], "DTB altéré"
    verif_script, _ = extraire_dernier_fichier_cpio(
        gzip.decompress(verif["ramdisk"]), "scripts/halium"
    )
    assert verif_script == script_mod, "scripts/halium final non conforme"

    pathlib.Path(sortie).write_bytes(sortie_bytes)
    return {
        "taille_octets": len(sortie_bytes),
        "ramdisk_avant": len(info["ramdisk"]),
        "ramdisk_apres": len(nouveau_ramdisk),
        "sha256": hashlib.sha256(sortie_bytes).hexdigest(),
    }


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--entree", required=True, help="Sauvegarde boot.img UBports (v2)")
    p.add_argument("--sortie", required=True, help="Image boot Codebyr générée")
    args = p.parse_args()
    res = preparer_boot(args.entree, args.sortie)
    print(f"Image boot Codebyr générée : {args.sortie}")
    print(f"  Taille    : {res['taille_octets']} octets")
    print(f"  Ramdisk   : {res['ramdisk_avant']} -> {res['ramdisk_apres']} octets")
    print(f"  SHA-256   : {res['sha256']}")


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print(f"ERREUR : {exc}", file=sys.stderr)
        sys.exit(1)
