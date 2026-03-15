#!/bin/bash

# Docker App Maker - Uninstaller
# Removes a previously created dock app

set -e

echo "=============================="
echo "  Docker App Maker - Uninstall"
echo "=============================="
echo ""

read -rp "App name to remove: " APP_NAME
if [ -z "$APP_NAME" ]; then
    echo "Error: App name is required."
    exit 1
fi
if ! [[ "$APP_NAME" =~ ^[a-zA-Z0-9][a-zA-Z0-9\ _-]*$ ]]; then
    echo "Error: Invalid app name. Must start with a letter or number and contain"
    echo "       only letters, numbers, spaces, hyphens, and underscores."
    exit 1
fi

DEFAULT_INSTALL="/Applications"
read -rp "Install location [$DEFAULT_INSTALL]: " INSTALL_DIR
INSTALL_DIR="${INSTALL_DIR:-$DEFAULT_INSTALL}"

APP_PATH="${INSTALL_DIR}/${APP_NAME}.app"

# Safety check: path must end in .app
case "$APP_PATH" in
    *.app) ;;
    *)
        echo "Error: Invalid app path."
        exit 1
        ;;
esac

if [ ! -d "$APP_PATH" ]; then
    echo "Error: ${APP_PATH} not found."
    exit 1
fi

echo ""
read -rp "Remove ${APP_PATH}? [y/N]: " CONFIRM
if [[ "$CONFIRM" =~ ^[Yy] ]]; then
    rm -rf "$APP_PATH"
    echo "  [OK] ${APP_NAME}.app removed."
    echo ""
    echo "  Note: If the app was in your Dock, right-click it"
    echo "  and choose 'Options > Remove from Dock'."
else
    echo "  Cancelled."
fi
