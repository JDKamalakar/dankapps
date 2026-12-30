pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

Singleton {
    id: root

    property string message: ""
    property string actionLabel: ""
    property string iconName: ""
    property bool isError: false
    property var action: null
    property bool active: false

    function show(msg, opts) {
        opts = opts || {};
        const s = String(msg ?? "");
        message = s.length > 180 ? (s.slice(0, 177) + "…") : s;
        actionLabel = opts.actionLabel || "";
        isError = opts.error === true;
        iconName = opts.icon || (isError ? "error" : "check_circle");
        action = (typeof opts.action === "function") ? opts.action : null;
        active = true;
        timer.interval = opts.duration || (actionLabel !== "" ? 6000 : 2800);
        timer.restart();
    }

    function info(msg) {
        show(msg, { "icon": "check_circle", "error": false });
    }

    function showInfo(msg) {
        info(msg);
    }

    function showError(msg) {
        show(msg, { "duration": 5000, "icon": "error", "error": true });
    }

    function runAction() {
        const pending = action;
        dismiss();
        if (pending)
            pending();
    }

    function dismiss() {
        active = false;
        actionLabel = "";
        iconName = "";
        isError = false;
        action = null;
        timer.stop();
    }

    Timer {
        id: timer
        repeat: false
        onTriggered: root.dismiss()
    }
}
