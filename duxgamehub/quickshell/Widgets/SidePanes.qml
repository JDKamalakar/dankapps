pragma ComponentBehavior: Bound

import QtQuick
import qs.Common
import qs.DCommon.Widgets
import qs.Services

// Tabs at the side of a wide dialog and what the current one shows. They go on top when there is no room.
Item {
    id: root

    // Each has a key and what a SideTab shows.
    property var tabs: []
    property string current: ""
    property bool framed: true
    property bool segmented: false
    property bool fillHeader: false
    property real sideWidth: 210
    // Items above the tabs, only while there is room.
    property alias header: top.data
    property alias paneFooter: footer.data
    default property alias content: paneBody.data
    readonly property bool wide: width > 640
    readonly property real paneContentHeight: paneBody.height
    readonly property real tabSpacing: segmented ? 4 : Theme.spacingXS
    readonly property real tabHeight: tabs[0]?.detail ? 64 : (segmented ? 54 : 44)
    readonly property real tabsTotalHeight: tabs.length > 0 ? tabs.length * tabHeight + Math.max(0, tabs.length - 1) * tabSpacing : 0
    // What the header can take while all tabs stay in view, with or without the gamepad's hints.
    readonly property real headerRoom: height - tabsTotalHeight - Theme.spacingM - (hints.visible ? hintRoom : 0)
    readonly property real hintRoom: Theme.fontSizeSmall * 2 + Theme.spacingS

    signal picked(string key)

    width: parent?.width ?? 0

    Item {
        id: top

        width: side.width
        height: visible ? (root.fillHeader ? Math.max(0, root.headerRoom) : children[0].height) : 0
        visible: root.wide && children.length > 0
    }

    DListView {
        id: side

        y: root.fillHeader && root.wide ? Math.max(0, root.height - (hints.visible ? root.hintRoom : 0) - root.tabsTotalHeight) : (top.height > 0 ? top.height + Theme.spacingM : 0)
        width: root.wide ? root.sideWidth : parent.width
        height: root.wide ? (root.fillHeader ? root.tabsTotalHeight : parent.height - y - (hints.visible ? root.hintRoom : 0)) : contentItem.childrenRect.height
        orientation: root.wide ? ListView.Vertical : ListView.Horizontal
        spacing: root.tabSpacing
        clip: !root.segmented
        model: root.tabs.length
        currentIndex: root.tabs.findIndex(tab => tab.key === root.current)

        delegate: SideTab {
            required property int index
            readonly property var tab: root.tabs[index] ?? ({})

            width: root.wide ? side.width : 180
            label: tab.label ?? ""
            detail: tab.detail ?? ""
            iconName: tab.icon ?? ""
            image: tab.image ?? ""
            cropImage: tab.cropImage === true
            accented: tab.accented === true
            failed: tab.failed === true
            segmented: root.segmented
            segmentIndex: index
            segmentCount: root.tabs.length
            vertical: root.wide
            hintButton: tab.hintButton ?? ""
            hintKey: tab.hintKey ?? ""
            current: tab.key === root.current
            onClicked: root.picked(tab.key)
            onActiveFocusChanged: {
                if (activeFocus)
                    side.positionViewAtIndex(index, ListView.Contain);
            }
        }
    }

    Row {
        id: hints

        anchors.left: parent.left
        anchors.leftMargin: Theme.spacingM
        anchors.bottom: parent.bottom
        spacing: Theme.spacingS
        visible: Gamepad.hinting && root.wide && root.tabs.length > 1 && !root.tabs.some(t => !!t.hintButton)

        PadButton {
            button: "previous"
        }

        PadButton {
            button: "next"
        }
    }

    Rectangle {
        id: pane

        anchors.top: root.wide ? parent.top : side.bottom
        anchors.topMargin: root.wide ? 0 : Theme.spacingS
        anchors.bottom: parent.bottom
        anchors.left: root.wide ? side.right : parent.left
        anchors.leftMargin: root.wide ? Theme.spacingL : 0
        anchors.right: parent.right
        radius: Theme.cornerRadiusXL
        color: root.framed ? Theme.floatingWindowNestedSurface : "transparent"

        Item {
            id: paneBody
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: footer.visible ? footer.top : parent.bottom
            anchors.bottomMargin: footer.visible ? Theme.spacingM : 0
        }

        Item {
            id: footer
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: visible ? childrenRect.height : 0
            visible: children.length > 0
        }
    }
}
