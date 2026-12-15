#!/usr/bin/env bash
# Mirror the build machine's desktop settings into /etc/skel: the Xfce session,
# the Scionux dwm/dwl session's own settings, the terminal stack and the apps'
# preferences. Scionux is a public distro, so this copies from an ALLOWLIST
# (below) and never a whole home: credentials (ssh, gnupg, keyrings, tokens),
# browser profiles, mail, shell history, caches and personal files never match.
#
#   Usage: tools/mirror-host.sh [HOME_DIR] [SKEL_DIR]
#
# What it does, in order:
#   1. copies each allowlisted path into a staging folder, minus the EXCLUDES;
#   2. renames what still carries the old DevOS names (the machine's /etc keeps
#      them until it is renamed itself) with ../scionux-session's rename tool;
#   3. scrubs the username and hostname (tools/scrub.sh, then the hostname);
#   4. replaces each allowlisted path in skel with the staged copy, so a file
#      deleted at home is deleted in skel too. Skel paths outside the allowlist
#      (the profile's own skel files) are left alone.
# Re-runnable. Read the result with `git diff --stat airootfs/etc/skel`.
set -euo pipefail

SRC="${1:-$HOME}"
PROFILE="$(cd "$(dirname "$0")/.." && pwd)"
SKEL="${2:-$PROFILE/airootfs/etc/skel}"
RENAME="${RENAME_TOOL:-$HOME/dev/scionux-session/tools/rename-scionux}"
USER_NAME="$(stat -c %U "$SRC")"
HOST_NAME="$(cat /etc/hostname 2>/dev/null || hostname)"

ALLOW=(
  # shell, terminal, X
  # (.xinitrc is the profile's own: the live session's display and panel hooks
  # must stay. .zshenv comes from the machine, whose copy keeps the XAUTHORITY
  # SDDM sets; the profile's old one overwrote it and no X login could start.)
  .bash_profile .bashrc .bash_logout .profile .zprofile .zshenv .zshrc .p10k.zsh .zsh
  .tmux .tmux.conf .tmux.conf.local
  .xprofile .xbindkeysrc .Xmodmap .Xmodmap.normal
  # Xfce and its panel, dock and dashboard; GTK and Qt
  .config/xfce4 .config/xfce4-dict .config/xfce4-theme-switcher .config/plank
  .config/Thunar .config/xarchiver .config/autostart
  .config/gtk-2.0 .config/gtk-3.0 .config/gtk-4.0 .config/qt5ct .config/QtProject.conf
  .config/fontconfig .config/mimeapps.list .config/user-dirs.dirs .config/picom.conf
  .config/dunst .config/rofi .config/redshift.conf .config/libinput-gestures.conf
  .config/xpytilerc .config/xdg-desktop-portal .config/systemd
  # the Scionux session (dwm and dwl) and its Wayland tools
  .config/scionux .config/foot .config/fuzzel .config/swaylock .config/folio
  # terminal and apps
  .config/alacritty .config/tmux .config/nvim .config/yazi .config/btop .config/htop
  .config/neofetch .config/glow .config/mpv .config/flameshot .config/qalculate
  .config/pavucontrol.ini .config/partitionmanagerrc .config/cam-control
  .config/brave-flags.conf .config/yay
  .config/Code/User/settings.json .config/Code/User/keybindings.json
  # helpers on PATH, and what they need
  .local/bin/machud .local/bin/machud-kbd-watch .local/bin/alacritty-theme
  .local/bin/push-terminfo .local/bin/plank-add-separator .local/bin/plank-refresh
  .local/bin/plank-icon-style .local/bin/xfdashboard-toggle .local/bin/xfdashboard-custom
  .local/bin/rofi-toggle.sh .local/bin/rofi-icon-cache .local/bin/xpytile-toggle
  .local/bin/libinput-gestures-session .local/bin/yt-mpv
  # (not disktree: a compiled app from github.com/tobi/disktree; it ships as a
  # package or not at all, never as a binary in skel)
  .local/share/icons .local/share/plank-separators .local/share/rofi
  .local/share/xfce4-panel-profiles .local/share/desktop-directories
  .local/share/applications/yt-mpv.desktop
)

