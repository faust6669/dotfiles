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
    echo -e "${BLUE}Checking package requirements (WSL=${IS_WSL})...${NC}"

    if ! command -v paru &> /dev/null && ! command -v yay &> /dev/null; then
        echo -e "${BLUE}Bootstrapping paru and stow...${NC}"
        sudo pacman -S --needed --noconfirm base-devel git stow
        if ! sudo pacman -S --needed --noconfirm paru; then
            tmp_paru="$(mktemp -d)"
            git clone https://aur.archlinux.org/paru.git "$tmp_paru/paru"
            (cd "$tmp_paru/paru" && makepkg -si --noconfirm)
            rm -rf "$tmp_paru"
        fi
    fi

    local aur_helper
    if command -v paru &> /dev/null; then
        aur_helper="paru"
    else
        aur_helper="yay"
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

    if ! command -v stow &> /dev/null; then
        sudo pacman -S --needed --noconfirm stow
    fi

    mkdir -p "$HOME/.config/fish" "$HOME/.config/yazi" "$HOME/.config/fastfetch" "$HOME/.config/git"
    local stow_targets=(fish starship yazi fastfetch git)

    if [ -d "$DOTFILES_DIR/nvim/.config" ]; then
        mkdir -p "$HOME/.config/nvim"
        stow_targets+=(nvim)
    fi

    if [ "$IS_WSL" -eq 0 ]; then
        mkdir -p "$HOME/.config/wezterm"
        stow_targets+=(wezterm kde)
        if [ -d "$DOTFILES_DIR/cava/.config" ]; then
            mkdir -p "$HOME/.config/cava"
            stow_targets+=(cava)
        fi
    fi

    cd "$DOTFILES_DIR"
    stow --adopt -v -t "$HOME" "${stow_targets[@]}"
    git -C "$DOTFILES_DIR" restore .
    git -C "$DOTFILES_DIR" config core.hooksPath Scripts/git-hooks
}

step_shell() {
    local fish_bin
    fish_bin="$(command -v fish || true)"
    if [ -n "$fish_bin" ] && [ "${SHELL:-}" != "$fish_bin" ]; then
        echo -e "${BLUE}Setting default shell to ${fish_bin}...${NC}"
        chsh -s "$fish_bin" || true
    fi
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
    shell)     step_shell ;;
    shortcuts) step_shortcuts ;;
    all)
        step_packages
        step_stow
        step_shell
        step_shortcuts
        ;;
    *)
        echo "Usage: $0 {packages|stow|shell|shortcuts|all}" >&2
        exit 1
        ;;
esac

echo -e "${GREEN}Deployment complete! Run 'exec fish' to reload your shell.${NC}"
