# Docker Mac App Maker

Turn any Docker Compose project into a clickable macOS dock app.

No more terminal commands to start your self-hosted apps. Just click the icon in your dock to start, close the browser window to stop.

## Features

- **One-click launch** — starts the Docker runtime and container automatically
- **Auto-stop** — shuts down the container when you close the browser window (Safari, Chrome, Brave, Arc, Edge, Vivaldi, Opera)
- **Colima, Docker Desktop, and OrbStack support** — auto-starts your runtime if it's not running
- **Port conflict detection** — warns you if a port is already in use before starting
- **Custom icons** — 8 color presets + custom hex colors, 7 icon symbols
- **Portable** — works on both Apple Silicon and Intel Macs
- **Zero dependencies** — just bash, python3, and Docker (all pre-installed on macOS)

## Quick Start

```bash
git clone https://github.com/patkelman/docker-mac-app-maker.git
cd docker-mac-app-maker
chmod +x setup.sh
./setup.sh
```

The setup wizard will ask you for:
1. **App name** — what to call it (e.g. "MeTube", "Paperless")
2. **Docker Compose path** — where your `docker-compose.yml` lives
3. **Container name and port** — auto-detected from your compose file
4. **Icon style** — color and symbol
5. **Docker runtime** — Colima, Docker Desktop, or OrbStack
6. **Auto-stop** — whether to stop the container when you close the browser

Then drag the app from `/Applications` to your Dock.

## How It Works

When you click the app:
1. Checks if your Docker runtime (Colima/Docker Desktop/OrbStack) is running, starts it if not
2. Checks for port conflicts and warns you if something else is using the port
3. Starts your Docker Compose services
4. Waits for the web UI to be ready (accepts any 2xx/3xx response)
5. Opens a browser window

When you close the browser window:
1. Stops and removes the Docker containers
2. Shows a notification confirming shutdown

If the app is already running and you click it again, you get the option to open the browser or stop the app.

## Supported Browsers

Auto-stop (shut down containers when you close the tab) works with:
- Safari
- Google Chrome, Brave, Arc, Microsoft Edge, Vivaldi, Opera

For Firefox and other browsers, auto-stop is not available — use the app icon to stop the container manually.

## Icon Colors

| # | Color | Preview |
|---|-------|---------|
| 1 | Terra cotta | Warm brown/rust |
| 2 | Blue | Ocean/sky |
| 3 | Green | Forest/nature |
| 4 | Purple | Violet/grape |
| 5 | Orange | Sunset/amber |
| 6 | Teal | Cyan/turquoise |
| 7 | Dark | Charcoal/slate |
| 8 | Red | Cherry/crimson |
| 9 | Custom | Any hex color |

## Icon Symbols

| # | Symbol | Best for |
|---|--------|----------|
| 1 | Download arrow | Downloaders (MeTube, JDownloader) |
| 2 | Play button | Media apps (Jellyfin, Plex) |
| 3 | Gear | Utilities (Portainer, n8n) |
| 4 | Document | Document managers (Paperless-ngx) |
| 5 | Cloud | Cloud/sync apps (Nextcloud) |
| 6 | Database | Data apps (pgAdmin, Adminer) |
| 7 | Globe | Web apps (general purpose) |

## Uninstall

```bash
./uninstall.sh
```

## Tested With

- MeTube (YouTube downloader)
- Should work with any Docker Compose project that exposes a web UI

## Requirements

- macOS (Ventura or later recommended)
- Docker runtime: [Colima](https://github.com/abiosoft/colima), [Docker Desktop](https://www.docker.com/products/docker-desktop/), or [OrbStack](https://orbstack.dev)
- Python 3 (included with macOS)

## License

MIT
