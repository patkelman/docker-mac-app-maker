#!/bin/bash

# Docker Mac App Maker
# Creates a macOS dock app from any Docker Compose project
# https://github.com/patkelman/docker-mac-app-maker

set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

echo "============================================"
echo "  Docker Mac App Maker"
echo "============================================"
echo ""

# --- Gather inputs ---

read -rp "App name (e.g. MeTube, Paperless, Immich): " APP_NAME
if [ -z "$APP_NAME" ]; then
    echo "Error: App name is required."
    exit 1
fi
if ! [[ "$APP_NAME" =~ ^[a-zA-Z0-9][a-zA-Z0-9\ _-]*$ ]]; then
    echo "Error: App name must start with a letter or number and contain only"
    echo "       letters, numbers, spaces, hyphens, and underscores."
    exit 1
fi
if [ ${#APP_NAME} -gt 64 ]; then
    echo "Error: App name must be 64 characters or fewer."
    exit 1
fi

# Default compose path
read -rp "Path to docker-compose.yml: " COMPOSE_PATH
COMPOSE_PATH="${COMPOSE_PATH/#\~/$HOME}"
if [ ! -f "$COMPOSE_PATH" ]; then
    echo "Error: File not found: $COMPOSE_PATH"
    exit 1
fi
COMPOSE_DIR="$(cd "$(dirname "$COMPOSE_PATH")" && pwd)"
COMPOSE_FILE="$(basename "$COMPOSE_PATH")"

# Detect container name from compose file (exclude comments, require indentation)
DEFAULT_CONTAINER=$(grep -E '^\s+container_name:\s*' "$COMPOSE_PATH" \
    | grep -v '^\s*#' \
    | head -1 \
    | sed -E "s/^[[:space:]]+container_name:[[:space:]]*//" \
    | sed -E "s/^[\"']//; s/[\"'][[:space:]]*$//" \
    | xargs)
read -rp "Container name [$DEFAULT_CONTAINER]: " CONTAINER_NAME
CONTAINER_NAME="${CONTAINER_NAME:-$DEFAULT_CONTAINER}"

# Detect port from compose file
# Try short-syntax: "HOST:CONTAINER", "IP:HOST:CONTAINER" (quoted or unquoted)
DEFAULT_PORT=$(grep -E '^\s*-\s*"?'"'"'?[0-9.:]+:[0-9]+"?'"'"'?' "$COMPOSE_PATH" \
    | head -1 \
    | sed -E "s/.*[- ]\"?'?([0-9]+\.[0-9]+\.[0-9]+\.[0-9]+:)?([0-9]+):[0-9]+\"?'?.*/\2/")

# If that failed, try long-syntax (published: NNNN)
if [ -z "$DEFAULT_PORT" ]; then
    DEFAULT_PORT=$(grep -E '^\s+published:\s*"?[0-9]+"?' "$COMPOSE_PATH" \
        | head -1 \
        | sed -E 's/^[[:space:]]*published:[[:space:]]*//' \
        | sed -E 's/^"//; s/"[[:space:]]*$//' \
        | xargs)
fi

read -rp "Host port [$DEFAULT_PORT]: " PORT
PORT="${PORT:-$DEFAULT_PORT}"

if [ -z "$PORT" ]; then
    echo "Error: Could not detect port. Please specify one."
    exit 1
fi

# Check for port conflicts during setup
PORT_PID=$(lsof -ti :"$PORT" 2>/dev/null | head -1 || true)
if [ -n "$PORT_PID" ]; then
    PORT_PROCESS=$(ps -p "$PORT_PID" -o comm= 2>/dev/null || echo "unknown")
    echo ""
    echo "  Warning: Port $PORT is currently in use by '$PORT_PROCESS' (PID $PORT_PID)."
    read -rp "  Continue anyway? [y/N]: " PORT_CONFIRM
    if ! [[ "$PORT_CONFIRM" =~ ^[Yy] ]]; then
        echo "  Aborted. Free the port or choose a different one."
        exit 1
    fi
fi

# Install location
DEFAULT_INSTALL="/Applications"
read -rp "Install location [$DEFAULT_INSTALL]: " INSTALL_DIR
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
read -rp "Choose icon color [1]: " COLOR_CHOICE
COLOR_CHOICE="${COLOR_CHOICE:-1}"

if [ "$COLOR_CHOICE" = "9" ]; then
    read -rp "Enter hex color (e.g., FF6600 or #FF6600): " HEX_COLOR
    HEX_COLOR="${HEX_COLOR/#\#/}"
    if ! [[ "$HEX_COLOR" =~ ^[0-9a-fA-F]{6}$ ]]; then
        echo "Error: Invalid hex color. Use 6-digit hex (e.g., FF6600)."
        exit 1
    fi
    COLOR_CHOICE="$HEX_COLOR"
fi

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
read -rp "Choose icon symbol [1]: " SYMBOL_CHOICE
SYMBOL_CHOICE="${SYMBOL_CHOICE:-1}"

# Docker runtime
echo ""
echo "Docker runtime:"
echo "  1) Colima (auto-start if not running)"
echo "  2) Docker Desktop (assume already running)"
echo "  3) OrbStack"
read -rp "Choose runtime [1]: " RUNTIME_CHOICE
RUNTIME_CHOICE="${RUNTIME_CHOICE:-1}"

# Browser monitoring
echo ""
read -rp "Auto-stop container when browser window is closed? [Y/n]: " AUTO_STOP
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
        # Find Colima dynamically
        COLIMA_PATH=$(command -v colima 2>/dev/null || echo "")
        if [ -z "$COLIMA_PATH" ]; then
            for p in /opt/homebrew/bin/colima /usr/local/bin/colima; do
                if [ -x "$p" ]; then COLIMA_PATH="$p"; break; fi
            done
        fi
        if [ -z "$COLIMA_PATH" ]; then
            echo "Error: Colima not found. Please install Colima or choose a different runtime."
            exit 1
        fi
        RUNTIME_BLOCK='
# Check if Colima is running; if not, start it
if "'"$COLIMA_PATH"'" status &>/dev/null; then
    : # Colima already running
else
    osascript -e "display notification \"Starting Colima...\" with title \"'"$APP_NAME"'\""
    if ! "'"$COLIMA_PATH"'" start &>/dev/null; then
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
    # Detect default browser using PyObjC (most reliable), with fallback
    DEFAULT_BROWSER=$(/usr/bin/python3 -c "
try:
    from LaunchServices import LSCopyDefaultHandlerForURLScheme
    from Foundation import NSString
    handler = LSCopyDefaultHandlerForURLScheme(NSString.stringWithString_('https'))
    print(handler if handler else '')
except Exception:
    print('')
" 2>/dev/null || echo "")

    # Fallback to LSHandlers parsing if PyObjC approach failed
    if [ -z "$DEFAULT_BROWSER" ]; then
        DEFAULT_BROWSER=$(defaults read com.apple.LaunchServices/com.apple.launchservices.secure LSHandlers 2>/dev/null | grep -A1 "https" | grep "LSHandlerRoleAll" | head -1 | sed 's/.*= "\(.*\)";/\1/' || echo "")
    fi

    BROWSER_TYPE="chromium"
    case "$DEFAULT_BROWSER" in
        com.google.chrome)
            BROWSER_APP="Google Chrome"
            ;;
        com.apple.safari)
            BROWSER_APP="Safari"
            BROWSER_TYPE="safari"
            ;;
        com.brave.browser|com.brave.Browser)
            BROWSER_APP="Brave Browser"
            ;;
        company.thebrowser.Browser)
            BROWSER_APP="Arc"
            ;;
        org.mozilla.firefox)
            BROWSER_APP="Firefox"
            BROWSER_TYPE="firefox"
            ;;
        com.microsoft.edgemac|com.microsoft.edgemac.Dev)
            BROWSER_APP="Microsoft Edge"
            ;;
        com.vivaldi.Vivaldi)
            BROWSER_APP="Vivaldi"
            ;;
        com.operasoftware.Opera)
            BROWSER_APP="Opera"
            ;;
        *)
            BROWSER_APP=""
            BROWSER_TYPE="fallback"
            ;;
    esac

    if [ "$BROWSER_TYPE" = "safari" ]; then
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
    elif [ "$BROWSER_TYPE" = "chromium" ]; then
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
    elif [ "$BROWSER_TYPE" = "firefox" ]; then
        echo "  Note: Firefox does not support tab monitoring via AppleScript."
        echo "        Auto-stop will not work. Use the app icon to stop the container."
        MONITOR_BLOCK='
