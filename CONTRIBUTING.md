# Contributing to Docker Mac App Maker

Thanks for your interest in contributing! Here's how to get started.

## Reporting Bugs

Open an [issue](https://github.com/patkelman/docker-mac-app-maker/issues) with:
- What you expected to happen
- What actually happened
- Your macOS version and Docker runtime (Colima, Docker Desktop, or OrbStack)

## Suggesting Features

Open an issue describing the feature and why it would be useful.

## Submitting Changes

1. Fork the repo
2. Create a branch from `main` (`git checkout -b my-change`)
3. Make your changes
4. Test by running `./setup.sh` and verifying the generated app works
5. Commit with a clear message
6. Push and open a pull request

## Testing

Before submitting, verify:
- `bash -n setup.sh` and `bash -n uninstall.sh` pass (syntax check)
- The setup wizard detects ports and container names from your compose file
- The generated `.app` launches and works on your machine

## Code Style

- Shell scripts use `set -e` and `read -rp`
- Validate user input before using it in paths or shell commands
- Support both Apple Silicon (`/opt/homebrew/bin`) and Intel (`/usr/local/bin`) paths
