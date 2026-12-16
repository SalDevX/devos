# SPDX-License-Identifier: GPL-3.0-or-later
"""
Scionux Calamares job module: scionuxedition

Keeps the edition picked on the edition page (packagechooserq@edition, the page
branding/scionux/edition.qml; the pick is globalStorage's
packagechooser_edition). The target is a copy of the live system, which has
every edition, so this removes what the pick leaves out, with pacman (an
upgrade never brings it back), and points the login screen at its session:

  Scionux XFCE  Xfce; the dwm and dwl login entries and the AI tools go
  Scionux DWM   dwm; the Xfce desktop and the dwl login entry go
  Scionux DWL   dwl; the Xfce desktop and the dwm login entry go
  All editions  everything, Xfce first at login (as before the page)

The programs dwm and dwl share stay in scionux-session in every edition (Xfce's
first-login welcome is one of them), and so does the recovery session. The CLI
installer (installer/install.sh) installs all editions.
"""
import os

import libcalamares

# Xfce's desktop: the session, window manager, desktop, panel and its plugins,
# settings, power manager, screensaver, Plank, xfdashboard, the global menu and
# the theme switcher with its bundle. Xfce's apps (Thunar, Ristretto, Mousepad,
# the terminal, the task manager) stay: they work in any session. pacman's -s
# takes the libraries only these used (colord, bamf, conky...); dwm and dwl use
# none of them. Checked against the 2026-12-15 image: 171 MB.
XFCE_DESKTOP = (
    "xfce4-session", "xfwm4", "xfwm4-themes", "xfdesktop", "xfce4-panel",
    "xfce4-panel-profiles", "xfce4-settings", "xfce4-appfinder",
    "xfce4-power-manager", "xfce4-screensaver", "xfce4-screenshooter",
    "xfce4-dict", "xfce4-theme-switcher", "xts-macos-white-sur-theme",
    "xfce4-battery-plugin", "xfce4-calculator-plugin", "xfce4-clipman-plugin",
    "xfce4-cpufreq-plugin", "xfce4-cpugraph-plugin", "xfce4-diskperf-plugin",
    "xfce4-fsguard-plugin", "xfce4-genmon-plugin", "xfce4-mount-plugin",
    "xfce4-netload-plugin", "xfce4-notes-plugin", "xfce4-places-plugin",
    "xfce4-pulseaudio-plugin", "xfce4-sensors-plugin", "xfce4-systemload-plugin",
    "xfce4-timer-plugin", "xfce4-wavelan-plugin", "xfce4-weather-plugin",
    "xfce4-whiskermenu-plugin", "xfce4-windowck-plugin", "xfce4-xkb-plugin",
    "plank", "plank-theme-platus", "plank-theme-polar-fox",
    "xfdashboard-custom", "xfdashboard-theme-minimal",
    "vala-panel-appmenu", "vala-panel-appmenu-locale",
    "vala-panel-appmenu-registrar", "vala-panel-appmenu-xfce",
    "mcos-mjv-xfce-edition",
)

# The AI tools: llama.cpp and whisper.cpp (scionux-ai), and OpenCode.
AI_TOOLS = ("scionux-ai", "opencode")

XFCE_SESSION = "/usr/share/xsessions/xfce.desktop"

# The page's choices: what goes, and the login screen's session.
EDITIONS = {
    "Scionux XFCE": (("scionux-dwm", "scionux-dwl") + AI_TOOLS, XFCE_SESSION),
    "Scionux DWM": (XFCE_DESKTOP + ("scionux-dwl",), "/usr/share/xsessions/sxn-dwm.desktop"),
    "Scionux DWL": (XFCE_DESKTOP + ("scionux-dwm",), "/usr/share/wayland-sessions/dwl.desktop"),
    "All editions": ((), XFCE_SESSION),
}
DEFAULT = "All editions"


def pretty_name():
    return "Keeping the edition picked"


def _installed(names):
    """The packages among names that the target has."""
    return [n for n in names
            if libcalamares.utils.target_env_call(["pacman", "-Q", n]) == 0]


def _last_session(root, session):
    """SDDM has no default-session setting: a new user's first login takes the
    session in its state file, written by customize_airootfs.sh for the live
    system (Xfce) and copied with it."""
    path = os.path.join(root, "var/lib/sddm/state.conf")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as f:
        f.write("[Last]\nSession=%s\n" % session)
    libcalamares.utils.target_env_call(["chown", "sddm:sddm", "/var/lib/sddm/state.conf"])


def run():
    root = libcalamares.globalstorage.value("rootMountPoint")
    if not root:
        return ("scionuxedition failed",
                "rootMountPoint is not set in globalStorage — the mount module "
                "must run before scionuxedition.")

    choice = libcalamares.globalstorage.value("packagechooser_edition") or DEFAULT
    if choice not in EDITIONS:
        libcalamares.utils.warning("scionuxedition: unknown edition %r, keeping all" % choice)
        choice = DEFAULT
    remove, session = EDITIONS[choice]
    libcalamares.utils.debug("scionuxedition: " + choice)

    gone = _installed(remove)
    if gone:
        rc = libcalamares.utils.target_env_call(["pacman", "-Rns", "--noconfirm"] + gone)
        if rc != 0:
            # The system still works with them; the session below exists either way.
            libcalamares.utils.warning(
                "scionuxedition: pacman -Rns returned %d; %s kept" % (rc, " ".join(gone)))

    if os.path.exists(os.path.join(root, session.lstrip("/"))):
        _last_session(root, session)
    else:
        libcalamares.utils.warning("scionuxedition: %s missing, login session left" % session)
    return None