# Never copied, by file name, anywhere inside an allowlisted folder (rsync
# matches these against names, not paths).
EXCLUDES=(
  '*.bak' '*.bak-*' '*.backup' '*.orig' '*.broken*' '*~' '.*.swp' '*.lock'
  '*.log' '*-journal' '*.secret' 'secret*' '*token*' '*credential*' '*cookie*'
  '*.key' 'key' '*.pem'
  # one machine's displays: connector names differ between Macs, so displays.xml
  # ships with no profile and display.sh picks the mode (smoke-tested)
  'displays.xml'
  # web apps from your own browser profile, and Flatpaks the ISO doesn't carry
  'brave-*-Default*' 'com.stremio.*'
  # xfdesktop's icon positions: the names of the files on your Desktop
  'icons.screen*.yaml'
)
# The profile's own files inside mirrored folders: kept as skel has them.
KEEP=(
  .config/xfce4/xfconf/xfce-perchannel-xml/displays.xml
)
# Removed after copying, by path from the home.
DROP=(
  # the model unit: `sxn-models start` links the session's own copy
  .config/systemd/user/sxn-model.service .config/systemd/user/devos-model.service
  # Scionux: the models folder (an API key and the chosen model), the rain
  # (it moves in on its own), the cities you follow (a location)
  .config/scionux/models .config/scionux/autostart/devos-rain
  .config/scionux/elsewhen.json
  # your own themes (downloaded wallpapers) and bar plugins (your own apps)
  .config/scionux/themes .config/scionux/bar
  # folder bookmarks: your own folders
  .config/folio/bookmarks.json .config/gtk-3.0/bookmarks
  # nvim: plugins and their lockfile state download on first start
  .config/nvim/lazy-lock.json .config/nvim/nvim-pack-lock.json
  # the folder list: it names folders a new home doesn't have, and
  # xdg-user-dirs-update then points them all at the home. It becomes
  # /etc/xdg/user-dirs.defaults below, which makes them at the first login.
  .config/user-dirs.dirs
)

stage="$(mktemp -d)"
trap 'rm -rf "$stage"' EXIT
ex=(); for e in "${EXCLUDES[@]}"; do ex+=(--exclude="$e"); done

copied=()
for p in "${ALLOW[@]}"; do
  [[ -e "$SRC/$p" || -L "$SRC/$p" ]] || continue
  mkdir -p "$stage/$(dirname "$p")"
  if [[ -d "$SRC/$p" && ! -L "$SRC/$p" ]]; then
    rsync -a --copy-unsafe-links "${ex[@]}" "$SRC/$p/" "$stage/$p/"
  else
    rsync -aL "${ex[@]}" "$SRC/$p" "$stage/$p"
  fi
  copied+=("$p")
done

for d in "${DROP[@]}"; do rm -rf "${stage:?}/$d"; done
# Dock pins of apps the ISO doesn't carry: Flatpaks and your web apps.
pins="$stage/.config/scionux/dock/pins"
[[ -f $pins ]] && sed -i -E '/^(ai\.storyteller|com\.alientechsoftware|com\.stremio|io\.github\.billsecond|sxn-webapp-|devos-webapp-|disktree)/d' "$pins"

# Anything else that opens an app from a browser profile (Brave's --app-id), or
# runs a program from your home that the ISO doesn't carry, goes too, with the
# panel plugin it sat in, so the panel has no dead launcher.
python3 - "$stage" <<'PY'
import pathlib, re, shutil, sys
root = pathlib.Path(sys.argv[1])
def dead(text):
    if "--app-id=" in text:
        return True
    m = re.search(r'^Exec="?/home/[^/]+/([^ "\n]+)', text, re.M)
    return bool(m) and not (root / m.group(1)).exists()
gone = set()
for f in sorted(root.rglob("*.desktop")):
    if f.exists() and dead(f.read_text(errors="ignore")):
        if re.fullmatch(r"launcher-\d+", f.parent.name):
            gone.add(f.parent.name.split("-")[1]); shutil.rmtree(f.parent)
        else:
            f.unlink()
panel = root / ".config/xfce4/xfconf/xfce-perchannel-xml/xfce4-panel.xml"
if gone and panel.exists():
    x = panel.read_text()
    for n in gone:
        x = re.sub(r'\s*<property name="plugin-%s" type="string" value="launcher">.*?</property>\n\s*</property>' % n, "", x, flags=re.S)
        x = re.sub(r'\s*<property name="plugin-%s" type="string" value="launcher"/>' % n, "", x)
        x = re.sub(r'\s*<value type="int" value="%s"/>' % n, "", x)
    panel.write_text(x)
PY

