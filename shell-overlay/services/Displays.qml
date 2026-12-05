pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Caelestia.I18n
import qs.services

Singleton {
    id: root

    readonly property var modes: ["primary", "extend", "mirror", "secondary"]

    property string primaryName: ""
    property string secondaryName: ""
    property bool primaryIsLaptop: false
    property bool primaryDisabled: false
    property bool secondaryDisabled: false
    property bool hasMultiple: primaryName.length > 0 && secondaryName.length > 0

    // activeMode = actual Hyprland state; currentMode = UI highlight/preview
    property string activeMode: "extend"
    property string currentMode: "extend"
    property string pendingMode: ""
    readonly property bool switching: pendingMode.length > 0 && pendingMode !== activeMode

    property var bestModesByOutput: ({})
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
            return "";
        let bestPixels = -1;
        let bestHz = -1;
        let bestStr = "";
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

    function bestModeFor(name: string): string {
        return bestModesByOutput[name] || "preferred";
    }

    function refresh(): void {
        if (!probeProc.running)
            probeProc.running = true;
    }

    // Standard 1-notch (120) accumulator + 250ms step cooldown:
    // works identically on clicky mice (1 notch = 1 step) and fast touchpads.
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

    // Click: instant (0ms) switch
    function setMode(mode: string): void {
        if (!hasMultiple)
            return;

        scrollApplyTimer.stop();
        pendingMode = "";
        currentMode = mode;
        if (mode !== activeMode)
            applyMode(mode);
    }

    // Scroll: moves highlight immediately, applies 400ms after last scroll step
    // so scrolling past intermediate options never blinks the monitors.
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
        const pMode = bestModeFor(primaryName);
        const sMode = bestModeFor(secondaryName);
        const pScaleLua = primaryIsLaptop ? '"auto"' : "1";
        const pScaleClassic = primaryIsLaptop ? "auto" : "1";
        const msgs = [];

        if (Hypr.usingLua) {
            switch (mode) {
            case "secondary":
                if (secondaryDisabled)
                    msgs.push(`eval hl.monitor({ output = "${secondaryName}", mode = "${sMode}", position = "auto", scale = 1, disabled = false, mirror = "" })`);
                msgs.push(`eval hl.monitor({ output = "${primaryName}", disabled = true })`);
                break;
            case "primary":
                if (primaryDisabled)
                    msgs.push(`eval hl.monitor({ output = "${primaryName}", mode = "${pMode}", position = "0x0", scale = ${pScaleLua}, disabled = false, mirror = "" })`);
                msgs.push(`eval hl.monitor({ output = "${secondaryName}", disabled = true })`);
                break;
            case "mirror":
                if (primaryDisabled)
                    msgs.push(`eval hl.monitor({ output = "${primaryName}", mode = "${pMode}", position = "0x0", scale = ${pScaleLua}, disabled = false, mirror = "" })`);
                msgs.push(`eval hl.monitor({ output = "${secondaryName}", mode = "${sMode}", position = "auto", scale = 1, disabled = false, mirror = "${primaryName}" })`);
                break;
            case "extend":
            default:
                if (primaryDisabled)
                    msgs.push(`eval hl.monitor({ output = "${primaryName}", mode = "${pMode}", position = "0x0", scale = ${pScaleLua}, disabled = false, mirror = "" })`);
                msgs.push(`eval hl.monitor({ output = "${secondaryName}", mode = "${sMode}", position = "auto", scale = 1, disabled = false, mirror = "" })`);
                break;
            }
        } else {
            switch (mode) {
            case "secondary":
                if (secondaryDisabled)
                    msgs.push(`keyword monitor ${secondaryName},${sMode},auto,1`);
                msgs.push(`keyword monitor ${primaryName},disable`);
                break;
            case "primary":
                if (primaryDisabled)
                    msgs.push(`keyword monitor ${primaryName},${pMode},0x0,${pScaleClassic}`);
                msgs.push(`keyword monitor ${secondaryName},disable`);
                break;
            case "mirror":
                if (primaryDisabled)
                    msgs.push(`keyword monitor ${primaryName},${pMode},0x0,${pScaleClassic}`);
                msgs.push(`keyword monitor ${secondaryName},${sMode},auto,1,mirror,${primaryName}`);
                break;
            case "extend":
            default:
                if (primaryDisabled)
                    msgs.push(`keyword monitor ${primaryName},${pMode},0x0,${pScaleClassic}`);
                msgs.push(`keyword monitor ${secondaryName},${sMode},auto,1`);
                break;
            }
        }

        if (msgs.length > 0)
            Hypr.extras.batchMessage(msgs);

        refreshTimer.restart();
    }

    Component.onCompleted: refresh()

    Timer {
        id: scrollCooldownTimer
        interval: 250
        repeat: false
    }

    Timer {
        id: scrollApplyTimer
        interval: 400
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
        interval: 400
        repeat: false
        onTriggered: root.refresh()
    }

    Connections {
        target: Hyprland
        function onRawEvent(event: HyprlandEvent): void {
            const n = event.name;
            if (n === "monitoradded" || n === "monitoraddedv2" || n === "monitorremoved" || n === "monitorremovedv2" || n === "configreloaded")
                refreshTimer.restart();
        }
    }

    Connections {
        target: Hypr.monitors
        function onValuesChanged(): void {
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

                    const cache = Object.assign({}, root.bestModesByOutput);
                    for (let i = 0; i < list.length; i++) {
                        const best = root.pickBestMode(list[i].availableModes);
                        if (best.length > 0)
                            cache[list[i].name] = best;
                    }
                    root.bestModesByOutput = cache;

                    let primary = null;
                    let secondary = null;
                    let isLaptop = false;

                    for (let i = 0; i < list.length; i++) {
                        if (/^(eDP|LVDS|DSI)/i.test(list[i].name)) {
                            primary = list[i];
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
