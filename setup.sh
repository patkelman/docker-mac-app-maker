#!/bin/bash

# Docker App Maker
# Creates a macOS dock app from any Docker Compose project
# https://github.com/patrickkelly/docker-app-maker

set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

echo "============================================"
echo "  Docker App Maker - macOS Dock App Builder"
echo "============================================"
echo ""

# --- Gather inputs ---

read -p "App name (e.g. MeTube, Paperless, Immich): " APP_NAME
if [ -z "$APP_NAME" ]; then
    echo "Error: App name is required."
    exit 1
fi

# Default compose path
read -p "Path to docker-compose.yml: " COMPOSE_PATH
COMPOSE_PATH="${COMPOSE_PATH/#\~/$HOME}"
if [ ! -f "$COMPOSE_PATH" ]; then
    echo "Error: File not found: $COMPOSE_PATH"
    exit 1
fi
COMPOSE_DIR="$(cd "$(dirname "$COMPOSE_PATH")" && pwd)"
COMPOSE_FILE="$(basename "$COMPOSE_PATH")"

# Detect container name from compose file
DEFAULT_CONTAINER=$(grep 'container_name:' "$COMPOSE_PATH" | head -1 | awk '{print $2}' | tr -d '"' | tr -d "'")
read -p "Container name [$DEFAULT_CONTAINER]: " CONTAINER_NAME
CONTAINER_NAME="${CONTAINER_NAME:-$DEFAULT_CONTAINER}"

# Detect port from compose file
DEFAULT_PORT=$(grep -E '^\s*-\s*"?[0-9]+:[0-9]+"?' "$COMPOSE_PATH" | head -1 | sed 's/.*"\?\([0-9]*\):[0-9]*"\?.*/\1/' | tr -d ' -"')
read -p "Host port [$DEFAULT_PORT]: " PORT
PORT="${PORT:-$DEFAULT_PORT}"

if [ -z "$PORT" ]; then
    echo "Error: Could not detect port. Please specify one."
    exit 1
fi

# Install location
DEFAULT_INSTALL="/Applications"
read -p "Install location [$DEFAULT_INSTALL]: " INSTALL_DIR
INSTALL_DIR="${INSTALL_DIR:-$DEFAULT_INSTALL}"

# Icon color
echo ""
echo "Icon background color options:"
echo "  1) Terra cotta (warm brown/rust)"
echo "  2) Blue (ocean/sky)"
echo "  3) Green (forest/nature)"
echo "  4) Purple (violet/grape)"
echo "  5) Orange (sunset/amber)"
echo "  6) Teal (cyan/turquoise)"
echo "  7) Dark (charcoal/slate)"
echo "  8) Red (cherry/crimson)"
echo "  9) Custom (enter RGB hex)"
read -p "Choose icon color [1]: " COLOR_CHOICE
COLOR_CHOICE="${COLOR_CHOICE:-1}"

# Icon symbol
echo ""
echo "Icon symbol options:"
echo "  1) Download arrow (for downloaders)"
echo "  2) Play button (for media apps)"
echo "  3) Gear (for utilities/tools)"
echo "  4) Document (for document managers)"
echo "  5) Cloud (for cloud/sync apps)"
echo "  6) Database (for data apps)"
echo "  7) Globe (for web apps)"
read -p "Choose icon symbol [1]: " SYMBOL_CHOICE
SYMBOL_CHOICE="${SYMBOL_CHOICE:-1}"

# Docker runtime
echo ""
echo "Docker runtime:"
echo "  1) Colima (auto-start if not running)"
echo "  2) Docker Desktop (assume already running)"
echo "  3) OrbStack"
read -p "Choose runtime [1]: " RUNTIME_CHOICE
RUNTIME_CHOICE="${RUNTIME_CHOICE:-1}"

# Browser monitoring
echo ""
read -p "Auto-stop container when browser window is closed? [Y/n]: " AUTO_STOP
AUTO_STOP="${AUTO_STOP:-Y}"

echo ""
echo "============================================"
echo "  Building: ${APP_NAME}.app"
echo "============================================"
echo ""

# --- Create the .app bundle ---

APP_PATH="${INSTALL_DIR}/${APP_NAME}.app"
mkdir -p "${APP_PATH}/Contents/MacOS"
mkdir -p "${APP_PATH}/Contents/Resources"

# --- Generate Info.plist ---

BUNDLE_ID="com.docker-app-maker.$(echo "$APP_NAME" | tr '[:upper:]' '[:lower:]' | tr ' ' '-')"

