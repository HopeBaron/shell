pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.utils

// What the capture card was last set to. Shared by every screen's panel and the Print key, and
// kept in capture.json so it survives restarts.
Singleton {
    id: root

    property string mode: "record" // or "shot"
    property string shotMode: "region" // "freeze" or "full"
    property bool shotSave
    property string recordMode: "full" // "region", "fullSound" or "regionSound"
    property bool loaded

    onModeChanged: Qt.callLater(save)
    onShotModeChanged: Qt.callLater(save)
    onShotSaveChanged: Qt.callLater(save)
    onRecordModeChanged: Qt.callLater(save)

    function save(): void {
        if (!loaded)
            return;
        storage.setText(JSON.stringify({
            mode,
            shotMode,
            shotSave,
            recordMode
        }, null, 4));
    }

    // Copies to the clipboard either way; with shotSave on it also writes a file to the screenshots folder.
    // The delay (in ms) lets a panel slide away first so it is not in the capture.
    function screenshot(mode: string, delay = 0): void {
        const picker = fn => ["qs", "-c", "caelestia", "ipc", "call", "picker", fn];

        let cmd;
        if (mode === "region")
            cmd = picker(root.shotSave ? "openSave" : "openClip");
        else if (mode === "freeze")
            cmd = picker(root.shotSave ? "openFreezeSave" : "openFreezeClip");
        else
            cmd = ["caelestia", "screenshot", ...(root.shotSave ? ["-s"] : [])];

        Quickshell.execDetached(["sh", "-c", `sleep ${delay / 1000}; exec "$@"`, "sh", ...cmd]);
    }

    FileView {
        id: storage

        path: `${Paths.state}/capture.json`
        printErrors: false
        blockLoading: true
    }

    Component.onCompleted: {
        try {
            const data = JSON.parse(storage.text());
            mode = data.mode ?? mode;
            shotMode = data.shotMode ?? shotMode;
            shotSave = data.shotSave ?? shotSave;
            recordMode = data.recordMode ?? recordMode;
        } catch (e) {
            // Nothing saved yet, keep the defaults
        }
        loaded = true;
    }
}
