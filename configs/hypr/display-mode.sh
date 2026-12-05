#!/usr/bin/env bash
set -euo pipefail

# Windows/GNOME-style Display Mode Switcher for Hyprland (Lua 0.57+ & classic)

MONITORS="$(hyprctl monitors all | awk '/^Monitor /{print $2}')"
INTERNAL="$(printf '%s\n' "${MONITORS}" | grep -E '^eDP' | head -n1 || true)"
EXTERNAL="$(printf '%s\n' "${MONITORS}" | grep -vE '^eDP' | head -n1 || true)"

if [[ -z "${INTERNAL}" || -z "${EXTERNAL}" ]]; then
    notify-send "Display Mode" "Need both an internal and external monitor connected." 2>/dev/null || true
    exit 0
fi

CHOICE="$(printf '%s\n' \
    "Second Screen Only (${EXTERNAL})" \
    "Laptop Screen Only (${INTERNAL})" \
    "Extend (Both Screens)" \
    "Duplicate (Mirror)" \
    | fuzzel --dmenu --prompt="Display Mode > " --lines=4 --width=36)"

[[ -z "${CHOICE}" ]] && exit 0

case "${CHOICE}" in
    "Second Screen Only"*)
        hyprctl eval "hl.monitor({ output = \"${EXTERNAL}\", mode = \"highrr\", position = \"auto\", scale = 1, disabled = false, mirror = \"\" }); hl.monitor({ output = \"${INTERNAL}\", disabled = true })"
        ;;
    "Laptop Screen Only"*)
        hyprctl eval "hl.monitor({ output = \"${INTERNAL}\", mode = \"preferred\", position = \"auto\", scale = \"auto\", disabled = false, mirror = \"\" }); hl.monitor({ output = \"${EXTERNAL}\", disabled = true })"
        ;;
    "Extend (Both Screens)")
        hyprctl eval "hl.monitor({ output = \"${INTERNAL}\", mode = \"preferred\", position = \"0x0\", scale = \"auto\", disabled = false, mirror = \"\" }); hl.monitor({ output = \"${EXTERNAL}\", mode = \"highrr\", position = \"auto\", scale = 1, disabled = false, mirror = \"\" })"
        ;;
    "Duplicate (Mirror)")
        hyprctl eval "hl.monitor({ output = \"${EXTERNAL}\", mode = \"preferred\", position = \"auto\", scale = 1, disabled = false, mirror = \"\" }); hl.monitor({ output = \"${INTERNAL}\", mode = \"preferred\", position = \"auto\", scale = 1, disabled = false, mirror = \"${EXTERNAL}\" })"
        ;;
esac
