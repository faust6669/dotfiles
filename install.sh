#!/usr/bin/env bash
set -euo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
NC='\033[0;0m'

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
IS_WSL=0
grep -qi microsoft /proc/version 2>/dev/null && IS_WSL=1

step_packages() {
    echo -e "${BLUE}Checking package requirements...${NC}"

    local aur_helper
    if command -v paru &> /dev/null; then
        aur_helper="paru"
    elif command -v yay &> /dev/null; then
        aur_helper="yay"
    else
        echo -e "${RED}Error: Neither paru nor yay was found! Please install an AUR helper first.${NC}"
        exit 1
    fi

    echo -e "${GREEN}Using helper: ${aur_helper}${NC}"

    local package_files=("$DOTFILES_DIR/packages.txt")
    if [ "$IS_WSL" -eq 0 ]; then
        package_files+=("$DOTFILES_DIR/packages-desktop.txt")
    fi

    for packages_file in "${package_files[@]}"; do
        if [ ! -f "$packages_file" ]; then
            echo -e "${RED}Warning: ${packages_file} not found. Skipping.${NC}"
            continue
        fi

        echo -e "${BLUE}Reading installation targets from $(basename "$packages_file")...${NC}"
        while read -r package <&3; do
            if ! pacman -Qi "$package" &> /dev/null && ! pacman -Qg "$package" &> /dev/null; then
                echo -e "${BLUE}Installing: ${package}...${NC}"
                "$aur_helper" -S --noconfirm "$package"
            else
                echo -e "${GREEN}✓ ${package} is already installed.${NC}"
            fi
        done 3< <(sed -e 's/#.*//' -e 's/[[:space:]]*$//' -e '/^[[:space:]]*$/d' "$packages_file")
    done
}

step_stow() {
    echo -e "${BLUE}Linking configuration environments (WSL=${IS_WSL})...${NC}"

    mkdir -p "$HOME/.config/fish" "$HOME/.config/yazi" "$HOME/.config/fastfetch" "$HOME/.config/git"
    local stow_targets=(fish starship yazi fastfetch git)

    if [ "$IS_WSL" -eq 0 ]; then
        mkdir -p "$HOME/.config/wezterm"
        stow_targets+=(wezterm kde)
    fi

    cd "$DOTFILES_DIR"
    stow --adopt -v -t "$HOME" "${stow_targets[@]}"
    git -C "$DOTFILES_DIR" restore .
}

step_shortcuts() {
    if [ "$IS_WSL" -eq 1 ]; then
        echo -e "${BLUE}Notice: WSL detected. Skipping KDE shortcut setup.${NC}"
        return
    fi

    echo -e "${BLUE}Configuring WezTerm Global Shortcut...${NC}"
    local shortcut_key="Ctrl+Shift+E"

    if command -v kwriteconfig6 &> /dev/null; then
        kwriteconfig6 --file kglobalshortcutsrc --group "org.wezfurlong.wezterm.desktop" --key "_launch" "$shortcut_key,none,Launch WezTerm"
        systemctl --user restart plasma-kglobalaccel.service &> /dev/null || true
        echo -e "${GREEN}Shortcut set:${NC} Press $shortcut_key to launch WezTerm."
    else
        echo -e "${RED}Notice: kwriteconfig6 not found. Skipping shortcut automation.${NC}"
    fi
}

echo -e "${BLUE}Starting automated workspace deployment...${NC}"

case "${1:-all}" in
    packages)  step_packages ;;
    stow)      step_stow ;;
    shortcuts) step_shortcuts ;;
    all)
        step_packages
        step_stow
        step_shortcuts
        ;;
    *)
        echo "Usage: $0 {packages|stow|shortcuts|all}" >&2
        exit 1
        ;;
esac

echo -e "${GREEN}Deployment complete! Run 'exec fish' to reload your shell.${NC}"
