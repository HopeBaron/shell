pragma Singleton

import ".."
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Caelestia.Config
import qs.services
import qs.utils

// Open windows for the launcher's "windows" mode (Super+Tab), most recently
// focused first, so the second row is the window you were just in.
Searcher {
    id: root

    function transformSearch(search: string): string {
        return search.slice(`${GlobalConfig.launcher.actionPrefix}windows `.length);
    }

    // The window that had focus when the list opened, to go back to on Esc.
    property string origin
    property bool chosen

    function begin(): void {
        origin = Hypr.activeToplevel?.address ?? "";
        chosen = false;
    }

    function focusWindow(address: string): void {
        Hypr.dispatch(`hl.dsp.focus({ window = "address:0x${address}" })`);
    }

    // Closed without picking anything: put things back.
    function restore(): void {
        if (!chosen && origin)
            focusWindow(origin);
    }

    list: variants.instances
    key: "search"

    Variants {
        id: variants

        model: Hypr.toplevels.values.filter(t => t.workspace).sort((a, b) => (a.lastIpcObject?.focusHistoryID ?? 999) - (b.lastIpcObject?.focusHistoryID ?? 999))

        Win {}
    }

    component Win: QtObject {
        required property HyprlandToplevel modelData
        readonly property string title: modelData.title || modelData.lastIpcObject?.title || ""
        readonly property string appClass: modelData.lastIpcObject?.class ?? ""
        readonly property string workspace: Hypr.trimWsName(modelData.workspace?.name ?? "")
        readonly property bool special: Hypr.isSpecialWorkspace(modelData.workspace ?? null)
        readonly property string icon: Icons.getAppIcon(appClass, "image-missing")
        readonly property string search: `${title} ${appClass}`

        // Called as the highlight moves over this row.
        function preview(): void {
            root.focusWindow(modelData.address);
        }

        // Ctrl+X: bring this window to the workspace you are on.
        function moveHere(): void {
            const addr = `0x${modelData.address}`;
            const ws = Hypr.focusedWorkspace?.name;
            if (ws)
                Hypr.dispatch(`hl.dsp.window.move({ workspace = ${Hypr.luaString(ws)}, window = "address:${addr}", follow = false })`);
        }

        // Ctrl+I: close the launcher and open the window info panel for this window.
        function showInfo(list: AppList): void {
            const screen = list.screenState.modelData;
            const client = modelData;
            root.chosen = true;
            list.screenState.launcher = false;
            Qt.callLater(() => ShellState.componentsFor(screen)?.panels?.popouts?.showWindowInfo(client));
        }

        // Ctrl+Q: close this window.
        function close(): void {
            const addr = `0x${modelData.address}`;
            Hypr.dispatch(`hl.dsp.window.close({ window = "address:${addr}" })`);
        }

        function onClicked(list: AppList): void {
            root.chosen = true;
            list.screenState.launcher = false;
            // Closing the launcher hands keyboard focus back to the previous window,
            // so focus the chosen one just after that (this also switches to its workspace).
            const request = `hl.dsp.focus({ window = "address:0x${modelData.address}" })`;
            Quickshell.execDetached(["sh", "-c", "sleep 0.15; exec hyprctl dispatch \"$0\"", request]);
        }
    }
}
