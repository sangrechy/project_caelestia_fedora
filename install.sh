#!/usr/bin/env bash
set -euo pipefail

# Project Caelestia Fedora — Installer
# Tested on Fedora Linux 45 (Workstation Edition)
# Keeps GNOME & GDM untouched as a login-screen fallback.

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

COPRS=(
    "sdegler/hyprland"
    "errornointernet/quickshell"
    "celestelove/caelestia"
    "celestelove/libcava"
    "celestelove/app2unit"
    "brycensranch/gpu-screen-recorder-git"
)

PACKAGES=(
    "hyprland"
    "hyprlock"
    "hypridle"
    "quickshell-git"
    "caelestia-shell"
    "caelestia-cli"
    "qtengine"
    "libcava"
    "app2unit"
    "gpu-screen-recorder-ui"
)

info()  { printf "\033[1;34m[INFO]\033[0m %s\n" "$*"; }
warn()  { printf "\033[1;33m[WARN]\033[0m %s\n" "$*"; }
error() { printf "\033[1;31m[ERROR]\033[0m %s\n" "$*" >&2; }

if [[ "${EUID}" -eq 0 ]]; then
    error "Please run this script as your normal user (not with sudo). It will prompt for sudo when needed."
    exit 1
fi

if [[ ! -f /etc/os-release ]]; then
    error "Cannot detect OS (/etc/os-release not found)."
    exit 1
fi

# shellcheck source=/dev/null
source /etc/os-release

if [[ "${ID:-}" != "fedora" ]]; then
    error "This installer is designed for Fedora Linux (detected: ${ID:-unknown})."
    exit 1
fi

if [[ "${VERSION_ID:-}" != "45" ]]; then
    warn "This setup was tested on Fedora 45 (detected: Fedora ${VERSION_ID:-unknown})."
    read -r -p "Continue anyway? [y/N] " reply
    if [[ ! "${reply}" =~ ^[Yy]$ ]]; then
        info "Aborted."
        exit 0
    fi
fi

# 1. Back up existing Hyprland / Caelestia configs if present
TIMESTAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP_DIR="${HOME}/.config/caelestia-fedora-backup-${TIMESTAMP}"
BACKED_UP=0

for item in "${HOME}/.config/hypr" "${HOME}/.config/caelestia" "${HOME}/.face"; do
    if [[ -e "${item}" ]]; then
        mkdir -p "${BACKUP_DIR}"
        cp -a "${item}" "${BACKUP_DIR}/"
        BACKED_UP=1
    fi
done

if [[ "${BACKED_UP}" -eq 1 ]]; then
    echo "${BACKUP_DIR}" > "${HOME}/.config/.caelestia-fedora-last-backup"
    info "Backed up existing configs to: ${BACKUP_DIR}"
else
    info "No existing Hyprland/Caelestia configs found; skipping backup."
fi

# 2. Enable Fedora COPR repositories
info "Enabling third-party COPR repositories..."
for repo in "${COPRS[@]}"; do
    sudo dnf copr enable -y "${repo}"
done

# 3. Install Hyprland, Quickshell, and Caelestia Shell packages
info "Installing Hyprland, Quickshell, and Caelestia Shell..."
sudo dnf install -y "${PACKAGES[@]}"

# 4. Apply Hyprland & Caelestia configurations
info "Applying configurations to ~/.config/hypr and ~/.config/caelestia..."
mkdir -p "${HOME}/.config/hypr" "${HOME}/.config/caelestia" "${HOME}/Pictures/Wallpapers"

cp -f "${SCRIPT_DIR}/configs/hypr/hyprland.lua" "${HOME}/.config/hypr/hyprland.lua"
if [[ ! -f "${HOME}/.config/hypr/monitors.lua" ]]; then
    cp "${SCRIPT_DIR}/configs/hypr/monitors.lua" "${HOME}/.config/hypr/monitors.lua"
fi
cp -f "${SCRIPT_DIR}/configs/hypr/lid-switch.sh" "${HOME}/.config/hypr/lid-switch.sh"
cp -f "${SCRIPT_DIR}/configs/hypr/display-mode.sh" "${HOME}/.config/hypr/display-mode.sh"
chmod +x "${HOME}/.config/hypr/lid-switch.sh" "${HOME}/.config/hypr/display-mode.sh"

# Apply Caelestia Shell display status icon + popout overlay (non-destructive user override)
if [[ -d /etc/xdg/quickshell/caelestia && -d "${SCRIPT_DIR}/shell-overlay" ]]; then
    mkdir -p "${HOME}/.config/quickshell"
    cp -a /etc/xdg/quickshell/caelestia "${HOME}/.config/quickshell/"
    cp -rf "${SCRIPT_DIR}/shell-overlay/." "${HOME}/.config/quickshell/caelestia/"
fi

if [[ ! -f "${HOME}/.config/caelestia/shell.json" ]]; then
    cp "${SCRIPT_DIR}/configs/caelestia/shell.json" "${HOME}/.config/caelestia/shell.json"
fi

# Copy default wallpaper if Wallpapers directory is empty
if [[ -f /etc/xdg/quickshell/caelestia/assets/wallpaper.webp && ! -f "${HOME}/Pictures/Wallpapers/caelestia-default.webp" ]]; then
    cp /etc/xdg/quickshell/caelestia/assets/wallpaper.webp "${HOME}/Pictures/Wallpapers/caelestia-default.webp"
fi

# Copy default avatar so Caelestia dashboard doesn't warn about missing ~/.face
if [[ ! -f "${HOME}/.face" && -f /etc/xdg/quickshell/caelestia/assets/dino.png ]]; then
    cp /etc/xdg/quickshell/caelestia/assets/dino.png "${HOME}/.face"
fi

info "Installation complete!"
echo ""
echo "Next steps:"
echo "  1. Log out of GNOME."
echo "  2. On the login screen (GDM), click your username -> gear icon -> select 'Hyprland'."
echo "  3. Keybinds: SUPER (tap) = Launcher | SUPER+Return = Terminal | SUPER+C or Alt+F4 = Close | SUPER+M = Exit to GDM."
echo "  4. GNOME remains untouched—select 'GNOME' at the login screen anytime to switch back."
