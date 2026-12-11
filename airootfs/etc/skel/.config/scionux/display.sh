#!/bin/sh
# Scionux per-machine display setup.
#
# Sourced indirectly by ~/.xinitrc (live ISO / startx) and /etc/xprofile
# (installed system / SDDM) right before the XFCE session starts. Nothing here
# is tied to a specific connector name: the default wallpaper is applied to
# whatever output(s) are connected RIGHT NOW, so the same image works on any
# MacBook panel (eDP1, eDP-1, eDP-1-1, ...). This is what stops the wallpaper
# from silently failing to apply when a machine enumerates its panel under a
# different name than the connector a static xfce4-desktop.xml was captured with.

WALLPAPER=/usr/share/backgrounds/scionux/boliviainteligente-37WxvlfW3to-unsplash.jpg

command -v xrandr >/dev/null 2>&1 || exit 0

# Set the INTERNAL panel (eDP*) to a usable DEFAULT mode on first boot — once
# per machine (stamp file), and never clobbering a resolution the user picks
# later (xfce4-display writes its own profile).
#
# Prefer 1680x1050 (16:10): the native mode on a 2560x1600 / 2880x1800 Retina
# panel is razor-sharp but microscopic at scale 1 (~227 DPI). 1680x1050 is a
# real advertised mode the panel GPU-scales onto the Retina glass — very
# slightly soft, but a comfortable work area (deliberate trade, user decision
# 2026-06-16, reversing the 06-12 native-only default). `xrandr --mode` exits
# non-zero on a panel that does NOT advertise 1680x1050, so the `|| --auto`
# fallback keeps non-Retina MacBooks (1440x900, etc.) on their own native mode
# — nothing hardcodes a mode that can break. Users who want a different size
# set it in XFCE display settings (persisted, mirrored to the SDDM greeter);
# HiDPI UI scaling on Retina is a separate xsettings/DPI concern, not a
# panel-mode change.
RES_STAMP="$HOME/.config/scionux/.default-resolution-applied"
if [ ! -e "$RES_STAMP" ]; then
    INTERNAL=$(xrandr --query | awk '/^eDP[^ ]* connected|^eDP connected/ {print $1; exit}')
    if [ -n "$INTERNAL" ]; then
        xrandr --output "$INTERNAL" --mode 1680x1050 2>/dev/null \
            || xrandr --output "$INTERNAL" --auto 2>/dev/null
    fi
    mkdir -p "${RES_STAMP%/*}" && : > "$RES_STAMP"
fi

command -v xfconf-query >/dev/null 2>&1 || exit 0
[ -r "$WALLPAPER" ] || exit 0

# Set an xfce4-desktop property ONLY if it doesn't exist yet. This applies the
# default for a connector name we've never seen (the wrong-name bug) WITHOUT
# overwriting a wallpaper the user later picks — that user choice is what
# sxn-sddm-wallpaper-sync mirrors onto the SDDM login screen, so clobbering it
# here every login would defeat the whole point.
set_default() {
    prop="$1"; type="$2"; value="$3"
    xfconf-query -c xfce4-desktop -p "$prop" >/dev/null 2>&1 && return 0  # exists: respect it
    xfconf-query -c xfce4-desktop -p "$prop" -n -t "$type" -s "$value" 2>/dev/null
}

# xfdesktop keys its backdrop by monitor name, so set it for whatever connectors
# exist now instead of relying on a fixed name baked into xfce4-desktop.xml.
for OUT in $(xrandr --query | awk '/ connected/ {print $1}'); do
    base="/backdrop/screen0/monitor${OUT}/workspace0"
    set_default "$base/last-image"  string "$WALLPAPER"
    set_default "$base/image-style" int    5            # 5 = Zoomed: fills any resolution
done

exit 0
