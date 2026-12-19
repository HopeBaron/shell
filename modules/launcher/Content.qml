pragma ComponentBehavior: Bound

import QtQuick
import Caelestia
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.components.controls
import qs.services
import qs.modules.launcher.services

Item {
    id: root

    required property ScreenState screenState
    required property var panels
    required property real maxHeight
    required property real maxWidth

    readonly property int padding: Tokens.padding.large
    readonly property int rounding: Tokens.rounding.extraLarge

    implicitWidth: listWrapper.width + padding * 2
    implicitHeight: search.height + listWrapper.height + padding + search.anchors.bottomMargin

    Item {
        id: listWrapper

        implicitWidth: list.width
        implicitHeight: list.height + root.padding

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: search.top
        anchors.bottomMargin: root.padding

        ContentList {
            id: list

            content: root
            screenState: root.screenState
            panels: root.panels
            maxHeight: root.maxHeight - search.implicitHeight - root.padding * 3
            maxWidth: root.maxWidth - root.padding * 2
            search: search
            padding: root.padding
            rounding: root.rounding
        }
    }

    SearchBar {
        id: search

        objectName: "launcherSearch"

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: root.padding
        anchors.bottomMargin: CUtils.clamp(root.padding - Config.border.thickness, 0, root.padding)

        topPadding: Math.round((Tokens.padding.medium + Tokens.padding.large) / 2)
        bottomPadding: Math.round((Tokens.padding.medium + Tokens.padding.large) / 2)

        placeholderText: Tr.tr("Type \"%1\" for commands").arg(GlobalConfig.launcher.actionPrefix)

        onAccepted: {
            const currentItem = list.currentList?.currentItem;
            if (currentItem) {
                if (list.showWallpapers) {
                    if (Colours.scheme === "dynamic" && currentItem.modelData.path !== Wallpapers.actualCurrent)
                        Wallpapers.previewColourLock = true;
                    Wallpapers.setWallpaper(currentItem.modelData.path);
                    root.screenState.launcher = false;
                } else if (text.startsWith(GlobalConfig.launcher.actionPrefix)) {
                    if (text.startsWith(`${GlobalConfig.launcher.actionPrefix}calc `))
                        currentItem.onClicked();
                    else
                        currentItem.modelData.onClicked(list.currentList);
                } else {
                    Apps.launch(currentItem.modelData);
                    root.screenState.launcher = false;
                }
            }
        }

        Keys.onUpPressed: list.showClipboard ? list.currentList?.step(0, -1) : list.currentList?.decrementCurrentIndex()
        Keys.onDownPressed: list.showClipboard ? list.currentList?.step(0, 1) : list.currentList?.incrementCurrentIndex()

        // The clipboard is a strip: Left / Right slide through it (elsewhere they move the text cursor).
        Keys.onLeftPressed: event => {
            if (list.showClipboard)
                list.currentList.decrementCurrentIndex();
            else
                event.accepted = false;
        }
        Keys.onRightPressed: event => {
            if (list.showClipboard)
                list.currentList.incrementCurrentIndex();
            else
                event.accepted = false;
        }

        Keys.onEscapePressed: root.screenState.launcher = false

        // Alt+Delete in the clipboard list empties the history (pinned clips stay).
        Keys.onDeletePressed: event => {
            if ((event.modifiers & Qt.AltModifier) && list.showClipboard) {
                Clipboard.wipe();
                event.accepted = true;
            }
        }

        Keys.onPressed: event => {
            // Ctrl+Space: enlarge / shrink the clipboard image preview.
            if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_Space && list.showClipboard) {
                Clipboard.previewExpanded = !Clipboard.previewExpanded;
                event.accepted = true;
                return;
            }

            // Ctrl+D deletes the highlighted clip (unpins it if pinned); Ctrl+X pins / unpins it.
            if ((event.modifiers & Qt.ControlModifier) && list.showClipboard && (event.key === Qt.Key_D || event.key === Qt.Key_X)) {
                const entry = list.currentList.currentItem?.modelData;
                if (entry) {
                    if (event.key === Qt.Key_X || entry.pinned)
                        entry.togglePin();
                    else
                        entry.remove();
                }
                event.accepted = true;
                return;
            }

            // Windows list: Ctrl+X brings the highlighted window to this workspace, Ctrl+Q closes it,
            // Ctrl+I opens its window info panel.
            if ((event.modifiers & Qt.ControlModifier) && list.currentList?.state === "windows" && (event.key === Qt.Key_X || event.key === Qt.Key_Q || event.key === Qt.Key_I)) {
                const win = list.currentList.currentItem?.modelData;
                if (win) {
                    if (event.key === Qt.Key_X)
                        win.moveHere();
                    else if (event.key === Qt.Key_I)
                        win.showInfo(list.currentList);
                    else
                        win.close();
                }
                event.accepted = true;
                return;
            }

            if (!GlobalConfig.launcher.vimKeybinds)
                return;

            if (event.modifiers & Qt.ControlModifier) {
                if (event.key === Qt.Key_J || event.key === Qt.Key_N) {
                    list.currentList?.incrementCurrentIndex();
                    event.accepted = true;
                } else if (event.key === Qt.Key_K || event.key === Qt.Key_P) {
                    list.currentList?.decrementCurrentIndex();
                    event.accepted = true;
                }
            } else if (event.key === Qt.Key_Tab) {
                list.currentList?.incrementCurrentIndex();
                event.accepted = true;
            } else if (event.key === Qt.Key_Backtab || (event.key === Qt.Key_Tab && (event.modifiers & Qt.ShiftModifier))) {
                list.currentList?.decrementCurrentIndex();
                event.accepted = true;
            }
        }

        function applyPrefill(): void {
            if (root.screenState.launcher && root.screenState.launcherPrefill) {
                text = root.screenState.launcherPrefill;
                root.screenState.launcherPrefill = "";
            }
        }

        Component.onCompleted: {
            forceActiveFocus();
            applyPrefill();
        }

        Connections {
            function onLauncherChanged(): void {
                if (!root.screenState.launcher) {
                    search.text = "";
                } else {
                    search.applyPrefill();
                }
            }

            function onSessionChanged(): void {
                if (!root.screenState.session)
                    search.forceActiveFocus();
            }

            target: root.screenState
        }
    }
}
