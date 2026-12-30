pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Common
import qs.DCommon.Settings as DSettings
import qs.DCommon.Widgets
import qs.Services

DSettings.SettingsPage {
    id: root

    property var stores: []
    property bool busy: false
    property string busyStore: ""
    property string busyAction: ""
    property var authExtras: ({})
    property var tokenInputs: ({})

    function iconForStore(id) {
        const base = "../../Assets/logos/";
        switch (id) {
        case "steam": return Qt.resolvedUrl(base + "steam.png").toString();
        case "epic": return Qt.resolvedUrl(base + "epic.png").toString();
        case "gog": return Qt.resolvedUrl(base + "gog.png").toString();
        case "amazon": return Qt.resolvedUrl(base + "amazon.png").toString();
        case "ubisoft": return Qt.resolvedUrl(base + "ubisoft.png").toString();
        case "ea": return Qt.resolvedUrl(base + "ea.png").toString();
        case "battlenet": return Qt.resolvedUrl(base + "battlenet.png").toString();
        case "psn": return Qt.resolvedUrl(base + "playstation.png").toString();
        case "itchio": return Qt.resolvedUrl(base + "itchio.png").toString();
        case "humble": return Qt.resolvedUrl(base + "humble.png").toString();
        default: return "";
        }
    }

    function materialIconForStore(id) {
        switch (id) {
        case "steam": return "sports_esports";
        case "epic": return "bolt";
        case "gog": return "videogame_asset";
        case "amazon": return "redeem";
        case "ea": return "sports";
        case "ubisoft": return "shield";
        case "battlenet": return "sports_esports";
        case "psn": return "sports_esports";
        case "itchio": return "extension";
        case "zoom": return "album";
        case "humble": return "inventory_2";
        default: return "storefront";
        }
    }

    function refresh() {
        Backend.call("stores.list", null, res => {
            if (res && Array.isArray(res.stores))
                root.stores = res.stores;
        });
    }

    function installTool(storeId, toolName) {
        if (busy || !toolName)
            return;
        busy = true;
        busyStore = storeId;
        busyAction = "install";
        ToastService.showInfo(I18n.tr("Downloading %1...").arg(toolName));
        Backend.call("stores.tool.install", { "tool": toolName }, res => {
            root.busy = false;
            root.busyStore = "";
            root.busyAction = "";
            if (res.error) {
                ToastService.showError(res.error);
            } else {
                if (Array.isArray(res.stores))
                    root.stores = res.stores;
                ToastService.showInfo(I18n.tr("Installed %1").arg(toolName));
            }
        });
    }

    function openTool(toolName) {
        if (!toolName)
            return;
        Backend.call("stores.tool.open", { "tool": toolName }, res => {
            if (res && res.error)
                ToastService.showError(res.error);
        });
    }

    function beginAuth(storeId) {
        if (busy)
            return;
        busy = true;
        busyStore = storeId;
        busyAction = "begin";
        Backend.call("stores.auth.begin", { "store": storeId }, res => {
            root.busy = false;
            root.busyStore = "";
            root.busyAction = "";
            if (res.error) {
                ToastService.showError(res.error);
                return;
            }
            const extras = Object.assign({}, root.authExtras);
            extras[storeId] = res;
            root.authExtras = extras;
            if (res.url)
                Qt.openUrlExternally(res.url);
            ToastService.showInfo(I18n.tr("Complete sign-in in your browser and paste the code below"));
        });
    }

    readonly property var localOnlyStores: ["battlenet"]
    readonly property var localCapableStores: ["steam", "epic", "ea", "ubisoft", "battlenet"]

    function login(storeId, input) {
        if (busy)
            return;
        if (!localCapableStores.includes(storeId) && (!input || input.trim() === ""))
            return;
        busy = true;
        busyStore = storeId;
        busyAction = "login";
        const extra = root.authExtras[storeId] || {};
        Backend.call("stores.auth.login", { "store": storeId, "input": (input || "").trim(), "extra": extra }, res => {
            root.busy = false;
            root.busyStore = "";
            root.busyAction = "";
            if (res.error) {
                ToastService.showError(res.error);
                return;
            }
            if (Array.isArray(res.stores))
                root.stores = res.stores;
            const updated = (res.stores || []).find(s => s.id === storeId);
            if (updated && !updated.signedIn) {
                ToastService.showError(updated.lastError || I18n.tr("Not signed in yet — click Open Sign-In first"));
                return;
            }
            if (res.syncError)
                ToastService.showError(I18n.tr("Connected, sync failed: %1").arg(res.syncError));
            else
                ToastService.showInfo(I18n.tr("Connected — %1 added, %2 updated").arg(res.added || 0).arg(res.updated || 0));
        });
    }

    function logout(storeId) {
        if (busy)
            return;
        busy = true;
        busyStore = storeId;
        busyAction = "logout";
        Backend.call("stores.auth.logout", { "store": storeId }, res => {
            root.busy = false;
            root.busyStore = "";
            root.busyAction = "";
            if (res && Array.isArray(res.stores))
                root.stores = res.stores;
            ToastService.showInfo(I18n.tr("Signed out"));
        });
    }

    property var _syncQueue: []
    property int _syncAdded: 0
    property int _syncUpdated: 0
    property var _syncErrors: []
    property bool _syncingAll: false

    function _runNextSync() {
        if (_syncQueue.length === 0) {
            root.busy = false;
            root.busyStore = "";
            root.busyAction = "";
            root._syncingAll = false;
            if (_syncErrors.length > 0)
                ToastService.showError(_syncErrors.join(" • "));
            else
                ToastService.showInfo(I18n.tr("Synced all stores — %1 added, %2 updated").arg(_syncAdded).arg(_syncUpdated));
            return;
        }
        const nextId = _syncQueue[0];
        _syncQueue = _syncQueue.slice(1);
        root.busyStore = nextId;
        root.busyAction = "sync";
        Backend.call("stores.sync", { "store": nextId }, res => {
            if (res && res.error) {
                root._syncErrors = root._syncErrors.concat([nextId + ": " + res.error]);
            } else {
                root._syncAdded += (res?.added || 0);
                root._syncUpdated += (res?.updated || 0);
                if (res && Array.isArray(res.stores))
                    root.stores = res.stores;
            }
            root._runNextSync();
        });
    }

    function sync(storeId) {
        if (busy)
            return;
        if (!storeId || storeId === "all") {
            const ids = root.stores.filter(s => s.signedIn).map(s => s.id);
            if (ids.length === 0)
                return;
            busy = true;
            _syncingAll = true;
            _syncQueue = ids;
            _syncAdded = 0;
            _syncUpdated = 0;
            _syncErrors = [];
            _runNextSync();
            return;
        }
        busy = true;
        busyStore = storeId;
        busyAction = "sync";
        Backend.call("stores.sync", { "store": storeId }, res => {
            root.busy = false;
            root.busyStore = "";
            root.busyAction = "";
            if (res.error) {
                ToastService.showError(res.error);
                return;
            }
            if (Array.isArray(res.stores))
                root.stores = res.stores;
            ToastService.showInfo(I18n.tr("Synced — %1 added, %2 updated").arg(res.added || 0).arg(res.updated || 0));
        });
    }

    Component.onCompleted: refresh()

    Connections {
        target: Backend
        function onConnectedChanged() {
            if (Backend.connected)
                root.refresh();
        }
    }

    Connections {
        target: Downloads
        function onNamesChanged() {
            root.refresh();
        }
    }

    DSettings.SettingsCard {
        title: I18n.tr("Standalone Store Sync")
        iconName: "storefront"

        DSettings.SettingsRow {
            iconName: "sync"
            title: I18n.tr("Sync all signed-in stores")
            subtitle: I18n.tr("Works directly with Steam, Epic, GOG, Amazon, EA, Ubisoft, itch.io, ZOOM and Humble — Heroic does not need to be installed")

            Rectangle {
                id: syncAllBtn
                readonly property bool syncingAll: root._syncingAll || (root.busy && root.busyStore === "all" && root.busyAction === "sync")

                width: syncAllRow.implicitWidth + Theme.spacingL * 1.4
                height: 36
                radius: height / 2
                color: syncingAll || !root.busy ? Theme.primary : Theme.surfaceContainerHigh
                opacity: (!root.busy || syncingAll) ? 1.0 : 0.6

                Behavior on width { enabled: Theme.animationsEnabled; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                Row {
                    id: syncAllRow
                    anchors.centerIn: parent
                    spacing: Theme.spacingXS

                    DLoadingIndicator {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: syncAllBtn.syncingAll
                        size: 16
                        color: Theme.onPrimary
                    }

                    DIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: !syncAllBtn.syncingAll
                        name: "sync"
                        size: 17
                        color: (!root.busy) ? Theme.onPrimary : Theme.surfaceVariantText
                    }

                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: syncAllBtn.syncingAll ? I18n.tr("Syncing...") : I18n.tr("Sync all")
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: Font.Medium
                        color: (!root.busy || syncAllBtn.syncingAll) ? Theme.onPrimary : Theme.surfaceVariantText
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: !root.busy
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.sync("all")
                }
            }
        }
    }

    Repeater {
        model: root.stores

        DSettings.SettingsCard {
            id: storeCard
            required property var modelData
            readonly property string storeId: modelData.id
            readonly property bool storeBusy: root.busy && root.busyStore === storeId
            readonly property var toolDl: modelData.toolName ? Downloads.find(modelData.toolName) : null
            readonly property bool needsTool: modelData.toolRequired && !modelData.toolInstalled

            title: modelData.name
            iconName: root.materialIconForStore(storeId)

            DSettings.SettingsRow {
                id: statusRow
                topRadius: Theme.groupedListOuterRadius ?? 16
                bottomRadius: (dlCollapse.expanded || connectCollapse.expanded) ? (Theme.groupedListInnerRadius ?? 4) : (Theme.groupedListOuterRadius ?? 16)
                Behavior on bottomRadius {
                    enabled: Theme.animationsEnabled
                    NumberAnimation { duration: 280; easing.type: Easing.OutCubic }
                }
                iconName: storeCard.modelData.signedIn ? "verified_user" : "person_off"
                title: storeCard.modelData.signedIn
                    ? (storeCard.modelData.username || I18n.tr("Connected"))
                    : I18n.tr("Not signed in")
                subtitle: {
                    if (storeCard.modelData.lastError)
                        return storeCard.modelData.lastError;
                    if (storeCard.modelData.signedIn)
                        return I18n.tr("%1 games synced").arg(storeCard.modelData.gameCount || 0)
                            + (storeCard.modelData.toolName ? (" • " + storeCard.modelData.toolName + (storeCard.modelData.toolInstalled ? " ready" : " missing")) : "");
                    return storeCard.modelData.authHint || "";
                }

                Row {
                    id: storeActionsRow
                    readonly property bool showInstall: !!storeCard.modelData.toolName && !storeCard.modelData.toolInstalled && storeCard.storeId !== "ea"
                    readonly property bool showOpen: storeCard.modelData.toolInstalled && storeCard.storeId === "battlenet"
                    readonly property bool showSignedIn: storeCard.modelData.signedIn
                    readonly property bool syncingThis: storeCard.storeBusy && root.busyAction === "sync"
                    readonly property bool installingThis: storeCard.storeBusy && root.busyAction === "install"
                    readonly property real btnH: 34
                    readonly property real outerR: btnH / 2
                    readonly property real innerR: 6

                    visible: showInstall || showOpen || showSignedIn
                    spacing: Theme.groupedListGap ?? 4

                    Rectangle {
                        readonly property bool isDisabled: root.busy
                        visible: storeActionsRow.showOpen
                        width: launchToolRow.implicitWidth + Theme.spacingL * 1.2
                        height: storeActionsRow.btnH
                        clip: true
                        topLeftRadius: storeActionsRow.outerR
                        bottomLeftRadius: storeActionsRow.outerR
                        topRightRadius: (!storeActionsRow.showSignedIn || (launchToolMouse.enabled && launchToolMouse.containsMouse)) ? storeActionsRow.outerR : storeActionsRow.innerR
                        bottomRightRadius: topRightRadius
                        color: (launchToolMouse.enabled && launchToolMouse.containsMouse) ? Theme.withAlpha(Theme.primary, 0.22) : Theme.secondaryContainer
                        border.width: (launchToolMouse.enabled && launchToolMouse.containsMouse) ? 1 : 0
                        border.color: Theme.primary
                        opacity: isDisabled ? 0.42 : 1

                        Behavior on opacity { enabled: Theme.animationsEnabled; NumberAnimation { duration: 150 } }
                        Behavior on topRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160 } }
                        Behavior on bottomRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160 } }

                        Row {
                            id: launchToolRow
                            anchors.centerIn: parent
                            spacing: Theme.spacingXS

                            DIcon {
                                anchors.verticalCenter: parent.verticalCenter
                                name: "open_in_new"
                                size: 15
                                color: Theme.onSecondaryContainer
                            }

                            StyledText {
                                anchors.verticalCenter: parent.verticalCenter
                                text: I18n.tr("Open")
                                font.pixelSize: Theme.fontSizeSmall
                                font.weight: Font.Medium
                                color: Theme.onSecondaryContainer
                            }
                        }

                        MouseArea {
                            id: launchToolMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: !root.busy
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: root.openTool(storeCard.storeId === "battlenet" ? "bnet-client-gui" : storeCard.modelData.toolName)
                        }
                    }

                    Rectangle {
                        readonly property bool isDisabled: root.busy && !storeActionsRow.installingThis
                        visible: storeActionsRow.showInstall
                        width: Math.max(installBtnRow.implicitWidth + Theme.spacingL * 1.4, storeActionsRow.installingThis ? 116 : 92)
                        height: storeActionsRow.btnH
                        clip: true
                        topLeftRadius: storeActionsRow.outerR
                        bottomLeftRadius: storeActionsRow.outerR
                        topRightRadius: (!storeActionsRow.showSignedIn || (installBtnMouse.enabled && installBtnMouse.containsMouse) || storeActionsRow.installingThis) ? storeActionsRow.outerR : storeActionsRow.innerR
                        bottomRightRadius: topRightRadius
                        color: Theme.secondaryContainer
                        opacity: isDisabled ? 0.42 : 1

                        Behavior on opacity { enabled: Theme.animationsEnabled; NumberAnimation { duration: 150 } }
                        Behavior on width { enabled: Theme.animationsEnabled; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                        Row {
                            id: installBtnRow
                            anchors.centerIn: parent
                            spacing: Theme.spacingXS

                            DLoadingIndicator {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: storeActionsRow.installingThis
                                width: 15
                                height: 15
                                size: 15
                                color: Theme.onSecondaryContainer
                            }

                            DIcon {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: !storeActionsRow.installingThis
                                name: "download"
                                size: 16
                                color: Theme.onSecondaryContainer
                            }

                            StyledText {
                                anchors.verticalCenter: parent.verticalCenter
                                text: storeActionsRow.installingThis ? I18n.tr("Installing...") : I18n.tr("Install %1").arg(storeCard.modelData.toolName)
                                font.pixelSize: Theme.fontSizeSmall
                                font.weight: Font.Medium
                                color: Theme.onSecondaryContainer
                            }
                        }

                        MouseArea {
                            id: installBtnMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: !root.busy
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: root.installTool(storeCard.storeId, storeCard.modelData.toolName)
                        }
                    }

                    Rectangle {
                        readonly property bool isDisabled: (root.busy && !storeActionsRow.syncingThis) || storeCard.needsTool
                        visible: storeActionsRow.showSignedIn
                        width: syncBtnRow.implicitWidth + Theme.spacingL * 1.4
                        height: storeActionsRow.btnH
                        clip: true
                        topLeftRadius: (!(storeActionsRow.showInstall || storeActionsRow.showOpen) || (syncBtnMouse.enabled && syncBtnMouse.containsMouse) || storeActionsRow.syncingThis) ? storeActionsRow.outerR : storeActionsRow.innerR
                        bottomLeftRadius: topLeftRadius
                        topRightRadius: ((syncBtnMouse.enabled && syncBtnMouse.containsMouse) || storeActionsRow.syncingThis) ? storeActionsRow.outerR : storeActionsRow.innerR
                        bottomRightRadius: topRightRadius
                        color: storeActionsRow.syncingThis ? Theme.primary : Theme.secondaryContainer
                        opacity: isDisabled ? 0.42 : 1

                        Behavior on opacity { enabled: Theme.animationsEnabled; NumberAnimation { duration: 150 } }
                        Behavior on width { enabled: Theme.animationsEnabled; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                        Behavior on color { enabled: Theme.animationsEnabled; ColorAnimation { duration: 150 } }

                        Row {
                            id: syncBtnRow
                            anchors.centerIn: parent
                            spacing: Theme.spacingXS

                            DLoadingIndicator {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: storeActionsRow.syncingThis
                                width: 15
                                height: 15
                                size: 15
                                color: Theme.onPrimary
                            }

                            DIcon {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: !storeActionsRow.syncingThis
                                name: "sync"
                                size: 16
                                color: Theme.onSecondaryContainer
                            }

                            StyledText {
                                anchors.verticalCenter: parent.verticalCenter
                                text: storeActionsRow.syncingThis ? I18n.tr("Syncing...") : I18n.tr("Sync")
                                font.pixelSize: Theme.fontSizeSmall
                                font.weight: Font.Medium
                                color: storeActionsRow.syncingThis ? Theme.onPrimary : Theme.onSecondaryContainer
                            }
                        }

                        MouseArea {
                            id: syncBtnMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: !root.busy && !storeCard.needsTool
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: root.sync(storeCard.storeId)
                        }
                    }

                    Rectangle {
                        readonly property bool isDisabled: root.busy
                        visible: storeActionsRow.showSignedIn
                        width: signOutRow.implicitWidth + Theme.spacingL * 1.2
                        height: storeActionsRow.btnH
                        topLeftRadius: (signOutMouse.enabled && signOutMouse.containsMouse) ? storeActionsRow.outerR : storeActionsRow.innerR
                        bottomLeftRadius: topLeftRadius
                        topRightRadius: storeActionsRow.outerR
                        bottomRightRadius: storeActionsRow.outerR
                        color: (signOutMouse.enabled && signOutMouse.containsMouse) ? Theme.errorContainer : Theme.secondaryContainer
                        opacity: isDisabled ? 0.42 : 1

                        Behavior on opacity { enabled: Theme.animationsEnabled; NumberAnimation { duration: 150 } }

                        Row {
                            id: signOutRow
                            anchors.centerIn: parent
                            spacing: Theme.spacingXS

                            DIcon {
                                anchors.verticalCenter: parent.verticalCenter
                                name: "logout"
                                size: 16
                                color: (signOutMouse.enabled && signOutMouse.containsMouse) ? Theme.onErrorContainer : Theme.onSecondaryContainer
                            }

                            StyledText {
                                anchors.verticalCenter: parent.verticalCenter
                                text: I18n.tr("Sign out")
                                font.pixelSize: Theme.fontSizeSmall
                                font.weight: Font.Medium
                                color: (signOutMouse.enabled && signOutMouse.containsMouse) ? Theme.onErrorContainer : Theme.onSecondaryContainer
                            }
                        }

                        MouseArea {
                            id: signOutMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: !root.busy
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: root.logout(storeCard.storeId)
                        }
                    }
                }
            }

            Item {
                id: dlCollapse
                readonly property bool expanded: storeCard.toolDl !== null
                property var heldDl: null
                onExpandedChanged: {
                    if (expanded)
                        heldDl = storeCard.toolDl;
                }
                Connections {
                    target: storeCard
                    function onToolDlChanged() {
                        if (storeCard.toolDl)
                            dlCollapse.heldDl = storeCard.toolDl;
                    }
                }

                width: parent.width
                height: expanded ? dlRow.implicitHeight : 0
                opacity: expanded ? 1.0 : 0.0
                enabled: expanded
                visible: height > 0 || opacity > 0
                clip: true

                Behavior on height {
                    enabled: Theme.animationsEnabled
                    NumberAnimation {
                        duration: 250
                        easing.type: Easing.OutCubic
                    }
                }
                Behavior on opacity {
                    enabled: Theme.animationsEnabled
                    NumberAnimation {
                        duration: 200
                    }
                }

                DSettings.SettingsRow {
                    id: dlRow
                    readonly property var dl: storeCard.toolDl ?? dlCollapse.heldDl
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    topRadius: Theme.groupedListInnerRadius ?? 4
                    bottomRadius: connectCollapse.expanded ? (Theme.groupedListInnerRadius ?? 4) : (Theme.groupedListOuterRadius ?? 16)
                    Behavior on bottomRadius {
                        enabled: Theme.animationsEnabled
                        NumberAnimation { duration: 280; easing.type: Easing.OutCubic }
                    }
                    iconName: dl?.stage === "failed" ? "error" : "downloading"
                    title: dl ? (dl.stage === "unpack" ? I18n.tr("Installing %1…").arg(dl.name) : I18n.tr("Downloading %1").arg(dl.name)) : ""
                    subtitle: Downloads.status(dl)

                    body: DLinearProgress {
                        width: parent.width
                        value: (dlRow.dl && dlRow.dl.total > 0) ? Math.min(1, dlRow.dl.done / dlRow.dl.total) : 0
                        indeterminate: (dlRow.dl?.total ?? 0) <= 0 || dlRow.dl?.stage === "unpack"
                    }
                }
            }

            Item {
                id: connectCollapse
                readonly property bool expanded: (!storeCard.modelData.signedIn || (storeCard.storeId === "ubisoft" && storeCard.modelData.token !== "optima")) && !storeCard.needsTool
                width: parent.width
                height: expanded ? connectRow.implicitHeight : 0
                opacity: expanded ? 1.0 : 0.0
                enabled: expanded
                visible: height > 0 || opacity > 0
                clip: true

                Behavior on height {
                    enabled: Theme.animationsEnabled
                    NumberAnimation {
                        duration: 250
                        easing.type: Easing.OutCubic
                    }
                }
                Behavior on opacity {
                    enabled: Theme.animationsEnabled
                    NumberAnimation {
                        duration: 200
                    }
                }

                DSettings.SettingsRow {
                    id: connectRow
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    topRadius: Theme.groupedListInnerRadius ?? 4
                    bottomRadius: Theme.groupedListOuterRadius ?? 16
                    iconName: "key"
                    title: (storeCard.modelData.signedIn && storeCard.storeId === "ubisoft")
                        ? I18n.tr("Refresh download login (optima-cli)")
                        : I18n.tr("Connect account")
                    subtitle: storeCard.storeId === "steam"
                        ? I18n.tr("Leave empty to auto-detect local Steam, or enter SteamID64 / API key / SteamID64:API_KEY")
                        : (storeCard.storeId === "epic"
                            ? I18n.tr("Leave empty to scan local Epic Launcher manifests, or install legendary and paste authorizationCode for full cloud sync")
                            : (storeCard.storeId === "ea"
                                ? I18n.tr("Leave empty for local scan. Cloud sync: click Open Sign-In, sign in, and paste the redirected auth.html#access_token=... URL")
                                : (storeCard.storeId === "ubisoft"
                                    ? I18n.tr("Enter email:password OR TICKET:SESSION_ID to sign in for both library sync & downloads via optima-cli (no terminal needed). Leave empty for local scan only. Ticket: connect.ubisoft.com → F12 → Network → 'ubiservices' → copy authorization (after 'ubi_v1 t=') & ubi-sessionid.")
                                    : (storeCard.storeId === "battlenet"
                                        ? I18n.tr("No paste needed: install bnet-client (optional), leave the box empty, and click Connect to scan local installs (.build.info) and sync the Blizzard catalog. Browser login is only needed later when launching a game via bnet-client.")
                                        : (storeCard.storeId === "psn"
                                            ? I18n.tr("Sign into playstation.com in your browser, click Open Sign-In to open ca.account.sony.com/api/v1/ssocookie, and paste the JSON or 64-character npsso token below.")
                                            : (storeCard.storeId === "gog" || storeCard.storeId === "amazon"
                                                ? I18n.tr("Open the sign-in page, then paste the redirected URL or token/code below")
                                                : I18n.tr("Open the sign-in page, then paste your authorization code, API key or session cookie")))))))

                    body: Flow {
                        width: parent.width
                        spacing: Theme.spacingS

                        DTextField {
                            id: codeField
                            visible: !root.localOnlyStores.includes(storeCard.storeId)
                            width: Math.min(300, Math.max(200, parent.width - 290))
                            echoMode: TextInput.Password
                            placeholderText: storeCard.storeId === "steam"
                                ? I18n.tr("Optional: SteamID64 / API key")
                                : (storeCard.storeId === "epic"
                                    ? I18n.tr("Optional: authorizationCode")
                                    : (storeCard.storeId === "ea"
                                        ? I18n.tr("Optional: redirected URL or access_token")
                                        : (storeCard.storeId === "ubisoft"
                                            ? I18n.tr("Optional: TICKET:SESSION_ID")
                                            : (storeCard.storeId === "battlenet"
                                                ? I18n.tr("Optional: leave empty & click Connect")
                                                : (storeCard.storeId === "xbox"
                                                    ? I18n.tr("Optional: leave empty & click Connect")
                                                    : (storeCard.storeId === "gog" || storeCard.storeId === "amazon"
                                                        ? I18n.tr("Paste redirected URL or code")
                                                        : I18n.tr("Paste code / key / cookie")))))))
                            onAccepted: root.login(storeCard.storeId, text)
                        }

                        Row {
                            id: connectButtonsRow
                            spacing: Theme.groupedListGap ?? 4

                            readonly property real btnH: 34
                            readonly property real outerR: btnH / 2
                            readonly property real innerR: 6
                            readonly property bool addingNow: storeCard.storeBusy && root.busyAction === "login"
                            readonly property bool canConnect: !root.busy && (root.localCapableStores.includes(storeCard.storeId) || codeField.text.trim() !== "")

                            Rectangle {
                                visible: !root.localOnlyStores.includes(storeCard.storeId)
                                width: openBtnRow.implicitWidth + Theme.spacingL * 1.2
                                height: connectButtonsRow.btnH
                                topLeftRadius: connectButtonsRow.outerR
                                bottomLeftRadius: connectButtonsRow.outerR
                                topRightRadius: openMouse.containsMouse ? connectButtonsRow.outerR : connectButtonsRow.innerR
                                bottomRightRadius: openMouse.containsMouse ? connectButtonsRow.outerR : connectButtonsRow.innerR
                                color: openMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.secondaryContainer

                                Behavior on topRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160 } }
                                Behavior on bottomRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160 } }

                                Row {
                                    id: openBtnRow
                                    anchors.centerIn: parent
                                    spacing: Theme.spacingXS

                                    DIcon {
                                        anchors.verticalCenter: parent.verticalCenter
                                        name: "open_in_new"
                                        size: 16
                                        color: Theme.onSecondaryContainer
                                    }
                                    StyledText {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: I18n.tr("Open Sign-In")
                                        font.pixelSize: Theme.fontSizeSmall
                                        font.weight: Font.Medium
                                        color: Theme.onSecondaryContainer
                                    }
                                }

                                MouseArea {
                                    id: openMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled: !root.busy
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.beginAuth(storeCard.storeId)
                                }
                            }

                            Rectangle {
                                width: Math.max(connectBtnRow.implicitWidth + Theme.spacingL * 1.4, connectButtonsRow.addingNow ? 104 : 88)
                                height: connectButtonsRow.btnH
                                clip: true
                                topLeftRadius: (root.localOnlyStores.includes(storeCard.storeId) || connectMouse.containsMouse || connectButtonsRow.addingNow) ? connectButtonsRow.outerR : connectButtonsRow.innerR
                                bottomLeftRadius: topLeftRadius
                                topRightRadius: connectButtonsRow.outerR
                                bottomRightRadius: connectButtonsRow.outerR
                                color: (connectButtonsRow.canConnect || connectButtonsRow.addingNow) ? Theme.primary : Theme.surfaceContainerHigh
                                opacity: (connectButtonsRow.canConnect || connectButtonsRow.addingNow) ? 1.0 : 0.6

                                Behavior on topLeftRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160 } }
                                Behavior on bottomLeftRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160 } }
                                Behavior on width { enabled: Theme.animationsEnabled; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                                Row {
                                    id: connectBtnRow
                                    anchors.centerIn: parent
                                    spacing: Theme.spacingXS

                                    DLoadingIndicator {
                                        anchors.verticalCenter: parent.verticalCenter
                                        visible: connectButtonsRow.addingNow
                                        width: 16
                                        height: 16
                                        size: 16
                                        color: Theme.onPrimary
                                    }

                                    DIcon {
                                        anchors.verticalCenter: parent.verticalCenter
                                        visible: !connectButtonsRow.addingNow
                                        name: "login"
                                        size: 16
                                        color: connectButtonsRow.canConnect ? Theme.onPrimary : Theme.surfaceVariantText
                                    }

                                    StyledText {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: connectButtonsRow.addingNow
                                            ? I18n.tr("Adding")
                                            : (storeCard.storeId === "ea" && codeField.text.trim() === ""
                                                ? I18n.tr("Use Local EA")
                                                : (storeCard.storeId === "ubisoft" && codeField.text.trim() === ""
                                                    ? I18n.tr("Use Local Ubisoft")
                                                    : (storeCard.storeId === "battlenet" && codeField.text.trim() === ""
                                                        ? (storeCard.modelData.toolInstalled ? I18n.tr("Connect Battle.net") : I18n.tr("Use Local Battle.net"))
                                                        : (codeField.text.trim() === "" && storeCard.storeId === "steam"
                                                            ? I18n.tr("Use Local Steam")
                                                            : (codeField.text.trim() === "" && storeCard.storeId === "epic"
                                                                ? I18n.tr("Use Local Epic")
                                                                : I18n.tr("Connect"))))))
                                        font.pixelSize: Theme.fontSizeSmall
                                        font.weight: Font.Medium
                                        color: (connectButtonsRow.canConnect || connectButtonsRow.addingNow) ? Theme.onPrimary : Theme.surfaceVariantText
                                    }
                                }

                                MouseArea {
                                    id: connectMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled: connectButtonsRow.canConnect && !connectButtonsRow.addingNow && !root.busy
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.login(storeCard.storeId, codeField.text)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
