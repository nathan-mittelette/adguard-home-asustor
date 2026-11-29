#!/bin/sh
# Arrêt propre de l'application avant désinstallation ou mise à niveau,
# pour ne laisser aucun processus orphelin.
APP_DIR="${APKG_PKG_DIR:-/usr/local/AppCentral/adguardhome-native}"

if [ -x "$APP_DIR/CONTROL/start-stop.sh" ]; then
    "$APP_DIR/CONTROL/start-stop.sh" stop || true
fi

exit 0
