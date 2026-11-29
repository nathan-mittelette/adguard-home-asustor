#!/usr/bin/env python3
"""Package un répertoire apkg/ au format APKG 2.0 (.apk), sans dépendance externe.

Format (guide officiel App Central Developer Guide 5.1.0, section 3.3) :
  .apk = archive ZIP contenant :
    - apkg-version     : texte "2.0"
    - control.tar.gz   : contenu de CONTROL/ (archive créée depuis CONTROL/, entrées "./...")
    - data.tar.gz      : tout le reste de apkg/ hormis CONTROL (archive créée depuis apkg/)
  Nom du fichier : <package>_<version>_<architecture>.apk

Conventions de modes reprises de l'outil officiel apkg-tools (create) :
  CONTROL/ : répertoire 0755, fichiers 0644, scripts *.sh 0755, propriétaire root:root.
  data     : modes conservés, propriétaire root:root.

Usage : apkg_pack.py <apkg-dir> <out-dir>
"""
import json
import os
import stat
import sys
import tarfile
import zipfile
from pathlib import Path

APKG_FORMAT_VERSION = "2.0"


def _rootify(ti):
    ti.uid = 0
    ti.gid = 0
    ti.uname = "root"
    ti.gname = "root"
    return ti


def _control_filter(ti):
    ti = _rootify(ti)
    if ti.isdir():
        ti.mode = 0o755
    elif ti.name.endswith(".sh"):
        ti.mode = 0o755
    else:
        ti.mode = 0o644
    return ti


def _data_filter(ti):
    if "CONTROL" in ti.name.split("/"):
        return None
    return _rootify(ti)


def pack(apkg_dir, out_dir):
    apkg = Path(apkg_dir).resolve()
    control = apkg / "CONTROL"
    if not (control / "config.json").is_file():
        sys.exit(f"Layout invalide : {control}/config.json introuvable")

    cfg = json.loads((control / "config.json").read_text(encoding="utf-8"))
    general = cfg["general"]
    for field in ("package", "version", "architecture"):
        if not str(general.get(field, "")).strip():
            sys.exit(f"Champ general.{field} vide dans config.json")

    out = Path(out_dir)
    out.mkdir(parents=True, exist_ok=True)
    apk_name = f"{general['package']}_{general['version']}_{general['architecture']}.apk"
    apk_path = out / apk_name

    tmp = out / ".apkg-pack-tmp"
    tmp.mkdir(exist_ok=True)
    control_tar = tmp / "control.tar.gz"
    data_tar = tmp / "data.tar.gz"

    with tarfile.open(control_tar, "w:gz") as tar:
        tar.add(str(control), arcname=".", filter=_control_filter)

    with tarfile.open(data_tar, "w:gz") as tar:
        tar.add(str(apkg), arcname=".", filter=_data_filter)

    with zipfile.ZipFile(apk_path, "w", zipfile.ZIP_DEFLATED) as z:
        z.writestr("apkg-version", APKG_FORMAT_VERSION + "\n")
        z.write(control_tar, "control.tar.gz")
        z.write(data_tar, "data.tar.gz")

    for p in (control_tar, data_tar):
        p.unlink()
    tmp.rmdir()
    return apk_path


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    apk = pack(sys.argv[1], sys.argv[2])
    print(f"APKG 2.0 généré : {apk}")
