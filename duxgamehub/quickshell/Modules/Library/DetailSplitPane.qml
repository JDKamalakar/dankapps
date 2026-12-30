pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Widgets
import qs.Common
import qs.DCommon.Widgets
import qs.Services
import qs.Widgets

// Right-side split-view detail panel (matching the original DUX Game Hub design).
Rectangle {
    id: root

    property var game: null
    property var held: null
    property var requestedDetails: ({})
    readonly property bool windows: Games.isWindows(held)
    readonly property bool ownGame: !!held && !held.launcher
    readonly property bool isSteam: !!held && typeof held.launcher === "string" && held.launcher.startsWith("steam:")

    signal closeRequested
    signal editRequested(var game)
    signal savesRequested(var game)
    signal fullDetailsRequested(string id)
    signal menuRequested(var game, Item from)

    onGameChanged: {
        if (!game)
            return;
        held = game;
        // Lazily fetch full Steam metadata + cover/hero/logo artwork if missing.
        if (typeof game.launcher === "string" && game.launcher.startsWith("steam:")) {
            const missing = !game.description || !(game.art && game.art.grid && game.art.hero);
            if (missing && !requestedDetails[game.id]) {
                const next = Object.assign({}, requestedDetails);
                next[game.id] = true;
                requestedDetails = next;
                Backend.call("games.fetchDetails", { "id": game.id }, null);
            }
        }
    }

    onWindowsChanged: {
        if (windows)
            Runners.refresh();
    }

    color: Theme.withAlpha(Theme.surfaceContainerHigh, Math.min(0.82, Theme.floatingWindowTransparency))
    radius: Theme.groupedListOuterRadius ?? 16
    border.width: 1
    border.color: Theme.outlineMedium ?? Theme.outlineVariant
    clip: true

    readonly property string about: {
        if (!held)
            return "";
        const parts = [];
        if (held.launcher)
            parts.push(Games.launcherName(held));
        if (!held.launcher || windows)
            parts.push(windows ? I18n.tr("Windows") : I18n.tr("Linux"));
        else if (windows)
            parts.push(Runners.nameFor(held));
        return parts.join(" · ");
    }

    DFlickable {
        anchors.fill: parent
        contentWidth: width
        contentHeight: contentCol.implicitHeight + Theme.spacingXL
        clip: true

        Column {
            id: contentCol
            width: parent.width
            spacing: Theme.spacingM

            // Hero artwork header
            Item {
                width: parent.width
                height: Math.round(width * 0.56)
                clip: true

                GameArt {
                    anchors.fill: parent
                    game: root.held
                    kind: (root.held?.art?.hero) ? "hero" : "grid"
                }

                // Bottom fade into panel surface
                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: parent.height * 0.72
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "transparent" }
                        GradientStop { position: 1.0; color: root.color }
                    }
                }

                // Top-right Close action
                DActionButton {
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.margins: Theme.spacingS
                    buttonSize: Theme.buttonHeightXS
                    iconName: "close"
                    iconColor: Theme.surfaceText
                    backgroundColor: Theme.withAlpha(Theme.hostSurface, 0.7)
                    tooltipText: I18n.tr("Close details (F9)")
                    onClicked: root.closeRequested()
                }

                // Overlapping poster + title + platform
                Row {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.leftMargin: Theme.spacingM
                    anchors.rightMargin: Theme.spacingM
                    spacing: Theme.spacingM

                    ClippingRectangle {
                        width: 68
                        height: 102
                        radius: Theme.cornerRadiusM
                        color: Theme.surfaceContainerHigh
                        border.width: 1
                        border.color: Theme.withAlpha(Theme.outlineVariant, 0.6)

                        GameArt {
                            anchors.fill: parent
                            game: root.held
                            kind: "grid"
                        }
                    }

                    Column {
                        anchors.bottom: parent.bottom
                        width: parent.width - 68 - Theme.spacingM
                        spacing: Theme.spacingXXS

                        StyledText {
                            width: parent.width
                            text: root.held?.name ?? ""
                            font.pixelSize: Theme.fontSizeLarge
                            font.weight: Font.DemiBold
                            color: Theme.surfaceText
                            wrapMode: Text.Wrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                        }

                        Row {
                            spacing: Theme.spacingXS

                            PlatformLogo {
                                anchors.verticalCenter: parent.verticalCenter
                                game: root.held
                                size: 15
                                color: Theme.surfaceVariantText
                            }

                            StyledText {
                                anchors.verticalCenter: parent.verticalCenter
                                text: root.about
                                font.pixelSize: Theme.fontSizeSmall
                                color: Theme.surfaceVariantText
                            }
                        }
                    }
                }
            }

            // Primary Play button + secondary grouped action icons
            Column {
                width: parent.width - Theme.spacingM * 2
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Theme.spacingS

                PlayButton {
                    width: parent.width
                    focusPolicy: Qt.TabFocus
                    game: root.held
                }

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: Theme.groupedListGap ?? 4

                    readonly property real outerR: height / 2
                    readonly property real innerR: 6

                    Rectangle {
                        width: 40; height: 36
                        topLeftRadius: parent.outerR; bottomLeftRadius: parent.outerR
                        topRightRadius: favMouse.containsMouse ? parent.outerR : parent.innerR
                        bottomRightRadius: favMouse.containsMouse ? parent.outerR : parent.innerR
                        color: root.held?.favorite ? Theme.withAlpha(Theme.primary, 0.22) : Theme.surfaceContainerHigh
                        Behavior on topRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160 } }
                        Behavior on bottomRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160 } }
                        DIcon { anchors.centerIn: parent; name: "favorite"; filled: root.held?.favorite === true; size: 18; color: root.held?.favorite ? Theme.primary : Theme.surfaceText }
                        DTooltipHost { anchors.fill: parent; text: root.held?.favorite ? I18n.tr("Remove from favorites") : I18n.tr("Add to favorites") }
                        MouseArea { id: favMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (root.held) Games.setFavorite(root.held, !root.held.favorite) }
                    }

                    Rectangle {
                        width: 40; height: 36
                        topLeftRadius: editMouse.containsMouse ? parent.outerR : parent.innerR
                        bottomLeftRadius: editMouse.containsMouse ? parent.outerR : parent.innerR
                        topRightRadius: editMouse.containsMouse ? parent.outerR : parent.innerR
                        bottomRightRadius: editMouse.containsMouse ? parent.outerR : parent.innerR
                        color: editMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh
                        Behavior on topLeftRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160 } }
                        Behavior on topRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160 } }
                        Behavior on bottomLeftRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160 } }
                        Behavior on bottomRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160 } }
                        DIcon { anchors.centerIn: parent; name: "edit"; size: 18; color: Theme.surfaceText }
                        DTooltipHost { anchors.fill: parent; text: I18n.tr("Edit (F2)") }
                        MouseArea { id: editMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (root.held) root.editRequested(root.held) }
                    }

                    Rectangle {
                        visible: root.ownGame
                        width: 40; height: 36
                        topLeftRadius: savesMouse.containsMouse ? parent.outerR : parent.innerR
                        bottomLeftRadius: savesMouse.containsMouse ? parent.outerR : parent.innerR
                        topRightRadius: savesMouse.containsMouse ? parent.outerR : parent.innerR
                        bottomRightRadius: savesMouse.containsMouse ? parent.outerR : parent.innerR
                        color: savesMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh
                        Behavior on topLeftRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160 } }
                        Behavior on topRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160 } }
                        Behavior on bottomLeftRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160 } }
                        Behavior on bottomRightRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160 } }
                        DIcon { anchors.centerIn: parent; name: "save"; size: 18; color: Theme.surfaceText }
                        DTooltipHost { anchors.fill: parent; text: I18n.tr("Saves") }
                        MouseArea { id: savesMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (root.held) root.savesRequested(root.held) }
                    }

                    Rectangle {
                        id: moreBtn
                        width: 40; height: 36
                        topLeftRadius: moreMouse.containsMouse ? parent.outerR : parent.innerR
                        bottomLeftRadius: moreMouse.containsMouse ? parent.outerR : parent.innerR
                        topRightRadius: parent.outerR; bottomRightRadius: parent.outerR
                        color: moreMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh
                        Behavior on topLeftRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160 } }
                        Behavior on bottomLeftRadius { enabled: Theme.animationsEnabled; NumberAnimation { duration: 160 } }
                        DIcon { anchors.centerIn: parent; name: "more_vert"; size: 18; color: Theme.surfaceText }
                        DTooltipHost { anchors.fill: parent; text: I18n.tr("More") }
                        MouseArea { id: moreMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (root.held) root.menuRequested(root.held, moreBtn) }
                    }
                }
            }

            // Stats card (Playtime / Last played)
            Rectangle {
                width: parent.width - Theme.spacingM * 2
                anchors.horizontalCenter: parent.horizontalCenter
                height: statsRow.implicitHeight + Theme.spacingM * 2
                radius: Theme.cornerRadiusL
                color: Theme.surfaceContainerHigh

                Row {
                    id: statsRow
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.margins: Theme.spacingM
                    spacing: Theme.spacingM

                    Column {
                        width: (parent.width - Theme.spacingM) / 2
                        spacing: 2
                        StyledText {
                            text: I18n.tr("Playtime")
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.surfaceVariantText
                        }
                        StyledText {
                            text: root.held ? Games.playtime(root.held) : "—"
                            font.pixelSize: Theme.fontSizeMedium
                            font.weight: Font.Medium
                            color: Theme.surfaceText
                        }
                    }

                    Column {
                        width: (parent.width - Theme.spacingM) / 2
                        spacing: 2
                        StyledText {
                            text: I18n.tr("Last played")
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.surfaceVariantText
                        }
                        StyledText {
                            text: root.held ? Games.lastPlayed(root.held) : "—"
                            font.pixelSize: Theme.fontSizeMedium
                            font.weight: Font.Medium
                            color: Theme.surfaceText
                            elide: Text.ElideRight
                            width: parent.width
                        }
                    }
                }
            }

            // Genres chips
            Flow {
                visible: (root.held?.genres?.length ?? 0) > 0
                width: parent.width - Theme.spacingM * 2
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Theme.spacingXS

                Repeater {
                    model: root.held?.genres ?? []

                    Rectangle {
                        required property string modelData
                        width: genreTxt.implicitWidth + Theme.spacingM * 1.4
                        height: 26
                        radius: 13
                        color: Theme.withAlpha(Theme.primary, Theme.tonalTintAlpha)

                        StyledText {
                            id: genreTxt
                            anchors.centerIn: parent
                            text: parent.modelData
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.primary
                        }
                    }
                }
            }

            // Description
            StyledText {
                visible: !!root.held?.description
                width: parent.width - Theme.spacingM * 2
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.held?.description ?? ""
                font.pixelSize: Theme.fontSizeMedium
                color: Theme.surfaceVariantText
                wrapMode: Text.WordWrap
                lineHeight: 1.25
            }

            // Metadata details card (Developer, Publisher, Release Date, Collections)
            Rectangle {
                visible: !!(root.held?.developer || root.held?.publisher || root.held?.releaseDate || (root.held?.collections?.length ?? 0) > 0)
                width: parent.width - Theme.spacingM * 2
                anchors.horizontalCenter: parent.horizontalCenter
                height: metaCol.implicitHeight + Theme.spacingM * 2
                radius: Theme.cornerRadiusL
                color: Theme.surfaceContainerHigh

                Column {
                    id: metaCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.margins: Theme.spacingM
                    spacing: Theme.spacingS

                    Repeater {
                        model: {
                            const rows = [];
                            if (root.held?.developer)
                                rows.push([I18n.tr("Developer"), root.held.developer]);
                            if (root.held?.publisher)
                                rows.push([I18n.tr("Publisher"), root.held.publisher]);
                            if (root.held?.releaseDate)
                                rows.push([I18n.tr("Release date"), root.held.releaseDate]);
                            if ((root.held?.collections?.length ?? 0) > 0)
                                rows.push([I18n.tr("Collections"), root.held.collections.join(", ")]);
                            return rows;
                        }

                        Column {
                            required property var modelData
                            width: metaCol.width
                            spacing: 2

                            StyledText {
                                text: modelData[0]
                                font.pixelSize: Theme.fontSizeSmall
                                color: Theme.surfaceVariantText
                            }
                            StyledText {
                                width: parent.width
                                text: modelData[1]
                                font.pixelSize: Theme.fontSizeMedium
                                color: Theme.surfaceText
                                wrapMode: Text.WordWrap
                            }
                        }
                    }
                }
            }
        }
    }
}
