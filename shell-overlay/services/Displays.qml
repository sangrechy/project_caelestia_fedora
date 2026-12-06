pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Caelestia.I18n
import qs.services

Singleton {
    id: root

    property string primaryName: ""
    property string secondaryName: ""
    property bool primaryIsLaptop: false
    property bool hasMultiple: primaryName.length > 0 && secondaryName.length > 0

    // activeMode = detected from Hyprland; requestedMode = what the user just picked
    // (shown immediately while Hyprland catches up, cleared once detection agrees)
    property string activeMode: "extend"
    property string requestedMode: ""
    readonly property string currentMode: requestedMode || activeMode

    property var bestModesByOutput: ({})
    property var scalesByOutput: ({})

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

    function scaleFor(name: string, fallbackAuto: bool): string {
        const s = scalesByOutput[name];
        if (s !== undefined && s > 0)
            return String(s);
        return fallbackAuto ? "auto" : "1";
    }

    function isMirror(m: var): bool {
        return m.mirrorOf !== undefined && String(m.mirrorOf) !== "none" && String(m.mirrorOf) !== "-1";
    }

    function refresh(): void {
        if (!probeProc.running)
            probeProc.running = true;
    }

    // Applies instantly. Every call sends the full declarative rule set for the
    // mode, so it does not depend on which mode was active before.
    function setMode(mode: string): void {
        if (!hasMultiple || mode === currentMode)
            return;

        requestedMode = mode;
        settleTimer.restart();
        applyMode(mode);
    }

    function applyMode(mode: string): void {
        const pMode = bestModeFor(primaryName);
        const sMode = bestModeFor(secondaryName);
        const pScale = scaleFor(primaryName, primaryIsLaptop);
        const sScale = scaleFor(secondaryName, false);
        const msgs = [];

        // Enable what the mode needs first, then disable what it doesn't
        if (Hypr.usingLua) {
            const pScaleLua = pScale === "auto" ? '"auto"' : pScale;
            const sScaleLua = sScale === "auto" ? '"auto"' : sScale;
            const enableP = `eval hl.monitor({ output = "${primaryName}", mode = "${pMode}", position = "0x0", scale = ${pScaleLua}, disabled = false, mirror = "" })`;
            const enableS = `eval hl.monitor({ output = "${secondaryName}", mode = "${sMode}", position = "auto", scale = ${sScaleLua}, disabled = false, mirror = "${mode === "mirror" ? primaryName : ""}" })`;
            if (mode === "secondary")
                msgs.push(enableS, `eval hl.monitor({ output = "${primaryName}", disabled = true })`);
            else if (mode === "primary")
                msgs.push(enableP, `eval hl.monitor({ output = "${secondaryName}", disabled = true })`);
            else
                msgs.push(enableP, enableS);
        } else {
            const enableP = `keyword monitor ${primaryName},${pMode},0x0,${pScale}`;
            const enableS = `keyword monitor ${secondaryName},${sMode},auto,${sScale}${mode === "mirror" ? `,mirror,${primaryName}` : ""}`;
            if (mode === "secondary")
                msgs.push(enableS, `keyword monitor ${primaryName},disable`);
            else if (mode === "primary")
                msgs.push(enableP, `keyword monitor ${secondaryName},disable`);
            else
                msgs.push(enableP, enableS);
        }

        Hypr.extras.batchMessage(msgs);
        refreshTimer.restart();
    }

    Component.onCompleted: refresh()

    // Gives up waiting for Hyprland to confirm the requested mode
    Timer {
        id: settleTimer
        interval: 3000
        onTriggered: {
            root.requestedMode = "";
            root.refresh();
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
            // A mirror can't be set up until its source monitor is back, so re-send once
            if (n === "monitoraddedv2" && root.requestedMode === "mirror")
                root.applyMode("mirror");
        }
    }

    Connections {
        target: Hypr.monitors
        function onValuesChanged(): void {
            refreshTimer.restart();
        }
    }

    // Catches physical plug/unplug even when Hyprland has the output disabled
    // (Hyprland does not emit monitoradded for disabled outputs).
    Process {
        running: true
        command: ["udevadm", "monitor", "--udev", "--subsystem-match=drm"]
        stdout: SplitParser {
            onRead: line => {
                if (line.startsWith("UDEV"))
                    refreshTimer.restart();
            }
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

                    const modeCache = Object.assign({}, root.bestModesByOutput);
                    const scaleCache = Object.assign({}, root.scalesByOutput);
                    for (let i = 0; i < list.length; i++) {
                        const best = root.pickBestMode(list[i].availableModes);
                        if (best.length > 0)
                            modeCache[list[i].name] = best;
                        if (!list[i].disabled && list[i].scale > 0)
                            scaleCache[list[i].name] = list[i].scale;
                    }
                    root.bestModesByOutput = modeCache;
                    root.scalesByOutput = scaleCache;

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

                    if (primary && secondary) {
                        let detected = "extend";
                        if (primary.disabled && !secondary.disabled)
                            detected = "secondary";
                        else if (secondary.disabled && !primary.disabled)
                            detected = "primary";
                        else if (root.isMirror(primary) || root.isMirror(secondary))
                            detected = "mirror";

                        root.activeMode = detected;
                        if (root.requestedMode === detected) {
                            root.requestedMode = "";
                            settleTimer.stop();
                        }
                    }
                } catch (e) {
                    console.warn("Displays: failed to parse hyprctl monitors:", e);
                }
            }
        }
    }
}
