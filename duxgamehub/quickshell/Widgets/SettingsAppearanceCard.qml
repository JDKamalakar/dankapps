pragma ComponentBehavior: Bound

import QtQuick
import qs.Common
import qs.DCommon.Common as DC
import qs.DCommon.FileBrowser
import qs.DCommon.Widgets
import qs.DCommon.Settings as DCommonSettings
import qs.Services
import qs.Widgets

Column {
    id: root

    width: parent ? parent.width : 0
    spacing: SettingsMetrics.cardGap

    readonly property var colorSourceOptions: [
        { label: "Auto", value: "auto" },
        { label: "Preset", value: "preset" },
        { label: "Custom", value: "custom" }
    ]

    readonly property var densityOptions: [
        { label: "Spacious", value: "spacious" },
        { label: "Comfortable", value: "comfortable" },
        { label: "Compact", value: "compact" },
        { label: "Dense", value: "dense" }
    ]

    readonly property var fontSourceOptions: [
        { label: "Auto", value: "auto" },
        { label: "System", value: "system" },
        { label: "Custom", value: "custom" }
    ]

    readonly property var motionDurationOptions: [
        { label: "Off", value: -1 },
        { label: "Shorter", value: 0 },
        { label: "Short", value: 1 },
        { label: "Medium", value: 2 },
        { label: "Long", value: 3 },
        { label: "Longer", value: 4 }
    ]

    Loader {
        id: customThemeDialogLoader
        active: false
        sourceComponent: FileBrowserModal {
            parentModal: root.Window.window
            browserTitle: "Select Custom Theme JSON"
            browserIcon: "palette"
            bucket: "theme"
            fileExtensions: ["*.json"]
            startPath: SettingsData.customThemeFile || ""
            onFileSelected: path => {
                if (path && path.trim() !== "")
                    SettingsData.customThemeFile = path.trim();
                close();
            }
        }
    }

    // 1. Theme Card
    SettingsCard {
        title: "Theme"
        iconName: "palette"

        SettingsButtonGroupRow {
            iconName: "dark_mode"
            text: "Theme mode"
            description: {
                switch (SettingsData.themeMode) {
                case "light": return "Always use the light theme.";
                case "dark": return "Always use the dark theme.";
                default: return "Following the system color scheme (" + (Theme.isLightMode ? "light" : "dark") + ").";
                }
            }
            model: ["Auto", "Light", "Dark"]
            currentIndex: {
                switch (SettingsData.themeMode) {
                case "light": return 1;
                case "dark": return 2;
                default: return 0;
                }
            }
            onSelectionChanged: (idx, sel) => {
                if (sel) {
                    const modes = ["auto", "light", "dark"];
                    SettingsData.themeMode = modes[idx];
                }
            }
        }

        SettingsButtonGroupRow {
            iconName: "format_color_fill"
            text: "Color source"
            description: {
                switch (SettingsData.colorSource) {
                case "preset": return "Use a bundled color palette.";
                case "custom": return "Load colors from your own theme file.";
                default: return "Follow Dux Shell colors, falling back to a preset.";
                }
            }
            model: ["Auto", "Preset", "Custom"]
            currentIndex: {
                switch (SettingsData.colorSource) {
                case "preset": return 1;
                case "custom": return 2;
                default: return 0;
                }
            }
            onSelectionChanged: (idx, sel) => {
                if (sel) {
                    const sources = ["auto", "preset", "custom"];
                    SettingsData.colorSource = sources[idx];
                }
            }
        }

        SettingsRow {
            shown: SettingsData.colorSource === "auto"
            iconName: Theme.dmsColorsAvailable ? "check_circle" : "info"
            iconColor: Theme.dmsColorsAvailable ? Theme.success : Theme.surfaceVariantText
            title: Theme.dmsColorsAvailable ? "Using Dux Shell dynamic colors." : "Dux Shell not detected, using the " + Theme.presetLabel(SettingsData.presetTheme) + " preset."
        }

        SettingsRow {
            shown: SettingsData.colorSource === "preset"
            iconName: "palette"
            title: "Palette: " + Theme.presetLabel(SettingsData.presetTheme)
            body: Flow {
                width: parent.width
                spacing: Theme.spacingS

                Repeater {
                    model: Theme.presetNames()

                    Rectangle {
                        id: swatch
                        required property string modelData
                        readonly property bool active: SettingsData.presetTheme === modelData

                        width: Theme.avatarSize
                        height: Theme.avatarSize
                        radius: Theme.fullRadius(width, height)
                        color: Theme.presetColors(modelData).primary

                        DIcon {
                            anchors.centerIn: parent
                            name: "check"
                            size: Theme.iconSizeSmall
                            color: Theme.presetColors(swatch.modelData).primaryText
                            visible: swatch.active
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: SettingsData.presetTheme = swatch.modelData
                        }
                    }
                }
            }
        }

        SettingsRow {
            shown: SettingsData.colorSource === "custom"
            clickable: true
            iconName: "folder_open"
            title: SettingsData.customThemeFile ? SettingsData.customThemeFile.split("/").pop() : "No theme file selected"
            subtitle: {
                if (!SettingsData.customThemeFile)
                    return "Choose a JSON color theme file.";
                if (Theme.customThemeLoaded)
                    return SettingsData.customThemeFile;
                return "Could not read that file, expected a JSON color theme.";
            }
            subtitleColor: (SettingsData.customThemeFile && !Theme.customThemeLoaded) ? Theme.error : Theme.surfaceVariantText
            showChevron: true
            onClicked: {
                if (DC.Host.files) {
                    customThemeDialogLoader.active = true;
                    customThemeDialogLoader.item.open();
                } else {
                    const current = SettingsData.customThemeFile || "";
                    const dir = current ? current.slice(0, current.lastIndexOf("/")) : "";
                    Games.call("dialog.open", {
                        "title": "Select Custom Theme JSON",
                        "dir": dir
                    }, result => {
                        if (result && result.path && result.path.trim() !== "")
                            SettingsData.customThemeFile = result.path.trim();
                    });
                }
            }
        }
    }

    // 2. Shape Card
    SettingsCard {
        title: "Shape"
        iconName: "rounded_corner"

        SettingsSliderRow {
            iconName: "rounded_corner"
            text: "Radius strength"
            description: "50 is the Material default."
            minimumLabel: "Square"
            value: SettingsData.radiusStrength
            minimum: 0
            maximum: 100
            settingKey: "radiusStrength"
            onSliderValueChanged: newValue => SettingsData.radiusStrength = newValue
        }
    }

    // 3. Density Card
    SettingsCard {
        title: "Density"
        iconName: "density_medium"

        SettingsButtonGroupRow {
            iconName: "density_medium"
            text: "Interface density"
            description: "Interface layout density and spacing."
            model: ["Spacious", "Comfortable", "Compact", "Dense"]
            currentIndex: {
                switch (SettingsData.density) {
                case "spacious": return 0;
                case "compact": return 2;
                case "dense": return 3;
                default: return 1;
                }
            }
            onSelectionChanged: (idx, sel) => {
                if (sel) {
                    const dens = ["spacious", "comfortable", "compact", "dense"];
                    if (typeof SettingsData.setDensity === "function") {
                        SettingsData.setDensity(dens[idx]);
                    } else {
                        SettingsData.density = dens[idx];
                    }
                }
            }
        }
    }

    // 4. Typography Card
    SettingsCard {
        title: "Typography"
        iconName: "text_fields"

        SettingsButtonGroupRow {
            iconName: "font_download"
            text: "Font source"
            description: "Choose system default, Qt system font, or custom."
            model: ["Auto", "System", "Custom"]
            currentIndex: {
                switch (SettingsData.fontSource) {
                case "system": return 1;
                case "custom": return 2;
                default: return 0;
                }
            }
            onSelectionChanged: (idx, sel) => {
                if (sel) {
                    const src = ["auto", "system", "custom"];
                    SettingsData.fontSource = src[idx];
                }
            }
        }

        SettingsRow {
            shown: SettingsData.fontSource === "auto" && !Theme.dmsColorsAvailable
            iconName: "info"
            iconColor: Theme.surfaceVariantText
            title: "Dux Shell not detected, using " + Theme.fontFamily + "."
        }

        SettingsDropdownRow {
            id: fontFamilyRow
            shown: SettingsData.fontSource === "custom"
            iconName: "title"
            text: "Family"
            enableFuzzySearch: true
            options: ["Default"]
            currentValue: SettingsData.fontFamily || "Default"
            onValueChanged: val => SettingsData.fontFamily = (val === "Default" ? "" : val)
            Component.onCompleted: Qt.callLater(() => fontFamilyRow.options = ["Default"].concat(DC.Fonts.selectableFamilies(Theme.defaultFontFamily)))
        }

        SettingsDropdownRow {
            id: monoFontFamilyRow
            shown: SettingsData.fontSource === "custom"
            iconName: "code"
            text: "Monospace family"
            enableFuzzySearch: true
            options: ["Default"]
            currentValue: SettingsData.monoFontFamily || "Default"
            onValueChanged: val => SettingsData.monoFontFamily = (val === "Default" ? "" : val)
            Component.onCompleted: Qt.callLater(() => monoFontFamilyRow.options = ["Default"].concat(DC.Fonts.selectableFamilies(Theme.defaultMonoFontFamily)))
        }

        SettingsDropdownRow {
            id: displayFontFamilyRow
            shown: SettingsData.fontSource === "custom"
            iconName: "text_format"
            text: "Display family"
            enableFuzzySearch: true
            options: ["Default"]
            currentValue: SettingsData.displayFontFamily || "Default"
            onValueChanged: val => SettingsData.displayFontFamily = (val === "Default" ? "" : val)
            Component.onCompleted: Qt.callLater(() => displayFontFamilyRow.options = ["Default"].concat(DC.Fonts.selectableFamilies(Theme.defaultDisplayFontFamily)))
        }

        SettingsSliderRow {
            shown: SettingsData.fontSource !== "auto"
            iconName: "format_bold"
            text: "Font weight"
            description: "Base text thickness."
            minimum: 100
            maximum: 900
            step: 100
            showStops: true
            value: SettingsData.fontWeight
            settingKey: "fontWeight"
            onSliderValueChanged: newValue => SettingsData.fontWeight = newValue
        }

        SettingsSliderRow {
            shown: SettingsData.fontSource !== "auto"
            iconName: "format_size"
            text: "Font scale"
            description: "Scale font sizes."
            minimum: 75
            maximum: 150
            unit: "%"
            value: Math.round(SettingsData.fontScale * 100)
            settingKey: "fontScale"
            onSliderValueChanged: newValue => SettingsData.fontScale = newValue / 100
        }
    }

    // 5. Windows Card
    SettingsCard {
        title: "Windows"
        iconName: "window"

        SettingsRow {
            iconName: "web_asset"
            title: "Window layout"
            subtitle: SettingsData.windowTitleBars ? "Unavailable while compositor title bars are on" : ""
            enabled: !SettingsData.windowTitleBars
            settingKey: "windowLayout"

            body: DCommonSettings.SettingsWindowLayoutPicker {
                width: parent.width
                enabled: !SettingsData.windowTitleBars
                value: SettingsData.windowLayout || "integrated"
                hiddenDescription: "No title area, close with Ctrl+Q"
                onChosen: v => SettingsData.windowLayout = v
            }
        }

        SettingsToggleRow {
            iconName: "view_headline"
            text: "Compositor title bars"
            description: "Applies once the window is reopened"
            settingKey: "windowTitleBars"
            checked: SettingsData.windowTitleBars
            onToggled: chk => SettingsData.windowTitleBars = chk
        }

        SettingsSliderRow {
            iconName: "opacity"
            text: "Window opacity"
            description: "Lets desktop show through. Text and controls stay solid."
            minimum: 10
            maximum: 100
            unit: "%"
            value: Math.round(SettingsData.floatingWindowTransparency * 100)
            settingKey: "floatingWindowTransparency"
            onSliderValueChanged: newValue => SettingsData.floatingWindowTransparency = newValue / 100
        }

        SettingsToggleRow {
            iconName: "layers"
            text: "Foreground layers"
            description: "Keeps cards and panes solid when window is see-through."
            settingKey: "floatingWindowForegroundLayers"
            checked: SettingsData.floatingWindowForegroundLayers
            onToggled: chk => SettingsData.floatingWindowForegroundLayers = chk
        }

        SettingsSliderRow {
            iconName: "view_agenda"
            text: "Layer opacity"
            description: "Foreground layer transparency."
            enabled: SettingsData.floatingWindowForegroundLayers
            minimum: 10
            maximum: 100
            unit: "%"
            value: Math.round(SettingsData.floatingWindowForegroundTransparency * 100)
            settingKey: "floatingWindowForegroundTransparency"
            onSliderValueChanged: newValue => SettingsData.floatingWindowForegroundTransparency = newValue / 100
        }

        SettingsToggleRow {
            iconName: "blur_on"
            text: "Background blur"
            description: "Blurs what shows through the window. Needs an opacity below 100%."
            settingKey: "blurEnabled"
            checked: SettingsData.blurEnabled
            onToggled: chk => SettingsData.blurEnabled = chk
        }

        SettingsToggleRow {
            iconName: "border_style"
            text: "Clear item separation"
            description: "Gives settings containers and cards clear visual outlines and distinct fills."
            settingKey: "settingsItemSeparation"
            checked: SettingsData.settingsItemSeparation
            onToggled: chk => SettingsData.settingsItemSeparation = chk
        }
    }

    // 5b. Sidebar Card
    SettingsCard {
        title: "Sidebar"
        iconName: "view_sidebar"

        SettingsButtonGroupRow {
            iconName: "view_sidebar"
            text: "Sidebar labels"
            description: "Choose where labels appear for sidebar navigation items"
            settingKey: "sidebarStyle"
            model: ["Icons only", "Below icons", "Next to icons"]
            currentIndex: SettingsData.sidebarStyle === "icons_only" ? 0 : (SettingsData.sidebarStyle === "below" ? 1 : 2)
            onSelectionChanged: (idx, sel) => {
                if (!sel) return;
                const styles = ["icons_only", "below", "beside"];
                SettingsData.sidebarStyle = styles[idx] || "beside";
            }
        }

        SettingsToggleRow {
            iconName: "vertical_align_center"
            text: "Center sidebar items"
            description: "Vertically center navigation items in the app sidebar (except Settings)."
            settingKey: "sidebarCentered"
            checked: SettingsData.sidebarCentered
            onToggled: chk => SettingsData.sidebarCentered = chk
        }

        SettingsToggleRow {
            iconName: "dock_to_left"
            text: "Floating sidebar"
            description: "Float the sidebar as an auto-hiding rounded panel with an edge reveal pill."
            settingKey: "sidebarFloating"
            checked: SettingsData.sidebarFloating
            onToggled: chk => SettingsData.sidebarFloating = chk
        }

        SettingsSliderRow {
            visible: SettingsData.sidebarFloating
            iconName: "timer"
            text: "Floating sidebar delay"
            description: "How quickly the floating sidebar auto-hides."
            minimum: 300
            maximum: 4000
            step: 100
            value: SettingsData.sidebarAutoHideMs
            unit: "ms"
            onSliderValueChanged: v => SettingsData.sidebarAutoHideMs = v
        }
    }

    // 6. Motion Card
    SettingsCard {
        title: "Motion"
        iconName: "animation"

        SettingsDropdownRow {
            iconName: "speed"
            text: "Duration"
            description: "Animation speed."
            settingKey: "motionDuration"
            options: root.motionDurationOptions.map(o => o.label)
            currentValue: (root.motionDurationOptions.find(o => o.value === SettingsData.motionDuration) || root.motionDurationOptions[3]).label
            onValueChanged: val => {
                const match = root.motionDurationOptions.find(o => o.label === val);
                if (match) SettingsData.motionDuration = match.value;
            }
        }

        SettingsButtonGroupRow {
            shown: SettingsData.motionDuration >= 0
            iconName: "sports_volleyball"
            text: "Spring bounce"
            description: "Spring physics behavior on interactive animations."
            model: ["Smooth", "Balanced", "Playful"]
            currentIndex: SettingsData.springBounce
            onSelectionChanged: (idx, sel) => {
                if (sel) SettingsData.springBounce = idx;
            }
        }

        SettingsToggleRow {
            shown: SettingsData.motionDuration >= 0
            iconName: "water_drop"
            text: "Ripple effects"
            description: "Show Material touch ripple effects when clicking controls."
            settingKey: "enableRippleEffects"
            checked: SettingsData.enableRippleEffects
            onToggled: chk => SettingsData.enableRippleEffects = chk
        }

        SettingsToggleRow {
            shown: SettingsData.motionDuration >= 0
            iconName: "motion_photos_off"
            text: "Reduce motion"
            description: "Minimize animations and spatial transitions."
            settingKey: "reduceMotion"
            checked: SettingsData.reduceMotion
            onToggled: chk => SettingsData.reduceMotion = chk
        }
    }

    // 7. Focus Ring Card
    SettingsCard {
        title: "Focus Ring"
        iconName: "filter_center_focus"

        SettingsToggleRow {
            iconName: "radio_button_checked"
            text: "Focus ring"
            description: "Visible keyboard focus highlight ring."
            settingKey: "focusRingEnabled"
            checked: SettingsData.focusRingEnabled
            onToggled: chk => SettingsData.focusRingEnabled = chk
        }

        SettingsSliderRow {
            iconName: "line_weight"
            text: "Focus ring thickness"
            description: "Outline thickness for keyboard focus."
            enabled: SettingsData.focusRingEnabled
            minimum: 10
            maximum: 40
            step: 5
            decimals: 1
            showStops: true
            showValuePill: false
            editableValue: false
            unit: "px"
            value: Math.round(SettingsData.focusRingWidth * 10)
            settingKey: "focusRingWidth"
            onSliderValueChanged: newValue => SettingsData.focusRingWidth = newValue / 10
        }
    }
}