open_and_monitor_browser() {
    open "http://localhost:'"$PORT"'"
    osascript -e "display notification \"Auto-stop is not supported with Firefox. Relaunch this app and choose Stop to shut down.\" with title \"'"$APP_NAME"'\""
}'
    else
        # Unknown browser — fall back to open command, no monitoring
        echo "  Note: Could not detect browser for tab monitoring."
        echo "        Auto-stop will not work. Use the app icon to stop the container."
        MONITOR_BLOCK='
open_and_monitor_browser() {
    open "http://localhost:'"$PORT"'"
    osascript -e "display notification \"Auto-stop is not available for your browser. Relaunch this app and choose Stop to shut down.\" with title \"'"$APP_NAME"'\""
}'
    fi

    OPEN_CMD="open_and_monitor_browser"
else
    MONITOR_BLOCK=""
    OPEN_CMD='open "http://localhost:'"$PORT"'"'
fi

# --- Generate the launcher script ---

cat > "${APP_PATH}/Contents/MacOS/launcher" << 'LAUNCHEREOF'
#!/bin/bash
set -e

# __APP_NAME__ - Docker App Maker
# Auto-generated launcher script

export PATH="/opt/homebrew/bin:/opt/homebrew/sbin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin:$PATH"

COMPOSE_DIR="__COMPOSE_DIR__"
COMPOSE_FILE="__COMPOSE_FILE__"
CONTAINER_NAME="__CONTAINER_NAME__"
PORT=__PORT__
URL="http://localhost:${PORT}"