cat > "${APP_PATH}/Contents/Info.plist" << PLISTEOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>launcher</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>${BUNDLE_ID}</string>
    <key>CFBundleName</key>
    <string>${APP_NAME}</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleVersion</key>
    <string>1.0</string>
    <key>LSUIElement</key>
    <false/>
</dict>
</plist>
PLISTEOF

# --- Generate runtime detection block ---

case "$RUNTIME_CHOICE" in
    1)
        COLIMA_PATH="/opt/homebrew/bin/colima"
        if [ ! -x "$COLIMA_PATH" ]; then
            COLIMA_PATH="/usr/local/bin/colima"
        fi
        RUNTIME_BLOCK='
# Check if Colima is running; if not, start it
if "'"$COLIMA_PATH"'" status &>/dev/null; then
    : # Colima already running
else
    osascript -e "display notification \"Starting Colima...\" with title \"'"$APP_NAME"'\""
    "'"$COLIMA_PATH"'" start &>/dev/null
    if [ $? -ne 0 ]; then
        osascript -e "display dialog \"Failed to start Colima. Please check your installation.\" buttons {\"OK\"} default button \"OK\" with icon stop with title \"'"$APP_NAME"'\""
        exit 1
    fi
    osascript -e "display notification \"Colima is running.\" with title \"'"$APP_NAME"'\""
fi'
        ;;
    2)
        RUNTIME_BLOCK='
# Check if Docker Desktop is running
if ! "$DOCKER" info &>/dev/null; then
    osascript -e "display notification \"Starting Docker Desktop...\" with title \"'"$APP_NAME"'\""
    open -a "Docker Desktop"
    for i in $(seq 1 60); do
        if "$DOCKER" info &>/dev/null; then break; fi
        sleep 2
    done
    if ! "$DOCKER" info &>/dev/null; then
        osascript -e "display dialog \"Docker Desktop failed to start.\" buttons {\"OK\"} default button \"OK\" with icon stop with title \"'"$APP_NAME"'\""
        exit 1
    fi
fi'
        ;;
    3)
        RUNTIME_BLOCK='
# Check if OrbStack is running
if ! "$DOCKER" info &>/dev/null; then
    osascript -e "display notification \"Starting OrbStack...\" with title \"'"$APP_NAME"'\""
    open -a "OrbStack"
    for i in $(seq 1 60); do
        if "$DOCKER" info &>/dev/null; then break; fi
        sleep 2
    done
    if ! "$DOCKER" info &>/dev/null; then
        osascript -e "display dialog \"OrbStack failed to start.\" buttons {\"OK\"} default button \"OK\" with icon stop with title \"'"$APP_NAME"'\""
        exit 1
    fi
fi'
        ;;
esac

# --- Generate browser monitor block ---

if [[ "$AUTO_STOP" =~ ^[Yy] ]]; then
    # Detect default browser
    DEFAULT_BROWSER=$(defaults read com.apple.LaunchServices/com.apple.launchservices.secure LSHandlers 2>/dev/null | grep -A1 "https" | grep "LSHandlerRoleAll" | head -1 | sed 's/.*= "\(.*\)";/\1/')

    case "$DEFAULT_BROWSER" in
        com.google.chrome)
            BROWSER_APP="Google Chrome"
            ;;
        com.apple.safari)
            BROWSER_APP="Safari"
            ;;
        com.brave.browser|com.brave.Browser)
            BROWSER_APP="Brave Browser"
            ;;
        company.thebrowser.Browser)
            BROWSER_APP="Arc"
            ;;
        *)
            BROWSER_APP="Google Chrome"
            ;;
    esac

    if [ "$BROWSER_APP" = "Safari" ]; then
        MONITOR_BLOCK='
open_and_monitor_browser() {
    osascript <<'"'"'APPLESCRIPT'"'"'
        tell application "Safari"
            activate
            make new document with properties {URL:"http://localhost:'"$PORT"'"}
        end tell
APPLESCRIPT

    while true; do
        sleep 3
        HAS_WINDOW=$(osascript <<'"'"'APPLESCRIPT'"'"' 2>/dev/null
            try
                tell application "Safari"
                    if (count of windows) is 0 then return "no"
                    repeat with w in windows
                        repeat with t in tabs of w
                            if URL of t contains "localhost:'"$PORT"'" then return "yes"
                        end repeat
                    end repeat
                end tell
                return "no"
            on error
                return "no"
            end try
APPLESCRIPT
        )
        if [ "$HAS_WINDOW" != "yes" ]; then
            shutdown_app
            exit 0
        fi
    done
}'
    else
        # Chrome-based browsers (Chrome, Brave, Arc, Edge)
        MONITOR_BLOCK='
