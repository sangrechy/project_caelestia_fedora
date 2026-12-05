# Project Caelestia Fedora

> [!WARNING]
> **Unofficial Community Setup (Tested on Fedora Linux 45):**
> Neither Hyprland, Quickshell, nor Caelestia Shell is in Fedora's official repositories. This installer relies on third-party Fedora COPR repositories. Always back up `~/.config` before installing, and use at your own risk.

A clean, beginner-safe installer and configuration for running **Hyprland (`0.57+` Lua config)** + **[`caelestia-dots/shell`](https://github.com/caelestia-dots/shell)** on **Fedora Linux 45 (Workstation Edition)** while keeping **GNOME** completely intact as an easy login-screen fallback.

---

## What It Installs

### Third-Party COPR Repositories (Fedora 45)
| COPR Repository | Packages |
| :--- | :--- |
| `sdegler/hyprland` | `hyprland`, `hyprlock`, `hypridle`, `xdg-desktop-portal-hyprland` |
| `errornointernet/quickshell` | `quickshell-git` |
| `celestelove/caelestia` | `caelestia-shell`, `caelestia-cli`, `qtengine`, `material-symbols-fonts`, `rubik-fonts`, `cascadia-code-nerd-fonts` |
| `celestelove/libcava` | `libcava` |
| `celestelove/app2unit` | `app2unit` |
| `brycensranch/gpu-screen-recorder-git` | `gpu-screen-recorder-ui` |

### Configs Applied
- **`~/.config/hypr/hyprland.lua`** — Clean Hyprland `0.57+` Lua configuration with:
  - `caelestia shell -d` autostart and `QT_QPA_PLATFORMTHEME=qtengine`
  - `ELECTRON_OZONE_PLATFORM_HINT=auto` & `xwayland.force_zero_scaling = true`
  - `cursor.no_hardware_cursors = true` (fixes cursor clipping over Quickshell bars on Intel GPUs)
  - Laptop-friendly touchpad `natural_scroll = true`
  - All default Hyprland keybinds preserved + GNOME-friendly additions
- **`~/.config/caelestia/shell.json`** — Default Caelestia Shell config
- **`~/Pictures/Wallpapers/`** & **`~/.face`** — Default wallpaper and avatar

---

## Quick Start

```bash
git clone https://github.com/sangrechy/project_caelestia_fedora.git
cd project_caelestia_fedora
chmod +x install.sh uninstall.sh
./install.sh
```

> `install.sh` automatically backs up any existing `~/.config/hypr`, `~/.config/caelestia`, and `~/.face` before applying changes.

### Logging Into Hyprland (and Switching Back to GNOME)
1. **Log out** of GNOME.
2. On the Fedora login screen (**GDM**), click your username.
3. Click the **gear icon (⚙️)** in the bottom-right corner and choose **`Hyprland`** *(not `Hyprland (uwsm-managed)`)*.
4. To switch back to your normal desktop anytime, log out and pick **`GNOME`** from the gear icon.

> [!TIP]
> **Emergency Recovery:** If Hyprland ever freezes, press **`Ctrl + Alt + F3`**, log in, and run `pkill -9 Hyprland` to return to GDM.

---

## Keybindings Cheat Sheet (`SUPER` = Windows Key)

| Shortcut | Action |
| :--- | :--- |
| `SUPER` (single tap) or `SUPER + Space` | Toggle Caelestia App Launcher *(type `>wallpaper` to switch wallpapers)* |
| `SUPER + D` | Toggle Caelestia Dashboard |
| `SUPER + X` | Toggle Caelestia Session / Power Menu |
| `SUPER + Return` or `SUPER + Q` | Open Terminal (`kitty`) |
| `SUPER + C` or `Alt + F4` | Close Active Window |
| `SUPER + V` | Toggle Floating Window |
| `SUPER + 1..9` | Switch Workspace (`SUPER + Shift + 1..9` moves window) |
| `SUPER + M` or `SUPER + Shift + E` | Exit Hyprland back to GDM |

---

## Uninstall

To cleanly remove the installed packages, disable the 6 COPR repositories, and restore your previous config backup (leaving GNOME untouched):

```bash
./uninstall.sh
```

---

## Upstream Credits & License
This repository is an independent Fedora 45 setup/installer and is **not** officially affiliated with Fedora or the upstream authors:
- **Shell:** [`caelestia-dots/shell`](https://github.com/caelestia-dots/shell) (GPL-3.0)
- **Full Dotfiles Reference:** [`caelestia-dots/caelestia`](https://github.com/caelestia-dots/caelestia)
- **CLI:** [`caelestia-dots/cli`](https://github.com/caelestia-dots/cli)
- **Compositor:** [Hyprland](https://hypr.land)
- **Widget Engine:** [Quickshell](https://quickshell.outfoxxed.me)

Licensed under the **GNU General Public License v3.0** — see [LICENSE](LICENSE).
