#!/usr/bin/env bash
set -euo pipefail

# Automatic lid-close / lid-open display switcher for Hyprland (Lua 0.57+)
ACTION="${1:-}"
MONITORS_LUA="${HOME}/.config/hypr/monitors.lua"

# Parse monitors and pick highest refresh rate at native (highest) resolution
INFO="$(hyprctl monitors all -j | python3 -c '
import sys, json, re
data = json.load(sys.stdin)
internal = ext = None
def best_mode(m):
    modes = m.get("availableModes") or []
    best = None
    for s in modes:
        match = re.match(r"^(\d+)x(\d+)@([0-9.]+)Hz$", s)
        if not match:
            continue
        w, h, hz = int(match.group(1)), int(match.group(2)), float(match.group(3))
        key = (w * h, hz)
        if best is None or key > best[0]:
            best = (key, f"{w}x{h}@{hz:.2f}")
    return best[1] if best else "preferred"

for m in data:
    name = m.get("name", "")
    if name.startswith("eDP"):
        if not internal:
            internal = (name, best_mode(m))
    elif name and not ext:
        ext = (name, best_mode(m))

if internal and ext:
    print(f"{internal[0]}|{internal[1]}|{ext[0]}|{ext[1]}")
')"

[[ -z "${INFO}" ]] && exit 0
IFS='|' read -r INTERNAL INT_MODE EXTERNAL EXT_MODE <<< "${INFO}"

if [[ "${ACTION}" == "close" ]]; then
    cat > "${MONITORS_LUA}" <<EOF
-- Managed display layout (lid closed -> external only)
hl.monitor({
    output   = "${EXTERNAL}",
    mode     = "${EXT_MODE}",
    position = "auto",
    scale    = 1,
})
hl.monitor({
    output   = "${INTERNAL}",
    disabled = true,
})
EOF
    hyprctl reload >/dev/null 2>&1 || true
elif [[ "${ACTION}" == "open" ]]; then
    cat > "${MONITORS_LUA}" <<EOF
-- Managed display layout (lid opened -> extend)
hl.monitor({
    output   = "${INTERNAL}",
    mode     = "${INT_MODE}",
    position = "0x0",
    scale    = "auto",
})
hl.monitor({
    output   = "${EXTERNAL}",
    mode     = "${EXT_MODE}",
    position = "auto",
    scale    = 1,
})
EOF
    hyprctl reload >/dev/null 2>&1 || true
fi