# Find Docker dynamically
DOCKER=$(command -v docker 2>/dev/null || echo "")
if [ -z "$DOCKER" ]; then
    for p in /opt/homebrew/bin/docker /usr/local/bin/docker; do
        if [ -x "$p" ]; then DOCKER="$p"; break; fi
    done
fi
if [ -z "$DOCKER" ]; then
    osascript -e 'display dialog "Docker not found. Please install Docker." buttons {"OK"} default button "OK" with icon stop with title "__APP_NAME__"'
    exit 1
fi

docker_compose() {
    if "$DOCKER" compose version &>/dev/null; then
        "$DOCKER" compose -f "$COMPOSE_DIR/$COMPOSE_FILE" "$@"
    elif command -v docker-compose &>/dev/null; then
        docker-compose -f "$COMPOSE_DIR/$COMPOSE_FILE" "$@"
    else
        osascript -e 'display dialog "Neither docker compose plugin nor docker-compose found." buttons {"OK"} default button "OK" with icon stop with title "__APP_NAME__"'
        exit 1
    fi
}

shutdown_app() {
    docker_compose down &>/dev/null || true
    osascript -e 'display notification "__APP_NAME__ has been stopped." with title "__APP_NAME__"'
}
__MONITOR_BLOCK__
__RUNTIME_BLOCK__

# Verify Docker is available
if ! "$DOCKER" info &>/dev/null; then
    osascript -e 'display dialog "Docker is not available. Please check your setup." buttons {"OK"} default button "OK" with icon stop with title "__APP_NAME__"'
    exit 1
fi

# Check if container is already running
CONTAINER_STATE=$("$DOCKER" container inspect -f '{{.State.Status}}' "$CONTAINER_NAME" 2>/dev/null || echo "not_found")
if [ "$CONTAINER_STATE" = "running" ]; then
    CHOICE=$(osascript -e '
        display dialog "__APP_NAME__ is currently running." buttons {"Open Browser", "Stop __APP_NAME__", "Cancel"} default button "Open Browser" with title "__APP_NAME__"
    ' -e 'button returned of result' 2>/dev/null || echo "Cancel")

    case "$CHOICE" in
        "Open Browser")
            __OPEN_CMD__
            ;;
        "Stop __APP_NAME__")
            shutdown_app
            ;;
    esac