# 2. the old names
git -C "$stage" init -q
git -C "$stage" add -A
git -C "$stage" -c user.name=mirror -c user.email=mirror@localhost commit -qm stage
"$RENAME" --apply "$stage" >/dev/null
rm -rf "$stage/.git"

# 3. identity
bash "$PROFILE/tools/scrub.sh" "$stage" "$USER_NAME" >/dev/null
grep -rlZ -- "$HOST_NAME" "$stage" 2>/dev/null | while IFS= read -r -d '' f; do
  sed -i "s/\\b${HOST_NAME}\\b/scionux/g" "$f"
done || true
# The weather plugin's place (location, altitude, time zone): scrub.sh blanks
# them, but blank isn't unset. With empty coordinates the plugin thinks it is
# set up, asks for the weather of nowhere and crashes out of the panel; with
# none it shows "not configured" until the user picks a place.
python3 - "$stage/.config/xfce4/xfconf/xfce-perchannel-xml/xfce4-panel.xml" <<'PY'
import pathlib, re, sys
p = pathlib.Path(sys.argv[1])
if p.exists():
    x = p.read_text()
    def unset(m):
        b = m.group(0)
        b = re.sub(r'\n\s*<property name="location" type="empty">.*?\n\s*</property>', "", b, flags=re.S)
        b = re.sub(r'\n\s*<property name="(msl|offset|timezone)" type="[a-z]+" value="[^"]*"\s*/>', "", b)
        return b
    x = re.sub(r'( *)<property name="plugin-\d+" type="string" value="weather">.*?\n\1</property>', unset, x, flags=re.S)
    # The menu's button is Scionux's mark (the profile's brand/mark.svg, in
    # airootfs as the scionux icon), whatever this machine's panel shows.
    x = re.sub(r'(<property name="button-icon" type="string" value=")[^"]*(")',
               r'\1/usr/share/icons/hicolor/scalable/apps/scionux.svg\2', x)
    p.write_text(x)
PY
# Keyboard shortcuts that run a ~/.local/bin script the ISO doesn't carry (one
# not in ALLOW, or gone from this machine too) would only raise "Failed to
# launch shortcut", and take the key from the app in front: they go.
python3 - "$stage" <<'PY'
import pathlib, re, sys
root = pathlib.Path(sys.argv[1])
p = root / ".config/xfce4/xfconf/xfce-perchannel-xml/xfce4-keyboard-shortcuts.xml"
if p.exists():
    def keep_if_shipped(m):
        return m.group(0) if (root / m.group(1)).exists() else ""
    x = re.sub(r'\n\s*<property name="[^"]*" type="string" value="/home/[^/"]+/(\.local/bin/[^ "]+)[^"]*"\s*/>',
               keep_if_shipped, p.read_text())
    p.write_text(x)
PY

# The folders a new home gets, from this machine's own list.
if [[ -f $SRC/.config/user-dirs.dirs ]]; then
  mkdir -p "$SKEL/../xdg"
  {
    echo "# The folders xdg-user-dirs-update makes in a new home at its first login;"
    echo "# from the build machine's ~/.config/user-dirs.dirs, by tools/mirror-host.sh."
    sed -n -E 's|^XDG_([A-Z]+)_DIR="\$HOME/([^"]+)"$|\1=\2|p' "$SRC/.config/user-dirs.dirs"
  } > "$SKEL/../xdg/user-dirs.defaults"
fi

# 4. into skel, path by path (under their new names)
kept="$(mktemp -d)"
for k in "${KEEP[@]}"; do
  [[ -e "$SKEL/$k" ]] && install -D -m "$(stat -c %a "$SKEL/$k")" "$SKEL/$k" "$kept/$k"
done
for p in "${copied[@]}"; do
  q="$(perl -pe 's/devos-/sxn-/g; s/devos/scionux/g' <<<"$p")"
  rm -rf "${SKEL:?}/$q"
  [[ -e "$stage/$q" || -L "$stage/$q" ]] || continue
  mkdir -p "$SKEL/$(dirname "$q")"
  cp -a "$stage/$q" "$SKEL/$q"
done
for k in "${KEEP[@]}"; do
  [[ -e "$kept/$k" ]] && install -D -m "$(stat -c %a "$kept/$k")" "$kept/$k" "$SKEL/$k"
done
rm -rf "$kept"
echo "mirrored ${#copied[@]} paths from $SRC into $SKEL"
