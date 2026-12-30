pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Widgets
import qs.Common
import qs.DCommon.Settings as DSettings
import qs.DCommon.Widgets
import qs.Services

// Dedicated profile customization page with live preview and Solaris avatars/banners.
DSettings.SettingsPage {
    id: root

    function imgSrc(kind, val) {
        const s = val || "01.png";
        if (s.startsWith("/") || s.startsWith("file://"))
            return Paths.fileUrl(s);
        return Qt.resolvedUrl((kind === "avatar" ? "../../Assets/avatar/" : "../../Assets/profile/") + s);
    }

    function pickLocal(key) {
        Backend.call("dialog.open", { "title": I18n.tr("Choose image"), "filters": [{ "name": "Images", "patterns": ["*.png", "*.jpg", "*.jpeg", "*.webp"] }] }, res => {
            if (res && res.path)
                SettingsData.set(key, res.path);
        });
    }

    readonly property var avatars: [
        "00a.png","00b.png","00c.png","01.png","02.png","03.png","04.png","05.png",
        "06.png","07.png","08.png","09.png","10.png","11.png","12.png","13.png",
        "14.png","15.png","16.png","17.png","18.png","19.png","20.png","21.png",
        "22.png","23.png","24.png","25.png","26.png","27.png","28.png","29.png",
        "30.png","31.png","32.png","33.png","34.png","35.png","36.png","37.png",
        "38.png","39.png","40.png","41.png","42.png","43.png","44.png","45.png",
        "46.png","47.png"
    ]

    readonly property var banners: [
        "01.png","02.png","03.png","04.png","05.png","06.png","07.png","08.png",
        "09.png","10.png","11.png","12.png","13.png","14.png","15.png","16.png",
        "17.png","18.png","19.png","20.png","21.png","22.png","23.png","24.png",
        "25.png","26.png"
    ]

    DSettings.SettingsCard {
        title: I18n.tr("Profile Preview")
        iconName: "person"

        Item {
            width: parent.width
            height: 108

            Rectangle {
                anchors.centerIn: parent
                width: Math.min(parent.width - Theme.spacingL * 2, 340)
                height: 82
                topLeftRadius: height / 2
                bottomLeftRadius: height / 2
                topRightRadius: Theme.cornerRadiusM
                bottomRightRadius: Theme.cornerRadiusM
                clip: true
                color: Theme.surfaceContainerHigh
                border.width: 1
                border.color: Theme.withAlpha(Theme.outlineVariant, 0.5)

                Image {
                    anchors.fill: parent
                    source: root.imgSrc("banner", SettingsData.profileBanner)
                    fillMode: Image.PreserveAspectCrop
                    opacity: 0.78
                }

                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: Theme.withAlpha("#000000", 0.55) }
                        GradientStop { position: 1.0; color: Theme.withAlpha("#000000", 0.16) }
                    }
                }

                Row {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: Theme.spacingL
                    spacing: Theme.spacingM

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 66
                        height: 66
                        radius: 33
                        clip: true
                        color: Theme.surfaceContainerHighest
                        border.width: 2
                        border.color: Theme.withAlpha("#ffffff", 0.4)

                        Image {
                            anchors.fill: parent
                            source: root.imgSrc("avatar", SettingsData.profileAvatar)
                            fillMode: Image.PreserveAspectCrop
                        }
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 3

                        StyledText {
                            text: SettingsData.profileName || I18n.tr("Player")
                            font.pixelSize: Theme.fontSizeLarge
                            font.weight: Font.Bold
                            color: "#ffffff"
                        }

                        Rectangle {
                            visible: (SettingsData.profileBadge || "") !== ""
                            width: pvBadge.implicitWidth + 10
                            height: 18
                            radius: 5
                            color: Theme.withAlpha("#000000", 0.5)

                            StyledText {
                                id: pvBadge
                                anchors.centerIn: parent
                                text: SettingsData.profileBadge
                                font.pixelSize: 10
                                font.weight: Font.Bold
                                color: "#efefef"
                            }
                        }
                    }
                }
            }
        }

        DSettings.SettingsRow {
            iconName: "badge"
            title: I18n.tr("Display name")
            subtitle: I18n.tr("Shown in the fullscreen bar and sidebar")
            DTextField {
                width: 200
                text: SettingsData.profileName
                placeholderText: I18n.tr("Player")
                onTextChanged: SettingsData.set("profileName", text)
            }
        }

        DSettings.SettingsRow {
            iconName: "workspace_premium"
            title: I18n.tr("Badge")
            subtitle: I18n.tr("Short label under your name (leave empty to hide)")
            DTextField {
                width: 120
                text: SettingsData.profileBadge
                placeholderText: I18n.tr("PRO")
                onTextChanged: SettingsData.set("profileBadge", text)
            }
        }
    }

    DSettings.SettingsCard {
        title: I18n.tr("Avatar")
        iconName: "face"

        DButton {
            text: I18n.tr("Choose local avatar image…")
            iconName: "folder_open"
            variant: "tonal"
            onClicked: root.pickLocal("profileAvatar")
        }

        Flow {
            width: parent.width
            spacing: Theme.spacingS

            Repeater {
                model: root.avatars

                Item {
                    required property string modelData
                    readonly property bool picked: SettingsData.profileAvatar === modelData
                    width: 68
                    height: 68
                    activeFocusOnTab: true
                    scale: activeFocus ? 1.06 : 1.0
                    Behavior on scale { enabled: Theme.animationsEnabled; NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }

                    Keys.onReturnPressed: event => { SettingsData.set("profileAvatar", modelData); event.accepted = true; }
                    Keys.onSpacePressed: event => { SettingsData.set("profileAvatar", modelData); event.accepted = true; }

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: -Theme.currentRingRoom
                        radius: (width) / 2
                        color: "transparent"
                        border.width: Theme.currentRingWidth
                        border.color: parent.activeFocus ? Theme.focusRingColor : Theme.primary
                        visible: parent.activeFocus || parent.picked
                    }

                    ClippingRectangle {
                        anchors.fill: parent
                        radius: width / 2
                        color: Theme.surfaceContainerHighest

                        Image {
                            anchors.fill: parent
                            source: Qt.resolvedUrl("../../Assets/avatar/" + parent.parent.modelData)
                            fillMode: Image.PreserveAspectCrop
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: SettingsData.set("profileAvatar", parent.modelData)
                    }
                }
            }
        }
    }

    DSettings.SettingsCard {
        title: I18n.tr("Background Banner")
        iconName: "wallpaper"

        DButton {
            text: I18n.tr("Choose local banner image…")
            iconName: "folder_open"
            variant: "tonal"
            onClicked: root.pickLocal("profileBanner")
        }

        Flow {
            width: parent.width
            spacing: Theme.spacingS

            Repeater {
                model: root.banners

                Item {
                    required property string modelData
                    readonly property bool picked: SettingsData.profileBanner === modelData
                    width: 136
                    height: 56
                    activeFocusOnTab: true
                    scale: activeFocus ? 1.04 : 1.0
                    Behavior on scale { enabled: Theme.animationsEnabled; NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }

                    Keys.onReturnPressed: event => { SettingsData.set("profileBanner", modelData); event.accepted = true; }
                    Keys.onSpacePressed: event => { SettingsData.set("profileBanner", modelData); event.accepted = true; }

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: -Theme.currentRingRoom
                        radius: Theme.cornerRadiusL + Theme.currentRingRoom
                        color: "transparent"
                        border.width: Theme.currentRingWidth
                        border.color: parent.activeFocus ? Theme.focusRingColor : Theme.primary
                        visible: parent.activeFocus || parent.picked
                    }

                    ClippingRectangle {
                        anchors.fill: parent
                        radius: Theme.cornerRadiusL
                        color: Theme.surfaceContainerHighest

                        Image {
                            anchors.fill: parent
                            source: Qt.resolvedUrl("../../Assets/profile/" + parent.parent.modelData)
                            fillMode: Image.PreserveAspectCrop
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: SettingsData.set("profileBanner", parent.modelData)
                    }
                }
            }
        }
    }
}
