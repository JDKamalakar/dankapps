pragma ComponentBehavior: Bound

import QtQuick
import qs.Common
import qs.DCommon.Widgets
import qs.Services
import qs.Widgets

// Playnite-Wrapped inspired animated library recap overlay with keyboard & controller support.
Item {
    id: root

    property bool opened: false
    property int slide: 0
    property int period: 0 // 0 = All Time, 1 = This Year, 2 = This Month
    readonly property var periodLabels: [I18n.tr("All Time"), I18n.tr("This Year"), I18n.tr("This Month")]
    readonly property int slideCount: 4

    function open() {
        slide = 0;
        opened = true;
        forceActiveFocus();
        SoundService.playEnterDetails();
    }

    function close() {
        opened = false;
        SoundService.playExitDetails();
    }

    function stepSlide(delta) {
        slide = (slide + delta + slideCount) % slideCount;
        SoundService.playNav();
    }

    readonly property var filteredGames: {
        const all = Games.games ?? [];
        if (period === 0)
            return all;
        const now = Date.now() / 1000;
        const cutoff = period === 1 ? (now - 365 * 86400) : (now - 30 * 86400);
        return all.filter(g => (g.lastPlayed || 0) >= cutoff);
    }

    readonly property int totalGames: filteredGames.length
    readonly property int installedGames: filteredGames.filter(g => !g.gone).length
    readonly property real totalHours: {
        let s = 0;
        for (const g of filteredGames)
            s += (g.playtime || 0);
        return Math.round((s / 3600) * 10) / 10;
    }
    readonly property int totalAchUnlocked: {
        let u = 0;
        for (const g of filteredGames)
            u += (g.achievementsUnlocked || 0);
        return u;
    }
    readonly property int totalAchTotal: {
        let t = 0;
        for (const g of filteredGames)
            t += (g.achievementsTotal || 0);
        return t;
    }
    readonly property int favCount: filteredGames.filter(g => g.favorite === true).length
    readonly property var topPlayed: {
        return [...filteredGames].filter(g => (g.playtime || 0) > 0).sort((a, b) => (b.playtime || 0) - (a.playtime || 0)).slice(0, 5);
    }
    readonly property var storeBreakdown: {
        const counts = {};
        for (const g of filteredGames) {
            const k = (g.launcher || "manual").split(":")[0];
            counts[k] = (counts[k] || 0) + 1;
        }
        return Object.entries(counts).map(([k, v]) => ({ "store": k, "count": v })).sort((a, b) => b.count - a.count).slice(0, 8);
    }
    readonly property int avgRating: {
        let sum = 0, cnt = 0;
        for (const g of filteredGames) {
            if ((g.rating || 0) > 0) {
                sum += g.rating;
                cnt++;
            }
        }
        return cnt > 0 ? Math.round(sum / cnt) : 0;
    }

    anchors.fill: parent
    visible: opacity > 0
    opacity: opened ? 1 : 0
    z: 250
    focus: opened

    Behavior on opacity { enabled: Theme.animationsEnabled; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

    Keys.onLeftPressed: event => { root.stepSlide(-1); event.accepted = true; }
    Keys.onRightPressed: event => { root.stepSlide(1); event.accepted = true; }
    Keys.onEscapePressed: event => { root.close(); event.accepted = true; }

    Rectangle {
        anchors.fill: parent
        color: Theme.withAlpha(Theme.hostSurface, 0.94)
    }

    Column {
        anchors.fill: parent
        anchors.margins: Theme.spacingXL * 2
        spacing: Theme.spacingL

        // Header + period chips + close
        Row {
            width: parent.width
            spacing: Theme.spacingM

            Column {
                spacing: 2
                StyledText {
                    text: I18n.tr("Home")
                    font.pixelSize: Theme.fontSizeLarge * 1.4
                    font.weight: Font.Bold
                    color: Theme.primary
                }
                StyledText {
                    text: root.periodLabels[root.period]
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceVariantText
                }
            }

            Item { width: Math.max(0, parent.width - 540); height: 1 }

            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.spacingXS
                Repeater {
                    model: root.periodLabels
                    DButton {
                        required property int index
                        required property string modelData
                        text: modelData
                        buttonHeight: 34
                        variant: root.period === index ? "filled" : "tonal"
                        onClicked: root.period = index
                    }
                }
            }
        }

        // Slide content container
        Item {
            width: parent.width
            height: parent.height - 140

            // Slide 0: Overview
            Row {
                visible: root.slide === 0
                anchors.centerIn: parent
                spacing: Theme.spacingL

                Repeater {
                    model: [
                        { "lbl": I18n.tr("Total Games"), "val": String(root.totalGames), "icon": "sports_esports" },
                        { "lbl": I18n.tr("Hours Played"), "val": root.totalHours + " h", "icon": "schedule" },
                        { "lbl": I18n.tr("Installed"), "val": String(root.installedGames), "icon": "download_done" },
                        { "lbl": I18n.tr("Avg Rating"), "val": root.avgRating > 0 ? (root.avgRating + "/100") : "—", "icon": "star" }
                    ]
                    Rectangle {
                        required property var modelData
                        width: 220
                        height: 170
                        radius: SettingsData.fsCornerRadius ?? 20
                        color: Theme.surfaceContainerHigh
                        border.width: 1
                        border.color: Theme.withAlpha(Theme.outlineVariant, 0.5)

                        Column {
                            anchors.centerIn: parent
                            spacing: Theme.spacingS
                            DIcon {
                                anchors.horizontalCenter: parent.horizontalCenter
                                name: modelData.icon
                                size: 32
                                color: Theme.primary
                            }
                            StyledText {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: modelData.val
                                font.pixelSize: 34
                                font.weight: Font.Bold
                                color: Theme.surfaceText
                            }
                            StyledText {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: modelData.lbl
                                font.pixelSize: Theme.fontSizeSmall
                                color: Theme.surfaceVariantText
                            }
                        }
                    }
                }
            }

            // Slide 1: Top 5 Most Played
            Column {
                visible: root.slide === 1
                anchors.centerIn: parent
                width: Math.min(parent.width, 760)
                spacing: Theme.spacingS

                StyledText {
                    text: I18n.tr("Top 5 Most Played")
                    font.pixelSize: Theme.fontSizeLarge
                    font.weight: Font.Bold
                    color: Theme.surfaceText
                }

                Repeater {
                    model: root.topPlayed
                    Rectangle {
                        required property int index
                        required property var modelData
                        width: parent.width
                        height: 68
                        radius: 14
                        color: Theme.surfaceContainerHigh
                        border.width: 1
                        border.color: Theme.withAlpha(Theme.outlineVariant, 0.45)

                        Row {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: Theme.spacingM

                            StyledText {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 28
                                text: "#" + (index + 1)
                                font.pixelSize: 20
                                font.weight: Font.Bold
                                color: index === 0 ? Theme.primary : Theme.surfaceVariantText
                            }
                            GameArt {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 34
                                height: 48
                                game: modelData
                                kind: "grid"
                            }
                            StyledText {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 230
                                text: modelData.name ?? ""
                                font.pixelSize: Theme.fontSizeMedium
                                font.weight: Font.DemiBold
                                color: Theme.surfaceText
                                elide: Text.ElideRight
                            }
                            StyledText {
                                anchors.verticalCenter: parent.verticalCenter
                                text: Games.playtime(modelData)
                                font.pixelSize: Theme.fontSizeMedium
                                font.weight: Font.Bold
                                color: Theme.primary
                            }
                        }
                    }
                }
            }

            // Slide 2: Platform Breakdown
            Column {
                visible: root.slide === 2
                anchors.centerIn: parent
                width: Math.min(parent.width, 720)
                spacing: Theme.spacingS

                StyledText {
                    text: I18n.tr("Library by Platform")
                    font.pixelSize: Theme.fontSizeLarge
                    font.weight: Font.Bold
                    color: Theme.surfaceText
                }

                Repeater {
                    model: root.storeBreakdown
                    Row {
                        required property var modelData
                        readonly property int maxC: root.storeBreakdown.length > 0 ? root.storeBreakdown[0].count : 1
                        width: parent.width
                        height: 36
                        spacing: Theme.spacingM

                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 110
                            text: modelData.store.toUpperCase()
                            font.weight: Font.DemiBold
                            color: Theme.surfaceText
                        }
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 190
                            height: 18
                            radius: 9
                            color: Theme.surfaceContainerHighest
                            Rectangle {
                                width: parent.width * Math.max(0.03, modelData.count / maxC)
                                height: parent.height
                                radius: 9
                                color: Theme.primary
                                Behavior on width { enabled: Theme.animationsEnabled; NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
                            }
                        }
                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 56
                            horizontalAlignment: Text.AlignRight
                            text: String(modelData.count)
                            font.weight: Font.Bold
                            color: Theme.surfaceVariantText
                        }
                    }
                }
            }

            // Slide 3: Achievements & Favorites
            Row {
                visible: root.slide === 3
                anchors.centerIn: parent
                spacing: Theme.spacingL

                Repeater {
                    model: [
                        { "lbl": I18n.tr("Achievements Unlocked"), "val": root.totalAchUnlocked + " / " + root.totalAchTotal, "icon": "emoji_events" },
                        { "lbl": I18n.tr("Favorites"), "val": String(root.favCount), "icon": "favorite" }
                    ]
                    Rectangle {
                        required property var modelData
                        width: 280
                        height: 170
                        radius: SettingsData.fsCornerRadius ?? 20
                        color: Theme.surfaceContainerHigh
                        border.width: 1
                        border.color: Theme.withAlpha(Theme.outlineVariant, 0.5)

                        Column {
                            anchors.centerIn: parent
                            spacing: Theme.spacingS
                            DIcon {
                                anchors.horizontalCenter: parent.horizontalCenter
                                name: modelData.icon
                                size: 34
                                color: Theme.primary
                            }
                            StyledText {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: modelData.val
                                font.pixelSize: 32
                                font.weight: Font.Bold
                                color: Theme.surfaceText
                            }
                            StyledText {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: modelData.lbl
                                font.pixelSize: Theme.fontSizeSmall
                                color: Theme.surfaceVariantText
                            }
                        }
                    }
                }
            }
        }

        // Slide navigation footer
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Theme.spacingM

            DButton {
                iconName: "chevron_left"
                text: I18n.tr("Prev")
                variant: "tonal"
                onClicked: root.stepSlide(-1)
            }
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8
                Repeater {
                    model: root.slideCount
                    Rectangle {
                        required property int index
                        width: root.slide === index ? 22 : 8
                        height: 8
                        radius: 4
                        color: root.slide === index ? Theme.primary : Theme.outlineVariant
                        Behavior on width { enabled: Theme.animationsEnabled; NumberAnimation { duration: 180 } }
                    }
                }
            }
            DButton {
                iconName: "chevron_right"
                text: I18n.tr("Next")
                variant: "tonal"
                onClicked: root.stepSlide(1)
            }
        }
    }
}
