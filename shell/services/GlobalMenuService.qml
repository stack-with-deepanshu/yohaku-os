pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property string menuFile: Theme.configDir + "/active-menu.json"

    property string appName: "YohakuOS"
    property string windowTitle: ""
    property bool hasMenu: false
    property var items: []

    FileView {
        id: menuFileView
        path: root.menuFile
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const obj = JSON.parse(text());
                root.appName = obj.appName || "YohakuOS";
                root.windowTitle = obj.title || "";
                root.hasMenu = obj.hasMenu === true;
                root.items = obj.items || [];
            } catch (e) {
                root.items = [];
                root.hasMenu = false;
            }
        }
    }

    function aboutToShow(itemId: int): void {
        Quickshell.execDetached([
            "gdbus", "call", "--session",
            "--dest", "org.yohaku.Daemon",
            "--object-path", "/org/yohaku/Daemon",
            "--method", "org.yohaku.Daemon.aboutToShowMenuItem",
            String(itemId)
        ]);
    }

    function activateItem(itemId: int): void {
        Quickshell.execDetached([
            "gdbus", "call", "--session",
            "--dest", "org.yohaku.Daemon",
            "--object-path", "/org/yohaku/Daemon",
            "--method", "org.yohaku.Daemon.activateMenuItem",
            String(itemId)
        ]);
    }
}
