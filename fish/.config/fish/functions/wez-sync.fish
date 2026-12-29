function wez-sync --description "Copy repo wezterm.lua to Windows without modifying it"
    set -l repo_lua "$HOME/dotfiles/wezterm/.config/wezterm/wezterm.lua"

    if not test -f "$repo_lua"
        echo "Missing $repo_lua"
        return 1
    end

    if grep -qi microsoft /proc/version 2>/dev/null; and command -q cmd.exe
        set -l win_profile (cmd.exe /c "echo %USERPROFILE%" 2>/dev/null | string trim)
        if test -n "$win_profile"; and command -q wslpath
            set -l win_home (wslpath -u "$win_profile")
            cp -f "$repo_lua" "$win_home/.wezterm.lua"
            echo "Synced $repo_lua -> $win_home/.wezterm.lua"
        end
    else
        echo "Not in WSL; bare-metal WezTerm already reads $repo_lua via Stow."
    end
end
