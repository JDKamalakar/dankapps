#!/usr/bin/env bash

# Resolve actual project root directory
SOURCE="${BASH_SOURCE[0]}"
while [ -h "$SOURCE" ]; do
  DIR="$( cd -P "$( dirname "$SOURCE" )" >/dev/null 2>&1 && pwd )"
  SOURCE="$(readlink "$SOURCE")"
  [[ $SOURCE != /* ]] && SOURCE="$DIR/$SOURCE"
done
ROOT_DIR="$( cd -P "$( dirname "$SOURCE" )" >/dev/null 2>&1 && pwd )"

# Parse CLI flags for non-interactive mode
NON_INTERACTIVE=false
INSTALL_ALL=false
FLAG_APPS=""
INSTALL_SOURCE="release" # "release" or "git"

show_help() {
    echo "Usage: install.sh [OPTIONS] [APPS...]"
    echo ""
    echo "Options:"
    echo "  -a, --all            Install all apps without prompting"
    echo "  --apps <list>        Comma-separated list of apps (e.g. clock,calc,gamehub)"
    echo "  --release            Install from GitHub Release packages (default)"
    echo "  --git                Install latest from Git (main branch, builds from source)"
    echo "  -y, --yes            Skip interactive prompts"
    echo "  -h, --help           Show this help message"
    echo ""
    echo "Available apps: clock (duxclock), calc (duxcalculator), video (duxvideo), view/gallery (duxview), duzzle, gamehub (duxgamehub)"
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        -a|--all)
            INSTALL_ALL=true
            NON_INTERACTIVE=true
            shift
            ;;
        --apps|--app)
            FLAG_APPS="$2"
            NON_INTERACTIVE=true
            shift 2
            ;;
        --apps=*|--app=*)
            FLAG_APPS="${1#*=}"
            NON_INTERACTIVE=true
            shift
            ;;
        --release)
            INSTALL_SOURCE="release"
            shift
            ;;
        --git)
            INSTALL_SOURCE="git"
            shift
            ;;
        -y|--yes)
            NON_INTERACTIVE=true
            shift
            ;;
        -h|--help)
            show_help
            exit 0
            ;;
        *)
            FLAG_APPS="${FLAG_APPS:+$FLAG_APPS,}$1"
            NON_INTERACTIVE=true
            shift
            ;;
    esac
done

REMOTE_INSTALL=false
if [ ! -d "$ROOT_DIR/duxclock" ]; then
    REMOTE_INSTALL=true
fi

# Auto-launch inside a terminal emulator if invoked from file manager (GUI double-click)
if [ "$REMOTE_INSTALL" = false ] && [ -f "$ROOT_DIR/install.sh" ] && [ "$NON_INTERACTIVE" = false ] && { [ ! -t 0 ] || [ ! -t 1 ]; }; then
    TERMINALS=(
        "kitty"
        "konsole"
        "gnome-terminal"
        "alacritty"
        "wezterm"
        "foot"
        "ghostty"
        "xfce4-terminal"
        "xterm"
    )

    # Check host commands if running under flatpak/container
    HAS_FLATPAK_SPAWN=false
    if command -v flatpak-spawn >/dev/null 2>&1; then
        HAS_FLATPAK_SPAWN=true
    fi

    for TERM_BIN in "${TERMINALS[@]}"; do
        if command -v "$TERM_BIN" >/dev/null 2>&1; then
            case "$TERM_BIN" in
                gnome-terminal|xfce4-terminal)
                    exec "$TERM_BIN" -- "$ROOT_DIR/install.sh" "$@"
                    ;;
                konsole)
                    exec "$TERM_BIN" -e "$ROOT_DIR/install.sh" "$@"
                    ;;
                *)
                    exec "$TERM_BIN" "$ROOT_DIR/install.sh" "$@"
                    ;;
            esac
        elif [ "$HAS_FLATPAK_SPAWN" = true ] && flatpak-spawn --host which "$TERM_BIN" >/dev/null 2>&1; then
            case "$TERM_BIN" in
                gnome-terminal|xfce4-terminal)
                    exec flatpak-spawn --host "$TERM_BIN" -- "$ROOT_DIR/install.sh" "$@"
                    ;;
                konsole)
                    exec flatpak-spawn --host "$TERM_BIN" -e "$ROOT_DIR/install.sh" "$@"
                    ;;
                *)
                    exec flatpak-spawn --host "$TERM_BIN" "$ROOT_DIR/install.sh" "$@"
                    ;;
            esac
        fi
    done

    # Fallback to gio / xdg-open if no known terminal found
    if command -v x-terminal-emulator >/dev/null 2>&1; then
        exec x-terminal-emulator -e "$ROOT_DIR/install.sh" "$@"
    fi
fi

cd "$ROOT_DIR" || exit 1

# Colors & Formatting
BOLD="\033[1m"
GREEN="\033[32m"
BLUE="\033[34m"
CYAN="\033[36m"
YELLOW="\033[33m"
RED="\033[31m"
RESET="\033[0m"

clear
echo -e "${BOLD}${CYAN}====================================================${RESET}"
echo -e "${BOLD}${BLUE}             DUX Apps Installer CLI                 ${RESET}"
echo -e "${BOLD}${CYAN}====================================================${RESET}"
echo ""

APP_DIRS=(
    "duxclock"
    "duxcalculator"
    "duxvideo"
    "duxview"
    "duzzle"
    "duxgamehub"
)

APP_NAMES=(
    "DUX Clock (dclock)"
    "DUX Calculator (dcalc)"
    "DUX Video Player (dplay)"
    "DUX Gallery (dview)"
    "Duzzle (duzzle)"
    "DUX Game Hub (dgamehub)"
)

APP_BINS=(
    "dclock"
    "dcalc"
    "dplay"
    "dview"
    "duzzle"
    "dgamehub"
)

if [ "$NON_INTERACTIVE" = true ]; then
    CHOSEN_INDICES=()
    if [ "$INSTALL_ALL" = true ]; then
        for i in "${!APP_DIRS[@]}"; do
            CHOSEN_INDICES+=("$i")
        done
    else
        IFS=',' read -ra REQ_APPS <<< "$FLAG_APPS"
        for RAW in "${REQ_APPS[@]}"; do
            TOKEN=$(echo "$RAW" | tr '[:upper:]' '[:lower:]' | xargs)
            IDX=-1
            case "$TOKEN" in
                clock|dankclock|duxclock|dclock) IDX=0 ;;
                calc|dankcalc|duxcalc|duxcalculator|dcalc) IDX=1 ;;
                video|dankvideo|duxvideo|dplay) IDX=2 ;;
                view|gallery|galary|dankview|duxview|duxgallery|duxgalary|dview) IDX=3 ;;
                duzzle) IDX=4 ;;
                gamehub|duxgamehub|dankgamehub|dgamehub) IDX=5 ;;
            esac
            if [ "$IDX" -ge 0 ]; then
                if [[ ! " ${CHOSEN_INDICES[*]} " =~ " ${IDX} " ]]; then
                    CHOSEN_INDICES+=("$IDX")
                fi
            else
                echo -e "${RED}Warning: Unknown app '$RAW'${RESET}"
            fi
        done
    fi
else
    echo -e "${BOLD}Select the apps you want to install:${RESET}"
    for i in "${!APP_NAMES[@]}"; do
        NUM=$((i + 1))
        echo -e "  ${BOLD}${GREEN}[$NUM]${RESET} ${APP_NAMES[$i]}"
    done
    echo -e "  ${BOLD}${GREEN}[A]${RESET} All apps"
    echo -e "  ${BOLD}${RED}[Q]${RESET} Quit"
    echo ""
    echo -e "${YELLOW}Tip: You can enter multiple numbers separated by spaces or commas (e.g. '1 2 4' or '1,3').${RESET}"
    echo ""
    if [ -t 0 ]; then
        read -r -p "Enter your choice: " USER_INPUT
    elif [ -r /dev/tty ]; then
        read -r -p "Enter your choice: " USER_INPUT </dev/tty
    else
        echo -e "${RED}No interactive terminal available. Re-run with --all or --apps <list>.${RESET}"
        exit 1
    fi

    # Clean up input
    USER_INPUT=$(echo "$USER_INPUT" | tr ',' ' ' | tr -d '\r')

    if [[ "$USER_INPUT" =~ ^[Qq]$ ]] || [ -z "$USER_INPUT" ]; then
        echo -e "\n${YELLOW}Installation cancelled.${RESET}"
        exit 0
    fi

    CHOSEN_INDICES=()

    if [[ "$USER_INPUT" =~ ^[Aa]$ ]]; then
        for i in "${!APP_DIRS[@]}"; do
            CHOSEN_INDICES+=("$i")
        done
    else
        for TOKEN in $USER_INPUT; do
            if [[ "$TOKEN" =~ ^[0-9]+$ ]]; then
                IDX=$((TOKEN - 1))
                if [ "$IDX" -ge 0 ] && [ "$IDX" -lt "${#APP_DIRS[@]}" ]; then
                    if [[ ! " ${CHOSEN_INDICES[*]} " =~ " ${IDX} " ]]; then
                        CHOSEN_INDICES+=("$IDX")
                    fi
                else
                    echo -e "${RED}Warning: Option '$TOKEN' is out of range.${RESET}"
                fi
            fi
        done
    fi
fi

if [ "${#CHOSEN_INDICES[@]}" -eq 0 ]; then
    echo -e "${RED}No valid apps selected. Exiting.${RESET}"
    exit 1
fi

if [ "$NON_INTERACTIVE" = false ]; then
    ALREADY_INSTALLED=()
    NOT_INSTALLED=()
    for IDX in "${CHOSEN_INDICES[@]}"; do
        BIN="${APP_BINS[$IDX]}"
        if command -v "$BIN" >/dev/null 2>&1 || [ -x "$HOME/.local/bin/$BIN" ] || [ -x "/usr/bin/$BIN" ]; then
            ALREADY_INSTALLED+=("$IDX")
        else
            NOT_INSTALLED+=("$IDX")
        fi
    done

    if [ "${#ALREADY_INSTALLED[@]}" -gt 0 ]; then
        echo ""
        echo -e "${YELLOW}Already installed:${RESET}"
        for i in "${!ALREADY_INSTALLED[@]}"; do
            IDX="${ALREADY_INSTALLED[$i]}"
            NUM=$((i + 1))
            echo -e "  ${BOLD}${YELLOW}[$NUM]${RESET} ${APP_NAMES[$IDX]}"
        done
        REINSTALL_ANS=""
        if [ -t 0 ]; then
            read -r -p "Do you want to reinstall any of these? [y/N]: " REINSTALL_ANS
        elif [ -r /dev/tty ]; then
            read -r -p "Do you want to reinstall any of these? [y/N]: " REINSTALL_ANS </dev/tty
        fi

        REINSTALL_INDICES=()
        if [[ "$REINSTALL_ANS" =~ ^[Yy]$ ]]; then
            REINSTALL_WHICH=""
            if [ -t 0 ]; then
                read -r -p "Which ones? (numbers separated by spaces/commas, or 'a' for all) [a]: " REINSTALL_WHICH
            elif [ -r /dev/tty ]; then
                read -r -p "Which ones? (numbers separated by spaces/commas, or 'a' for all) [a]: " REINSTALL_WHICH </dev/tty
            fi
            REINSTALL_WHICH=$(echo "${REINSTALL_WHICH:-a}" | tr ',' ' ' | tr -d '\r')
            if [[ "$REINSTALL_WHICH" =~ ^[Aa]$ ]]; then
                REINSTALL_INDICES=("${ALREADY_INSTALLED[@]}")
            else
                for TOKEN in $REINSTALL_WHICH; do
                    if [[ "$TOKEN" =~ ^[0-9]+$ ]]; then
                        R_POS=$((TOKEN - 1))
                        if [ "$R_POS" -ge 0 ] && [ "$R_POS" -lt "${#ALREADY_INSTALLED[@]}" ]; then
                            REINSTALL_INDICES+=("${ALREADY_INSTALLED[$R_POS]}")
                        fi
                    fi
                done
            fi
        fi

        CHOSEN_INDICES=("${NOT_INSTALLED[@]}" "${REINSTALL_INDICES[@]}")
        if [ "${#CHOSEN_INDICES[@]}" -eq 0 ]; then
            echo -e "${YELLOW}Nothing to install. Exiting.${RESET}"
            exit 0
        fi
    fi
fi

if [ "$NON_INTERACTIVE" = false ]; then
    echo ""
    echo -e "${BOLD}Select install source:${RESET}"
    echo -e "  ${BOLD}${GREEN}[1]${RESET} Release version (prebuilt package from GitHub Releases)"
    echo -e "  ${BOLD}${GREEN}[2]${RESET} Git version (latest from main branch, build from source)"
    echo ""
    SOURCE_CHOICE=""
    if [ -t 0 ]; then
        read -r -p "Choose source [1/2] (default 1): " SOURCE_CHOICE
    elif [ -r /dev/tty ]; then
        read -r -p "Choose source [1/2] (default 1): " SOURCE_CHOICE </dev/tty
    fi
    if [ "$SOURCE_CHOICE" = "2" ]; then
        INSTALL_SOURCE="git"
    else
        INSTALL_SOURCE="release"
    fi
fi

echo ""
echo -e "${BOLD}${CYAN}Starting installation ($INSTALL_SOURCE)...${RESET}"

FAILED_APPS=()
SUCCESS_APPS=()
BATCH_PKGS=()
BATCH_PKG_NAMES=()

for IDX in "${CHOSEN_INDICES[@]}"; do
    NAME="${APP_NAMES[$IDX]}"
    DIR="${APP_DIRS[$IDX]}"
    if [ "$REMOTE_INSTALL" = true ] || [ "$INSTALL_SOURCE" = "release" ]; then
        echo ""
        if [ "$INSTALL_SOURCE" = "git" ]; then
            echo -e "${BOLD}${BLUE}>>> Building & installing $NAME ...${RESET}"
        else
            echo -e "${BOLD}${BLUE}>>> Fetching $NAME ...${RESET}"
        fi
        TMP_DIR=$(mktemp -d)
        INSTALLED=false
        if [ "$INSTALL_SOURCE" = "git" ]; then
            echo -e "${CYAN}Installing latest '$DIR' from Git...${RESET}"
            if [ "$DIR" = "duzzle" ]; then
                if git clone --depth 1 --recursive https://github.com/JDKamalakar/dankapps.git "$TMP_DIR/repo" && [ -d "$TMP_DIR/repo/$DIR" ] && GOTOOLCHAIN=auto make -C "$TMP_DIR/repo/$DIR" install-user; then
                    INSTALLED=true
                fi
            else
                if git clone --depth 1 --recursive "https://github.com/JDKamalakar/$DIR.git" "$TMP_DIR/repo" && GOTOOLCHAIN=auto make -C "$TMP_DIR/repo" install-user; then
                    INSTALLED=true
                fi
            fi
        else
            if [ "$DIR" = "duzzle" ]; then
                RELEASE_JSON=$(curl -fsSL "https://api.github.com/repos/JDKamalakar/dankapps/releases/tags/$DIR" 2>/dev/null || true)
            else
                RELEASE_JSON=$(curl -fsSL "https://api.github.com/repos/JDKamalakar/$DIR/releases/latest" 2>/dev/null || true)
            fi

            if command -v apt-get >/dev/null 2>&1; then
                DEB_URL=$(echo "$RELEASE_JSON" | grep -oE "https://[^\"]+\.deb" | head -n 1 || true)
                if [ -n "$DEB_URL" ] && curl -fsSL "$DEB_URL" -o "$TMP_DIR/$DIR.deb"; then
                    BATCH_PKGS+=("$TMP_DIR/$DIR.deb")
                    BATCH_PKG_NAMES+=("$NAME")
                    continue
                fi
            elif command -v dnf >/dev/null 2>&1; then
                RPM_URL=$(echo "$RELEASE_JSON" | grep -oE "https://[^\"]+\.rpm" | head -n 1 || true)
                if [ -n "$RPM_URL" ] && curl -fsSL "$RPM_URL" -o "$TMP_DIR/$DIR.rpm"; then
                    BATCH_PKGS+=("$TMP_DIR/$DIR.rpm")
                    BATCH_PKG_NAMES+=("$NAME")
                    continue
                fi
            fi
            if [ "$INSTALLED" = false ]; then
                SRC_URL=$(echo "$RELEASE_JSON" | grep -oE "https://[^\"]+-src\.tar\.gz" | head -n 1 || true)
                if [ -n "$SRC_URL" ] && curl -fsSL "$SRC_URL" -o "$TMP_DIR/$DIR.tar.gz" && tar -xzf "$TMP_DIR/$DIR.tar.gz" -C "$TMP_DIR"; then
                    if [ -d "$TMP_DIR/$DIR" ]; then
                        make -C "$TMP_DIR/$DIR" install-user && INSTALLED=true
                    else
                        make -C "$TMP_DIR" install-user && INSTALLED=true
                    fi
                fi
            fi
            if [ "$INSTALLED" = false ]; then
                echo -e "${YELLOW}No prebuilt release found for '$DIR'; falling back to building from Git...${RESET}"
                if [ "$DIR" = "duzzle" ]; then
                    if git clone --depth 1 --recursive https://github.com/JDKamalakar/dankapps.git "$TMP_DIR/repo" && [ -d "$TMP_DIR/repo/$DIR" ] && GOTOOLCHAIN=auto make -C "$TMP_DIR/repo/$DIR" install-user; then
                        INSTALLED=true
                    fi
                else
                    if git clone --depth 1 --recursive "https://github.com/JDKamalakar/$DIR.git" "$TMP_DIR/repo" && GOTOOLCHAIN=auto make -C "$TMP_DIR/repo" install-user; then
                        INSTALLED=true
                    fi
                fi
            fi
        fi
        rm -rf "$TMP_DIR"
        if [ "$INSTALLED" = true ]; then
            echo -e "${GREEN}✓ Successfully installed $NAME${RESET}"
            SUCCESS_APPS+=("$NAME")
        else
            echo -e "${RED}✗ Failed to install $NAME${RESET}"
            FAILED_APPS+=("$NAME")
        fi
        continue
    fi

    if [ ! -d "$ROOT_DIR/$DIR" ]; then
        echo -e "${RED}Error: Directory '$DIR' not found!${RESET}"
        FAILED_APPS+=("$NAME")
        continue
    fi

    if GOTOOLCHAIN=auto make -C "$ROOT_DIR/$DIR" install-user; then
        echo -e "${GREEN}✓ Successfully installed $NAME${RESET}"
        SUCCESS_APPS+=("$NAME")
    else
        echo -e "${RED}✗ Failed to install $NAME${RESET}"
        FAILED_APPS+=("$NAME")
    fi
done

if [ "${#BATCH_PKGS[@]}" -gt 0 ]; then
    echo ""
    echo -e "${BOLD}${CYAN}Installing ${#BATCH_PKGS[@]} downloaded package(s) together...${RESET}"
    BATCH_OK=false
    if command -v apt-get >/dev/null 2>&1; then
        if sudo bash -c 'apt-get remove -y dankclock dankcalc dankvideo dankview dankgamehub duxclock duxcalc duxcalculator duxvideo duxview duxgamehub duzzle >/dev/null 2>&1 || true; apt-get install -y "$@"' _ "${BATCH_PKGS[@]}"; then
            BATCH_OK=true
        fi
    elif command -v dnf >/dev/null 2>&1; then
        if sudo bash -c 'dnf remove -y dankclock dankcalc dankvideo dankview dankgamehub duxclock duxcalc duxcalculator duxvideo duxview duxgamehub duzzle >/dev/null 2>&1 || true; dnf install -y "$@"' _ "${BATCH_PKGS[@]}"; then
            BATCH_OK=true
        fi
    fi
    for PKG in "${BATCH_PKGS[@]}"; do
        rm -rf "$(dirname "$PKG")"
    done
    if [ "$BATCH_OK" = true ]; then
        rm -f "$HOME/.local/bin/"{dclock,dcalc,dplay,dview,duzzle,dgamehub} 2>/dev/null || true
        rm -rf "$HOME/.local/share/quickshell/"{dankclock,dankcalc,dankvideo,dankview,duzzle,duxgamehub} 2>/dev/null || true
    fi
    for BNAME in "${BATCH_PKG_NAMES[@]}"; do
        if [ "$BATCH_OK" = true ]; then
            echo -e "${GREEN}✓ Successfully installed $BNAME${RESET}"
            SUCCESS_APPS+=("$BNAME")
        else
            echo -e "${RED}✗ Failed to install $BNAME${RESET}"
            FAILED_APPS+=("$BNAME")
        fi
    done
fi

echo ""
echo -e "${BOLD}${CYAN}====================================================${RESET}"
echo -e "${BOLD}Summary:${RESET}"
if [ "${#SUCCESS_APPS[@]}" -gt 0 ]; then
    echo -e "  ${GREEN}Installed successfully:${RESET}"
    for APP in "${SUCCESS_APPS[@]}"; do
        echo -e "    • $APP"
    done
fi
if [ "${#FAILED_APPS[@]}" -gt 0 ]; then
    echo -e "  ${RED}Failed:${RESET}"
    for APP in "${FAILED_APPS[@]}"; do
        echo -e "    • $APP"
    done
fi
echo -e "${BOLD}${CYAN}====================================================${RESET}"
echo ""
update-desktop-database ~/.local/share/applications 2>/dev/null || true
if [ "$NON_INTERACTIVE" = false ]; then
    if [ -t 0 ]; then
        read -r -p "Press Enter to exit..."
    elif [ -r /dev/tty ]; then
        read -r -p "Press Enter to exit..." </dev/tty
    fi
fi