else
    # Check for port conflicts before starting
    PORT_PID=$(lsof -ti :"$PORT" 2>/dev/null | head -1 || true)
    if [ -n "$PORT_PID" ]; then
        PORT_PROCESS=$(ps -p "$PORT_PID" -o comm= 2>/dev/null || echo "unknown")
        CHOICE=$(osascript -e '
            display dialog "Port '"$PORT"' is already in use by '"'"'"$PORT_PROCESS"'"'"' (PID '"$PORT_PID"'). Would you like to continue anyway?" buttons {"Continue", "Cancel"} default button "Cancel" with icon caution with title "__APP_NAME__"
        ' -e 'button returned of result' 2>/dev/null || echo "Cancel")
        if [ "$CHOICE" != "Continue" ]; then
            exit 0
        fi
    fi

    osascript -e 'display notification "Starting __APP_NAME__..." with title "__APP_NAME__"'

    if ! docker_compose up -d 2>/dev/null; then
        osascript -e 'display dialog "Failed to start __APP_NAME__. Check Docker and try again." buttons {"OK"} default button "OK" with icon stop with title "__APP_NAME__"'
        exit 1
    fi

    for i in $(seq 1 30); do
        HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" "$URL" 2>/dev/null || true)
        if [[ "$HTTP_CODE" =~ ^[23][0-9][0-9]$ ]]; then
            break
        fi
        sleep 1
    done

    osascript -e 'display notification "__APP_NAME__ is ready!" with title "__APP_NAME__"'
    __OPEN_CMD__
fi
LAUNCHEREOF

# Replace placeholders in the generated launcher
sed -i '' "s|__COMPOSE_DIR__|${COMPOSE_DIR}|g" "${APP_PATH}/Contents/MacOS/launcher"
sed -i '' "s|__COMPOSE_FILE__|${COMPOSE_FILE}|g" "${APP_PATH}/Contents/MacOS/launcher"
sed -i '' "s|__CONTAINER_NAME__|${CONTAINER_NAME}|g" "${APP_PATH}/Contents/MacOS/launcher"
sed -i '' "s|__PORT__|${PORT}|g" "${APP_PATH}/Contents/MacOS/launcher"
sed -i '' "s|__APP_NAME__|${APP_NAME}|g" "${APP_PATH}/Contents/MacOS/launcher"
sed -i '' "s|__OPEN_CMD__|${OPEN_CMD}|g" "${APP_PATH}/Contents/MacOS/launcher"

# Insert monitor and runtime blocks (these contain newlines/special chars, use temp files)
MONITOR_TEMP=$(mktemp)
RUNTIME_TEMP=$(mktemp)
echo "$MONITOR_BLOCK" > "$MONITOR_TEMP"
echo "$RUNTIME_BLOCK" > "$RUNTIME_TEMP"

# Use python3 for reliable multi-line replacements
/usr/bin/python3 -c "
import sys
launcher_path = sys.argv[1]
monitor_path = sys.argv[2]
runtime_path = sys.argv[3]

with open(launcher_path, 'r') as f:
    content = f.read()
with open(monitor_path, 'r') as f:
    monitor = f.read().strip()
with open(runtime_path, 'r') as f:
    runtime = f.read().strip()

content = content.replace('__MONITOR_BLOCK__', monitor)
content = content.replace('__RUNTIME_BLOCK__', runtime)

with open(launcher_path, 'w') as f:
    f.write(content)
" "${APP_PATH}/Contents/MacOS/launcher" "$MONITOR_TEMP" "$RUNTIME_TEMP"

rm -f "$MONITOR_TEMP" "$RUNTIME_TEMP"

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
if [[ "$AUTO_STOP" =~ ^[Yy] ]] && { [ "$BROWSER_TYPE" = "safari" ] || [ "$BROWSER_TYPE" = "chromium" ]; }; then
    echo "  Click to start, close the browser to stop."
else
    echo "  Click to start. Relaunch and choose Stop to shut down."
fi
echo ""
