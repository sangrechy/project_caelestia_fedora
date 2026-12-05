#!/usr/bin/env bash
set -euo pipefail

# Project Caelestia Fedora — Uninstaller
# Removes installed Hyprland/Quickshell/Caelestia packages & COPRs,
# and restores the previous ~/.config backup if one was created by install.sh.
# Leaves GNOME & GDM completely untouched.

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

read -r -p "Remove Hyprland, Quickshell, Caelestia Shell, and their 6 COPR repos? [y/N] " reply
if [[ ! "${reply}" =~ ^[Yy]$ ]]; then
    info "Aborted."
    exit 0
fi

# 1. Remove packages
info "Removing Hyprland, Quickshell, and Caelestia Shell packages..."
sudo dnf remove -y "${PACKAGES[@]}" || warn "Some packages were already removed."

# 2. Remove COPR repositories
info "Removing COPR repositories..."
for repo in "${COPRS[@]}"; do
    sudo dnf copr remove -y "${repo}" || warn "COPR ${repo} was already removed."
done

# 3. Restore backup if recorded by install.sh
BACKUP_RECORD="${HOME}/.config/.caelestia-fedora-last-backup"
if [[ -f "${BACKUP_RECORD}" ]]; then
    LAST_BACKUP="$(cat "${BACKUP_RECORD}")"
    if [[ -d "${LAST_BACKUP}" ]]; then
        info "Restoring previous config backup from: ${LAST_BACKUP}"
        [[ -d "${LAST_BACKUP}/hypr" ]] && rm -rf "${HOME}/.config/hypr" && cp -a "${LAST_BACKUP}/hypr" "${HOME}/.config/"
        [[ -d "${LAST_BACKUP}/caelestia" ]] && rm -rf "${HOME}/.config/caelestia" && cp -a "${LAST_BACKUP}/caelestia" "${HOME}/.config/"
        [[ -e "${LAST_BACKUP}/.face" ]] && cp -a "${LAST_BACKUP}/.face" "${HOME}/.face"
        rm -f "${BACKUP_RECORD}"
    fi
else
    read -r -p "Remove ~/.config/hypr and ~/.config/caelestia? [y/N] " clean_cfg
    if [[ "${clean_cfg}" =~ ^[Yy]$ ]]; then
        rm -rf "${HOME}/.config/hypr" "${HOME}/.config/caelestia"
        info "Removed ~/.config/hypr and ~/.config/caelestia."
    fi
fi

info "Uninstall complete! Your GNOME desktop and GDM login manager remain intact."
