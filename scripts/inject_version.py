#!/usr/bin/env python3
"""Injecte les versions dans l'arborescence apkg (copie de travail ou checkout CI).

Usage : inject_version.py <version-upstream> <version-package> <apkg-dir>
  ex  : inject_version.py 0.107.79 0.107.79.r1 apkg

- apkg/CONTROL/config.json  : general.version <- version-package (ex: 0.107.79.r1)
- apkg/CONTROL/changelog.txt: réécrit avec les deux versions découplées
"""
import json
import sys
from pathlib import Path


def main():
    if len(sys.argv) != 4:
        sys.exit(__doc__)
    upstream, pkg, apkg_dir = sys.argv[1], sys.argv[2], Path(sys.argv[3])

    config = apkg_dir / "CONTROL" / "config.json"
    data = json.loads(config.read_text(encoding="utf-8"))
    data["general"]["version"] = pkg
    config.write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    changelog = apkg_dir / "CONTROL" / "changelog.txt"
    changelog.write_text(
        f"Version: {pkg}\n"
        "\n"
        f"- AdGuard Home v{upstream} (binaire officiel upstream, sha256 vérifié contre checksums.txt)\n"
        f"- Changelog upstream : https://github.com/AdguardTeam/AdGuardHome/releases/tag/v{upstream}\n",
        encoding="utf-8",
    )
    print(f"config.json -> version={pkg}, changelog.txt -> AdGuard Home v{upstream}")


if __name__ == "__main__":
    main()
