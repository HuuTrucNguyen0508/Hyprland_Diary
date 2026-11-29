if status is-interactive

     # For jumping between prompts in foot terminal
    function mark_prompt_start --on-event fish_prompt
        echo -en "\e]133;A\e\\"
    end

    # Custom fish config
    set -q XDG_CONFIG_HOME && set -l cConf $XDG_CONFIG_HOME/caelestia || set -l cConf $HOME/.config/caelestia
    source $cConf/user-config.fish 2> /dev/null

    # Starship custom prompt
    command -v starship &> /dev/null && starship init fish | source

    # Direnv + Zoxide
    command -v direnv &> /dev/null && direnv hook fish | source
    command -v zoxide &> /dev/null && zoxide init fish --cmd cd | source

    # Carapace autocompletion
    command -v carapace &> /dev/null && carapace _carapace fish | source

    # Better ls
    command -v eza &> /dev/null && alias ls='eza --icons --group-directories-first'

    # cat → bat (no pager; behaves like cat in pipes)
    command -v bat &> /dev/null && alias cat='bat --paging=never'

    # Stock fzf: Ctrl-T files (cwd), Ctrl-R history, Alt-C cd
    # (function ships with fzf but is not auto-loaded on startup)
    fzf_key_bindings

    # Home-wide fzf file launcher (Ctrl-F); Ctrl-T stays cwd-scoped
    function fzf_home_files
        set -l file (
            fd --type f --hidden --exclude .git --exclude node_modules . $HOME \
                | fzf --preview 'bat --color=always --style=numbers --line-range=:80 {}' \
                    --bind 'ctrl-/:toggle-preview'
        )
        and commandline -i -- $file
    end
    bind \cf fzf_home_files
    bind -M insert \cf fzf_home_files

    # Abbrs
    abbr lg 'lazygit'
    abbr gd 'git diff'
    abbr ga 'git add .'
    abbr gc 'git commit -am'
    abbr gl 'git log'
    abbr gs 'git status'
    abbr gst 'git stash'
    abbr gsp 'git stash pop'
    abbr gp 'git push'
    abbr gpl 'git pull'
    abbr gsw 'git switch'
    abbr gsm 'git switch main'
    abbr gb 'git branch'
    abbr gbd 'git branch -d'
    abbr gco 'git checkout'
    abbr gsh 'git show'

    abbr l 'ls'
    abbr ll 'ls -l'
    abbr la 'ls -a'
    abbr lla 'ls -la'

    # Custom colors from Caelestia; skip in Orca/Cursor/Ghostty terminals so
    # their own terminal themes are not overridden on new tabs.
    if test "$TERM_PROGRAM" != "Orca"; and test "$TERM_PROGRAM" != "vscode"; and test "$TERM_PROGRAM" != "ghostty"
        /bin/cat ~/.local/state/caelestia/sequences.txt 2> /dev/null
    end

    #GCUPS Stuff
    abbr -a ups 'upsc greencell@localhost | grep -E "battery.charge|ups.load|ups.status|input.voltage|output.voltage"'
end

# Android SDK tools
set -gx ANDROID_HOME $HOME/Android/Sdk
fish_add_path $ANDROID_HOME/platform-tools $ANDROID_HOME/emulator
