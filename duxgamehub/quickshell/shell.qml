//@ pragma Env QT_WAYLAND_DISABLE_WINDOWDECORATION=1
//@ pragma Env QSG_RENDER_LOOP=threaded
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Material
//@ pragma UseQApplication
//@ pragma AppId dev.duxlabs.duxgamehub

pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Common
import qs.DCommon.Common as DC
import qs.Modules
import qs.Services
import qs.Widgets

ShellRoot {
    id: root

    readonly property string appId: "dev.duxlabs.duxgamehub"

    readonly property var ownToplevel: ToplevelManager.toplevels.values.find(toplevel => toplevel.appId === appId) ?? null

    function sendTray() {
        Backend.call("ui.tray", {
            "icon": SettingsData.trayIcon
        }, null);
    }

    function showWindow() {
        if (!ownToplevel)
            return;
        if (ownToplevel.minimized)
            ownToplevel.minimized = false;
        ownToplevel.activate();
    }

    Component.onCompleted: {
        Quickshell.watchFiles = Quickshell.env("DGAMEHUB_DISABLE_HOT_RELOAD") !== "1";
        DC.Style.theme = Theme;
        DC.Style.settings = SettingsData;
        DC.I18n.backend = I18n;
        DC.Paths.backend = Paths;
        DC.Log.backend = Log;
        DC.Host.session = SessionService;
        DC.Host.cache = CacheData;
        DC.Host.ownWindowDecorations = Qt.binding(() => !SettingsData.windowTitleBars);
        settingsModalLoader.active = true;
        windowLoader.active = true;
    }

    Connections {
        target: Backend
        function onShowRequested() {
            root.showWindow();
        }
    }

    Connections {
        target: SettingsData
        function onTrayIconChanged() {
            root.sendTray();
        }
    }

    LazyLoader {
        id: settingsModalLoader

        SettingsModal {}
    }

    // After onCompleted, which the widgets need for their theme.
    LazyLoader {
        id: windowLoader

        MainWindow {
            settingsModal: settingsModalLoader.item
            onClosed: {
                settingsModalLoader.item?.hide();
                Backend.closeWindow(false);
            }
            onHandedOver: {
                settingsModalLoader.item?.hide();
                Backend.closeWindow(SettingsData.reopenAfterGame);
            }
        }
    }
}
