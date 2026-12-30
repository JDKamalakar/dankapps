import QtQuick
import QtQuick.Effects
import qs.Common
import qs.DCommon.Common as DC
import qs.DCommon.Widgets
import qs.Services

Item {
    id: root

    property var game: null
    property real size: Theme.iconSizeSmall
    property color color: Theme.surfaceText
    readonly property bool windows: Games.isWindows(game)
    readonly property string sourceKey: ((game && (game.source || game.launcher || "")) || "").toLowerCase()
    readonly property string storeIconUrl: {
        const s = sourceKey;
        const base = "../Assets/logos/";
        if (s.includes("steam")) return Qt.resolvedUrl(base + "steam.png").toString();
        if (s.includes("gog")) return Qt.resolvedUrl(base + "gog.png").toString();
        if (s.includes("epic") || s.includes("legendary")) return Qt.resolvedUrl(base + "epic.png").toString();
        if (s.includes("itch")) return Qt.resolvedUrl(base + "itchio.png").toString();
        if (s.includes("humble")) return Qt.resolvedUrl(base + "humble.png").toString();
        if (s.includes("battle")) return Qt.resolvedUrl(base + "battlenet.png").toString();
        if (s.includes("playstation") || s.includes("psn")) return Qt.resolvedUrl(base + "playstation.png").toString();
        if (s.includes("xbox")) return Qt.resolvedUrl(base + "xbox.png").toString();
        if (s.includes("ubisoft")) return Qt.resolvedUrl(base + "ubisoft.png").toString();
        if (s.includes("rockstar")) return Qt.resolvedUrl(base + "rockstar.png").toString();
        if (s.includes("prime") || s.includes("luna") || s.includes("amazon")) return Qt.resolvedUrl(base + "amazon.png").toString();
        if (s.includes("ea") || s.includes("origin")) return Qt.resolvedUrl(base + "ea.png").toString();
        return "";
    }

    implicitWidth: size
    implicitHeight: size
    width: size
    height: size
    Accessible.role: Accessible.Graphic
    Accessible.name: windows ? I18n.tr("Windows game") : I18n.tr("Linux game")

    Image {
        id: storeImg
        anchors.fill: parent
        source: root.storeIconUrl
        sourceSize: Qt.size(Math.max(16, root.size * 2), Math.max(16, root.size * 2))
        fillMode: Image.PreserveAspectFit
        smooth: true
        visible: false
    }

    MultiEffect {
        anchors.fill: storeImg
        source: storeImg
        colorization: 1.0
        colorizationColor: root.color
        visible: root.storeIconUrl !== ""
    }

    StyledText {
        anchors.centerIn: parent
        visible: root.storeIconUrl === ""
        text: root.windows ? "\uf17a" : "\uf17c"
        color: root.color
        font.family: DC.Fonts.nerd
        font.pixelSize: root.size
        wrapMode: Text.NoWrap
    }
}
