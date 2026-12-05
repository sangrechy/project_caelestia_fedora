pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia.I18n
import qs.services

Singleton {
    id: root

    readonly property var modes: ["primary", "extend", "mirror", "secondary"]

    property string primaryName: ""
    property string secondaryName: ""
    property bool primaryIsLaptop: false
    property string primaryBestMode: "preferred"
    property string secondaryBestMode: "preferred"
    property bool primaryDisabled: false
    property bool secondaryDisabled: false
    property bool hasMultiple: primaryName.length > 0 && secondaryName.length > 0

    // activeMode = actual Hyprland state; currentMode = UI highlight/preview
    property string activeMode: "extend"
    property string currentMode: "extend"
    property string pendingMode: ""
    readonly property bool switching: pendingMode.length > 0 && pendingMode !== activeMode

    property real scrollAccum: 0

    readonly property string modeLabel: {
        switch (currentMode) {
        case "primary":
            return primaryIsLaptop ? Tr.tr("Laptop only") : Tr.tr("Primary only");
        case "secondary":
            return primaryIsLaptop ? Tr.tr("External only") : Tr.tr("Secondary only");
        case "mirror":
            return Tr.tr("Duplicate");
        default:
            return Tr.tr("Extend");
        }
    }

    readonly property string modeIcon: {
        switch (currentMode) {
        case "primary":
            return primaryIsLaptop ? "laptop_mac" : "desktop_windows";
        case "secondary":
            return "desktop_windows";
        case "mirror":
            return "filter_none";
        default:
            return "monitor";
        }
    }

    function pickBestMode(availableModes: var): string {
        if (!availableModes || !availableModes.length)
            return "preferred";
        let bestPixels = -1;
        let bestHz = -1;
        let bestStr = "preferred";
        for (let i = 0; i < availableModes.length; i++) {
            const match = /^(\d+)x(\d+)@([0-9.]+)Hz$/.exec(availableModes[i]);
            if (!match)
                continue;
            const w = parseInt(match[1], 10);
            const h = parseInt(match[2], 10);
            const hz = parseFloat(match[3]);
            const pixels = w * h;
            if (pixels > bestPixels || (pixels === bestPixels && hz > bestHz)) {
                bestPixels = pixels;
                bestHz = hz;
                bestStr = `${w}x${h}@${hz.toFixed(2)}`;
            }
        }
        return bestStr;
    }

    function refresh(): void {
        if (!probeProc.running)
            probeProc.running = true;
    }

    // Hardware-agnostic damped scroll handler (1 notch = 120, 220ms step cooldown)
    function handleScroll(deltaY: real): void {
        if (!hasMultiple || deltaY === 0 || scrollCooldownTimer.running)
            return;

        if ((scrollAccum > 0 && deltaY < 0) || (scrollAccum < 0 && deltaY > 0))
            scrollAccum = 0;

        scrollAccum += deltaY;
        if (Math.abs(scrollAccum) >= 120) {
            const step = scrollAccum > 0 ? -1 : 1;
            scrollAccum = 0;
            scrollCooldownTimer.restart();
            cycleMode(step);
        }
    }

    // Immediate apply (used by clicks)
    function setMode(mode: string): void {
        if (!hasMultiple)
            return;

        scrollApplyTimer.stop();
        pendingMode = "";
        currentMode = mode;
        if (mode !== activeMode)
            applyMode(mode);
    }

    // Debounced 800ms apply (used by wheel scrolling)
    function cycleMode(step: int): void {
        if (!hasMultiple)
            return;
        const idx = modes.indexOf(currentMode);
        const next = ((idx < 0 ? 0 : idx) + step + modes.length) % modes.length;
        const target = modes[next];
        currentMode = target;
        if (target === activeMode) {
            pendingMode = "";
            scrollApplyTimer.stop();
        } else {
            pendingMode = target;
            scrollApplyTimer.restart();
        }
    }

    function applyMode(mode: string): void {
        if (!hasMultiple)
            return;

        activeMode = mode;
        const primaryScale = primaryIsLaptop ? '"auto"' : "1";
        const primaryScaleClassic = primaryIsLaptop ? "auto" : "1";

        if (Hypr.usingLua) {
            let lua = "-- Managed display layout (auto-updated by Caelestia Displays)\n";
            switch (mode) {
            case "secondary":
                lua += `hl.monitor({ output = "${secondaryName}", mode = "${secondaryBestMode}", position = "auto", scale = 1 })\n`;
                lua += `hl.monitor({ output = "${primaryName}", disabled = true })\n`;
                break;
            case "primary":
                lua += `hl.monitor({ output = "${primaryName}", mode = "${primaryBestMode}", position = "0x0", scale = ${primaryScale} })\n`;
                lua += `hl.monitor({ output = "${secondaryName}", disabled = true })\n`;
                break;
            case "mirror":
                lua += `hl.monitor({ output = "${primaryName}", mode = "${primaryBestMode}", position = "0x0", scale = ${primaryScale} })\n`;
                lua += `hl.monitor({ output = "${secondaryName}", mode = "${secondaryBestMode}", position = "auto", scale = 1, mirror = "${primaryName}" })\n`;
                break;
            case "extend":
            default:
                lua += `hl.monitor({ output = "${primaryName}", mode = "${primaryBestMode}", position = "0x0", scale = ${primaryScale} })\n`;
                lua += `hl.monitor({ output = "${secondaryName}", mode = "${secondaryBestMode}", position = "auto", scale = 1 })\n`;
                break;
            }
            lua += `hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })\n`;

            const needReenable = (mode !== "secondary" && primaryDisabled) || (mode !== "primary" && secondaryDisabled);
            let liveEval = "";
            if (!needReenable) {
                if (mode === "extend")
                    liveEval = `hl.monitor({ output = "${secondaryName}", mode = "${secondaryBestMode}", position = "auto", scale = 1, mirror = "" })`;
                else if (mode === "mirror")
                    liveEval = `hl.monitor({ output = "${secondaryName}", mode = "${secondaryBestMode}", position = "auto", scale = 1, mirror = "${primaryName}" })`;
                else if (mode === "primary")
                    liveEval = `hl.monitor({ output = "${secondaryName}", disabled = true })`;
                else if (mode === "secondary")
                    liveEval = `hl.monitor({ output = "${primaryName}", disabled = true })`;
            }

            if (liveEval.length > 0) {
                Quickshell.execDetached([
                    "sh",
                    "-c",
                    `[ -f "$HOME/.config/hypr/monitors.lua" ] && printf '%s' "$1" > "$HOME/.config/hypr/monitors.lua"; hyprctl eval "$2"`,
                    "_",
                    lua,
                    liveEval
                ]);
            } else {
                Quickshell.execDetached([
                    "sh",
                    "-c",
                    `if [ -f "$HOME/.config/hypr/monitors.lua" ]; then printf '%s' "$1" > "$HOME/.config/hypr/monitors.lua" && hyprctl reload; else hyprctl eval "$1"; fi`,
                    "_",
                    lua
                ]);
            }
        } else {
            let cmd = "";
            switch (mode) {
            case "secondary":
                cmd = `hyprctl keyword monitor "${secondaryName},${secondaryBestMode},auto,1" && hyprctl keyword monitor "${primaryName},disable"`;
                break;
            case "primary":
                cmd = `hyprctl keyword monitor "${primaryName},${primaryBestMode},0x0,${primaryScaleClassic}" && hyprctl keyword monitor "${secondaryName},disable"`;
                break;
            case "mirror":
                cmd = `hyprctl keyword monitor "${primaryName},${primaryBestMode},0x0,${primaryScaleClassic}" && hyprctl keyword monitor "${secondaryName},${secondaryBestMode},auto,1,mirror,${primaryName}"`;
                break;
            case "extend":
            default:
                cmd = `hyprctl keyword monitor "${primaryName},${primaryBestMode},0x0,${primaryScaleClassic}" && hyprctl keyword monitor "${secondaryName},${secondaryBestMode},auto,1"`;
                break;
            }
            Quickshell.execDetached(["sh", "-c", cmd]);
        }

        refreshTimer.restart();
    }

    Component.onCompleted: refresh()

    Timer {
        id: scrollCooldownTimer
        interval: 260
        repeat: false
    }

    Timer {
        id: scrollApplyTimer
        interval: 1200
        repeat: false
        onTriggered: {
            if (root.pendingMode.length > 0 && root.pendingMode !== root.activeMode) {
                const mode = root.pendingMode;
                root.pendingMode = "";
                root.applyMode(mode);
            } else {
                root.pendingMode = "";
            }
        }
    }

    Timer {
        id: refreshTimer
        interval: 600
        repeat: false
        onTriggered: root.refresh()
    }

    Connections {
        target: Hypr.monitors
        function onValuesChanged(): void {
            if (!scrollApplyTimer.running)
                refreshTimer.restart();
        }
    }

    Connections {
        target: Hypr
        function onConfigReloaded(): void {
            if (!scrollApplyTimer.running)
                refreshTimer.restart();
        }
    }

    Process {
        id: probeProc
        command: ["hyprctl", "monitors", "all", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const raw = JSON.parse(text);
                    const list = raw.filter(m => m && m.name && !m.name.startsWith("FALLBACK") && !m.name.startsWith("HEADLESS"));

                    let primary = null;
                    let secondary = null;
                    let isLaptop = false;

                    for (let i = 0; i < list.length; i++) {
                        const m = list[i];
                        if (/^(eDP|LVDS|DSI)/i.test(m.name)) {
                            primary = m;
                            isLaptop = true;
                            break;
                        }
                    }

                    if (!primary && list.length > 0)
                        primary = list[0];

                    for (let i = 0; i < list.length; i++) {
                        if (list[i] !== primary) {
                            secondary = list[i];
                            break;
                        }
                    }

                    root.primaryName = primary ? primary.name : "";
                    root.secondaryName = secondary ? secondary.name : "";
                    root.primaryIsLaptop = isLaptop;
                    root.primaryDisabled = primary ? !!primary.disabled : false;
                    root.secondaryDisabled = secondary ? !!secondary.disabled : false;
                    if (primary)
                        root.primaryBestMode = root.pickBestMode(primary.availableModes);
                    if (secondary)
                        root.secondaryBestMode = root.pickBestMode(secondary.availableModes);

                    if (primary && secondary) {
                        let detected = "extend";
                        if (primary.disabled && !secondary.disabled)
                            detected = "secondary";
                        else if (secondary.disabled && !primary.disabled)
                            detected = "primary";
                        else if ((primary.mirrorOf && primary.mirrorOf !== "none") || (secondary.mirrorOf && secondary.mirrorOf !== "none"))
                            detected = "mirror";

                        root.activeMode = detected;
                        if (!scrollApplyTimer.running)
                            root.currentMode = detected;
                    }
                } catch (e) {
                    console.warn("Displays: failed to parse hyprctl monitors:", e);
                }
            }
        }
    }
}
