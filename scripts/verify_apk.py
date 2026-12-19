#!/usr/bin/env python3
"""Valide un .apk APKG 2.0 sans NAS.

Vérifie :
  - structure ZIP : apkg-version ("2.0"), control.tar.gz, data.tar.gz
  - control.tar.gz : config.json (package/version/architecture/firmware), icon.png 256x256 PNG,
    description.txt, changelog.txt, scripts start-stop.sh + pre-uninstall.sh exécutables (0755),
    fichiers de données 0644
  - data.tar.gz : binaire ELF x86-64 (0755) et texte GPL amont
  - nom de fichier <package>_<version-package>_<architecture>.apk

Usage : verify_apk.py <fichier.apk> <version-package-attendue>
"""
import io
import json
import struct
import sys
import tarfile
import zipfile
from pathlib import Path

APP_ID = "adguardhome-native"
ARCH = "x86-64"

errors = []


def check(ok, message):
    print(("OK  " if ok else "FAIL") + "  " + message)
    if not ok:
        errors.append(message)


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    apk_path = Path(sys.argv[1])
    expected_pkg_version = sys.argv[2]

    check(apk_path.is_file(), f"fichier présent : {apk_path}")
    expected_name = f"{APP_ID}_{expected_pkg_version}_{ARCH}.apk"
    check(apk_path.name == expected_name, f"nom de fichier == {expected_name}")

    with zipfile.ZipFile(apk_path) as z:
        names = z.namelist()
        check(set(names) == {"apkg-version", "control.tar.gz", "data.tar.gz"},
              f"membres ZIP == apkg-version, control.tar.gz, data.tar.gz (trouvés : {sorted(names)})")
        check(z.read("apkg-version").decode().strip() == "2.0", 'apkg-version == "2.0"')
        control_bytes = z.read("control.tar.gz")
        data_bytes = z.read("data.tar.gz")

    with tarfile.open(fileobj=io.BytesIO(control_bytes), mode="r:gz") as tar:
        members = {m.name.lstrip("./"): m for m in tar.getmembers()}
        for required in ("config.json", "icon.png", "description.txt", "changelog.txt",
                         "start-stop.sh", "pre-uninstall.sh"):
            check(required in members, f"control.tar.gz contient {required}")
        cfg = json.loads(tar.extractfile(members["config.json"]).read().decode("utf-8"))
        g = cfg["general"]
        check(g.get("package") == APP_ID, f'config.json general.package == "{APP_ID}"')
        check(g.get("version") == expected_pkg_version,
              f'config.json general.version == "{expected_pkg_version}" (trouvé : {g.get("version")})')
        check(g.get("architecture") == ARCH, f'config.json general.architecture == "{ARCH}"')
        check(bool(str(g.get("firmware", "")).strip()), "config.json general.firmware renseigné")
        ports = cfg.get("register", {}).get("port", [])
        check(ports == [3000],
              f"register.port == [3000] (seul le port web est enregistré ; le 53 est réservé par ADM et ne peut pas l'être) — trouvé : {ports}")
        for script in ("start-stop.sh", "pre-uninstall.sh"):
            if script in members:
                check(members[script].mode & 0o111 == 0o111 and members[script].mode == 0o755,
                      f"{script} exécutable (mode 0755, trouvé {oct(members[script].mode)})")
        if "config.json" in members:
            check(members["config.json"].mode == 0o644,
                  f"config.json en 0644 (trouvé {oct(members['config.json'].mode)})")
        if "icon.png" in members:
            icon = tar.extractfile(members["icon.png"]).read()
            ok_png = icon[:8] == b"\x89PNG\r\n\x1a\n"
            check(ok_png, "icon.png : signature PNG valide")
            if ok_png:
                w, h = struct.unpack(">II", icon[16:24])
                check((w, h) == (256, 256), f"icon.png : dimensions 256x256 (trouvées {w}x{h})")

    with tarfile.open(fileobj=io.BytesIO(data_bytes), mode="r:gz") as tar:
        members = {m.name.lstrip("./"): m for m in tar.getmembers()}
        check("bin/AdGuardHome" in members, "data.tar.gz contient bin/AdGuardHome")
        check(not any("CONTROL" in n for n in members), "data.tar.gz ne contient pas CONTROL")
        license_member = members.get("LICENSE.AdGuardHome")
        check(license_member is not None and license_member.isfile(),
              "data.tar.gz contient le fichier LICENSE.AdGuardHome")
        if license_member is not None and license_member.isfile():
            license_text = tar.extractfile(license_member).read()
            check(b"GNU GENERAL PUBLIC LICENSE" in license_text and b"Version 3" in license_text,
                  "LICENSE.AdGuardHome contient le texte GPLv3 amont")
        if "bin/AdGuardHome" in members:
            m = members["bin/AdGuardHome"]
            check(m.mode == 0o755, f"bin/AdGuardHome mode 0755 (trouvé {oct(m.mode)})")
            blob = tar.extractfile(m).read(20)
            is_elf64_x86 = blob[:4] == b"\x7fELF" and blob[4] == 2 and struct.unpack("<H", blob[18:20])[0] == 0x3E
            check(is_elf64_x86, "bin/AdGuardHome : ELF 64-bit x86-64 exécutable")

    if errors:
        print(f"\n{len(errors)} erreur(s) — .apk invalide")
        sys.exit(1)
    print("\n.apk valide (APKG 2.0)")


if __name__ == "__main__":
    main()
