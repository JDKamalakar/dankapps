pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.Common
import qs.Services

Singleton {
    id: root

    property bool hasKey: false
    property bool busy: false
    property int done: 0
    property int total: 0

    Component.onCompleted: Backend.subscribe("art", state => {
        const finished = root.busy && !state.busy;
        root.hasKey = state.hasKey === true;
        root.busy = state.busy === true;
        root.done = state.done || 0;
        root.total = state.total || 0;
        if (!finished)
            return;
        if (state.error)
            ToastService.show(state.error, {
                "duration": 6000
            });
        else if (state.missed?.length > 0) {
            const msg = state.missed.length > 3
                ? I18n.tr("No artwork found for %1 items").arg(state.missed.length)
                : I18n.tr("No artwork found for %1").arg(state.missed.join(", "));
            ToastService.show(msg, {
                "duration": 5000
            });
        }
    })
}
