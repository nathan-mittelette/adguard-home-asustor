#!/usr/bin/env bash
# Build local du package APKG 2.0 « adguardhome-native » (AdGuard Home natif, ASUSTOR x86-64).
#
# Usage : ./build.sh <version-upstream>     ex : ./build.sh 0.107.79
#
# Étapes : validation semver -> vérification que le tag existe -> téléchargement de
# l'archive officielle + checksums.txt -> vérification sha256 -> extraction et contrôle
# du binaire -> injection des versions -> packaging .apk -> validation du .apk.
# Aucun secret requis. Le binaire n'est jamais committé.
set -euo pipefail
cd "$(dirname "$0")"

VERSION="${1:-}"
if [[ ! "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    echo "Usage : $0 <version semver X.Y.Z>   ex : $0 0.107.79" >&2
    exit 1
fi
PKG_VERSION="${VERSION}.r1"

UPSTREAM_REPO="AdguardTeam/AdGuardHome"
ASSET="AdGuardHome_linux_amd64.tar.gz"
BASE_URL="https://github.com/${UPSTREAM_REPO}/releases/download/v${VERSION}"

WORK=".build"
rm -rf "$WORK"
mkdir -p "$WORK" dist

echo "==> Vérification que le tag v${VERSION} et l'asset existent"
code=$(curl -s -o /dev/null -w "%{http_code}" -I -L --max-time 30 "${BASE_URL}/${ASSET}")
if [ "$code" != "200" ]; then
    echo "Tag v${VERSION} ou asset ${ASSET} introuvable (HTTP ${code})" >&2
    exit 1
fi

echo "==> Téléchargement de ${ASSET} et checksums.txt"
curl -fL --retry 3 --max-time 300 -o "$WORK/${ASSET}" "${BASE_URL}/${ASSET}"
curl -fL --retry 3 --max-time 60  -o "$WORK/checksums.txt" "${BASE_URL}/checksums.txt"

echo "==> Vérification sha256 contre checksums.txt (upstream)"
grep "  ./${ASSET}$" "$WORK/checksums.txt" > "$WORK/expected.sha256" \
    || { echo "Pas d'entrée sha256 pour ${ASSET} dans checksums.txt" >&2; exit 1; }
(cd "$WORK" && sha256sum -c expected.sha256)

echo "==> Extraction et vérification du binaire"
tar -xzf "$WORK/${ASSET}" -C "$WORK"
BIN="$WORK/AdGuardHome/AdGuardHome"
chmod 0755 "$BIN"
"$BIN" --version | head -n 1
"$BIN" --version | grep -q "v${VERSION}" || { echo "Le binaire ne rapporte pas v${VERSION}" >&2; exit 1; }

echo "==> Préparation de l'arborescence apkg (copie de travail, le dépôt reste propre)"
STAGE="$WORK/apkg"
cp -a apkg "$STAGE"
mkdir -p "$STAGE/bin"
cp "$BIN" "$STAGE/bin/AdGuardHome"
install -m 0644 "$WORK/AdGuardHome/LICENSE.txt" "$STAGE/LICENSE.AdGuardHome"

echo "==> Injection des versions (config.json, changelog.txt)"
python3 scripts/inject_version.py "$VERSION" "$PKG_VERSION" "$STAGE"

echo "==> Packaging APKG 2.0"
python3 scripts/apkg_pack.py "$STAGE" dist

APK="dist/adguardhome-native_${PKG_VERSION}_x86-64.apk"

echo "==> Validation du .apk"
python3 scripts/verify_apk.py "$APK" "$PKG_VERSION"

echo
echo "==> OK : $APK"
