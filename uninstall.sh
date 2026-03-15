#!/bin/bash

# Docker App Maker - Uninstaller
# Removes a previously created dock app

echo "=============================="
echo "  Docker App Maker - Uninstall"
echo "=============================="
echo ""

read -p "App name to remove: " APP_NAME
if [ -z "$APP_NAME" ]; then
    echo "Error: App name is required."
    exit 1
fi

DEFAULT_INSTALL="/Applications"
read -p "Install location [$DEFAULT_INSTALL]: " INSTALL_DIR
INSTALL_DIR="${INSTALL_DIR:-$DEFAULT_INSTALL}"

APP_PATH="${INSTALL_DIR}/${APP_NAME}.app"

if [ ! -d "$APP_PATH" ]; then
    echo "Error: ${APP_PATH} not found."
    exit 1
fi

echo ""
read -p "Remove ${APP_PATH}? [y/N]: " CONFIRM
if [[ "$CONFIRM" =~ ^[Yy] ]]; then
    rm -rf "$APP_PATH"
    echo "  [OK] ${APP_NAME}.app removed."
    echo ""
    echo "  Note: If the app was in your Dock, right-click it"
    echo "  and choose 'Options > Remove from Dock'."
else
    echo "  Cancelled."
fi