open_and_monitor_browser() {
    osascript <<'"'"'APPLESCRIPT'"'"'
        tell application "'"$BROWSER_APP"'"
            activate
            set appWindow to make new window
            set URL of active tab of appWindow to "http://localhost:'"$PORT"'"
        end tell
APPLESCRIPT

    while true; do
        sleep 3
        HAS_WINDOW=$(osascript <<'"'"'APPLESCRIPT'"'"' 2>/dev/null
            try
                tell application "'"$BROWSER_APP"'"
                    if (count of windows) is 0 then return "no"
                    repeat with w in windows
                        repeat with t in tabs of w
                            if URL of t contains "localhost:'"$PORT"'" then return "yes"
                        end repeat
                    end repeat
                end tell
                return "no"
            on error
                return "no"
            end try
APPLESCRIPT
        )
        if [ "$HAS_WINDOW" != "yes" ]; then
            shutdown_app
            exit 0
        fi
    done
}'
    fi

    OPEN_CMD="open_and_monitor_browser"
else
    MONITOR_BLOCK=""
    OPEN_CMD='open "http://localhost:'"$PORT"'"'
fi

# --- Generate the launcher script ---

cat > "${APP_PATH}/Contents/MacOS/launcher" << LAUNCHEREOF
#!/bin/bash

# ${APP_NAME} - Docker App Maker
# Auto-generated launcher script

export PATH="/opt/homebrew/bin:/opt/homebrew/sbin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin:\$PATH"

COMPOSE_DIR="${COMPOSE_DIR}"
COMPOSE_FILE="${COMPOSE_FILE}"
CONTAINER_NAME="${CONTAINER_NAME}"
PORT=${PORT}
URL="http://localhost:\${PORT}"
DOCKER="/opt/homebrew/bin/docker"

docker_compose() {
    "\$DOCKER" compose -f "\$COMPOSE_DIR/\$COMPOSE_FILE" "\$@"
}

shutdown_app() {
    docker_compose down &>/dev/null
    osascript -e 'display notification "${APP_NAME} has been stopped." with title "${APP_NAME}"'
}
${MONITOR_BLOCK}
${RUNTIME_BLOCK}

# Verify Docker is available
if ! "\$DOCKER" info &>/dev/null; then
    osascript -e 'display dialog "Docker is not available. Please check your setup." buttons {"OK"} default button "OK" with icon stop with title "${APP_NAME}"'
    exit 1
fi

# Check if container is already running
if "\$DOCKER" ps --format '{{.Names}}' 2>/dev/null | grep -q "^\${CONTAINER_NAME}\$"; then
    CHOICE=\$(osascript -e '
        display dialog "${APP_NAME} is currently running." buttons {"Open Browser", "Stop ${APP_NAME}", "Cancel"} default button "Open Browser" with title "${APP_NAME}"
    ' -e 'button returned of result' 2>/dev/null)

    case "\$CHOICE" in
        "Open Browser")
            ${OPEN_CMD}
            ;;
        "Stop ${APP_NAME}")
            shutdown_app
            ;;
    esac
else
    osascript -e 'display notification "Starting ${APP_NAME}..." with title "${APP_NAME}"'

    docker_compose up -d 2>/dev/null

    if [ \$? -ne 0 ]; then
        osascript -e 'display dialog "Failed to start ${APP_NAME}. Check Docker and try again." buttons {"OK"} default button "OK" with icon stop with title "${APP_NAME}"'
        exit 1
    fi

    for i in \$(seq 1 30); do
        if curl -s -o /dev/null -w "%{http_code}" "\$URL" 2>/dev/null | grep -q "200"; then
            break
        fi
        sleep 1
    done

    osascript -e 'display notification "${APP_NAME} is ready!" with title "${APP_NAME}"'
    ${OPEN_CMD}
fi
LAUNCHEREOF

chmod +x "${APP_PATH}/Contents/MacOS/launcher"

echo "  [OK] Launcher script created"

# --- Generate the icon ---

python3 "${SCRIPT_DIR}/generate_icon.py" "$COLOR_CHOICE" "$SYMBOL_CHOICE" "${APP_PATH}/Contents/Resources/AppIcon.icns"

echo "  [OK] App icon created"

# --- Register with macOS ---

touch "${APP_PATH}"
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "${APP_PATH}" 2>/dev/null

echo "  [OK] Registered with macOS"
echo ""
echo "============================================"
echo "  ${APP_NAME}.app installed to ${INSTALL_DIR}"
echo "============================================"
echo ""
echo "  Drag it from ${INSTALL_DIR} to your Dock."
echo "  Click to start, close the browser to stop."
echo ""
