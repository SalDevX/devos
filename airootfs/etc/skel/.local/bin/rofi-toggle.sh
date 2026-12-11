#!/bin/bash
# Toggle rofi (apps + files search, Spotlight-style): launch if not running, otherwise close it.
# Bound to LaunchB (XF86LaunchB) in xfce4-keyboard-shortcuts.xml as the bare
# name `rofi-toggle.sh` (this dir, ~/.local/bin, is on PATH — same pattern as
# machud; xfce keybindings don't expand ~, so a bare PATH name is used).
#
# rofi has no daemon/-t, so the toggle is two cooperating halves:
#   open side  -> this wrapper launches rofi when it's not running
#   close side -> rofi's own kb-cancel (XF86LaunchB appended in
#                 ~/.config/rofi/config.rasi) closes it, because rofi grabs the
#                 keyboard while open so the global LaunchB shortcut can't fire.
# The pkill branch below is the open-side launcher AND a fallback if that grab
# ever leaks the key back to the WM.
if pgrep -x rofi >/dev/null; then
    pkill -x rofi
else
    # Refresh the PNG icon cache (~/.local/bin/rofi-icon-cache) in the
    # background only when apps or the Gruvbox theme changed since last build.
    stamp=~/.local/share/icons/Gruvbox-Plus-Dark-Rofi/.stamp
    if [ ! -e "$stamp" ] || [ -n "$(find ~/.local/share/applications /usr/share/applications \
            /usr/share/icons/Gruvbox-Plus-Dark -maxdepth 0 -newer "$stamp" 2>/dev/null)" ]; then
        setsid -f rofi-icon-cache >/dev/null 2>&1
    fi
    # combi = installed apps (drun) first, then files/folders under ~
    # (~/.config/rofi/scripts/files.sh; excludes in ~/.config/rofi/files.ignore).
    rofi -show combi -modes combi \
         -combi-modes "drun,files:$HOME/.config/rofi/scripts/files.sh" \
         -combi-display-format "{text}" \
         -theme-str 'entry { placeholder: "Search apps and files"; }'
fi
