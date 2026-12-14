#!/usr/bin/env bash
# Runs inside the airootfs chroot during `mkarchiso`. Configures the Scionux image.
#
# IMPORTANT: this executes on the BUILD host (often CI), NOT the end-user machine.
# Hardware-specific service enabling is therefore deferred to first boot on the real
# target via sxn-firstboot.service (/usr/local/bin/sxn-firstboot).
set -eu

# ----------------------------------------------------------------------
# Hardware detection. At build time this reflects the BUILD host (useful only
# as a log line); the authoritative per-machine gate runs at first boot.
# ----------------------------------------------------------------------
detect_hardware() {
  if dmidecode -s system-manufacturer 2>/dev/null | grep -qi apple; then
    IS_APPLE=yes; else IS_APPLE=no; fi
  if grep -qi GenuineIntel /proc/cpuinfo 2>/dev/null; then
    IS_INTEL=yes; else IS_INTEL=no; fi
}
detect_hardware
echo "customize_airootfs: build host Apple=$IS_APPLE Intel=$IS_INTEL (real gate = first boot)" >&2

# ----------------------------------------------------------------------
# The installer's libraries resolve. Calamares is built on the build machine
# (pkgbuilds/calamares, makepkg against that machine's libraries) but runs
# against the image's: when the two drift, the installer cannot start, and only
# a click on it shows. 2026-12-13: built with kpmcore 26.08 (libkpmcore.so.13),
# shipped beside kpmcore 26.12 (.so.14). Stop the build rather than ship that;
# the fix is a rebuild of calamares (bump its pkgrel) on an up-to-date machine.
# ----------------------------------------------------------------------
missing="$(find /usr/bin/calamares /usr/lib/libcalamares*.so* /usr/lib/calamares \
  -type f -name '*.so*' -o -type f -path /usr/bin/calamares 2>/dev/null \
  | xargs -r ldd 2>/dev/null | grep 'not found' | sort -u || true)"
if [[ -n $missing ]]; then
  echo "customize_airootfs: the installer needs libraries this image lacks:" >&2
  echo "$missing" >&2
  exit 1
fi

# ----------------------------------------------------------------------
# Locale & timezone (defaults; users override after install):
#   change locale:   localectl set-locale LANG=de_DE.UTF-8
#   change timezone: timedatectl set-timezone Europe/Berlin
# ----------------------------------------------------------------------
sed -i 's/^#\(en_US.UTF-8 UTF-8\)/\1/' /etc/locale.gen
locale-gen
ln -sf /usr/share/zoneinfo/UTC /etc/localtime

# ----------------------------------------------------------------------
# Default user — login shell zsh. Password is 'user' for the LIVE-ISO autologin
# demo, but it is EXPIRED (chage -d 0) so an installed system forces a change at
# first login. Root login is LOCKED (use sudo).
# ----------------------------------------------------------------------
chown -R root:root /etc/skel
# mkarchiso copies airootfs with cp --no-preserve=mode (mkarchiso:316), so every
# exec bit under /etc/skel is LOST at build. Restore them BEFORE useradd -m
# clones skel into /home/user: keybindings spawn machud by name (a 0644 copy
# gives "Permission denied"), and .xinitrc//etc/xprofile gate display.sh/
# panel-dynamic.sh behind [ -x ] so they silently never run without this.
chmod 0755 /etc/skel/.local/bin/* \
           /etc/skel/.config/scionux/*.sh \
           /etc/skel/.config/xfce4/xfdashboard-startup.sh
find /etc/skel/.tmux -type f \( -name '*.sh' -o -name '*.tmux' -o -name '*.exp' \) \
     -exec chmod 0755 {} + 2>/dev/null || true
find /etc/skel/.config/rofi -type f -name '*.sh' -exec chmod 0755 {} + 2>/dev/null || true
useradd -m -s /usr/bin/zsh user 2>/dev/null || true
for g in wheel audio video input render; do   # docker + realtime dropped (see README / MusicOS)
  groupadd -f "$g"
  gpasswd -a user "$g" >/dev/null 2>&1 || true
done
echo 'user:user' | chpasswd      # live-ISO demo credential only
passwd -l root                   # lock root — no direct root login

# ----------------------------------------------------------------------
# sudo: password-required for wheel, via a validated drop-in (not sed on sudoers).
# ----------------------------------------------------------------------
echo '%wheel ALL=(ALL:ALL) ALL' > /etc/sudoers.d/wheel
chmod 0440 /etc/sudoers.d/wheel
visudo -cf /etc/sudoers.d/wheel >/dev/null   # syntax-check; aborts build if invalid

# ----------------------------------------------------------------------
# Autologin user on tty1 -> ~/.zprofile shows the MOTD once, then runs startx.
# The live ISO has NO display manager: SDDM is shipped in the squashfs but is
# enabled ONLY on the installed target by the Calamares installer (scionuxsetup /
# install.sh), never on the live boot. Remove this drop-in for a normal login.
# ----------------------------------------------------------------------
mkdir -p /etc/systemd/system/getty@tty1.service.d
cat >/etc/systemd/system/getty@tty1.service.d/autologin.conf <<'EOF'
[Service]
ExecStart=
ExecStart=-/usr/bin/agetty --autologin user --noclear %I $TERM
EOF

# ----------------------------------------------------------------------
# Always-on, hardware-agnostic services.
# NOTE: sshd is intentionally NOT enabled by default — it would expose SSH with
# the demo password. Enable it yourself after setting a real password.
# ----------------------------------------------------------------------
for svc in NetworkManager systemd-resolved systemd-timesyncd \
           ufw fail2ban cups cronie acpid bluetooth tlp reflector avahi-daemon wsdd; do
  systemctl enable "$svc" >/dev/null 2>&1 || true
done

# Broadcom Mac Wi-Fi firmware stager — lands the (non-redistributable) BCM4364/4377
# firmware from a baked airootfs slot or a FAT USB/EFI BEFORE the driver loads, so
# Wi-Fi works in the live "try it" session. No-op when firmware is already present.
systemctl enable sxn-wifi-firmware.service >/dev/null 2>&1 || true

# Broadcom Wi-Fi driver auto-select — runs before NetworkManager on the live ISO
# and the installed system so wl (BCM4360) and brcmfmac (BCM4364 / BCM4377) never
# fight for the card. Hardware-agnostic: the helper no-ops on non-Broadcom machines.
systemctl enable sxn-wifi-driver.service >/dev/null 2>&1 || true

# Touchpad / Magic-Trackpad gestures for every user (survives reboots).
systemctl --global enable libinput-gestures.service >/dev/null 2>&1 || true

# Hardware-specific services (mbpfan, thermald, disable-apple-*, disable-wakeup)
# are enabled at FIRST BOOT on the real target, not here.
systemctl enable sxn-firstboot.service >/dev/null 2>&1 || true

# Xfce's experimental Wayland session (xfce4-session ships it) breaks Scionux,
# which is X11-only: SDDM would offer it in the session menu. pacstrap installed
# xfce4-session before the airootfs overlay brought zz-sxn-no-wayland-session.hook,
# so remove it here once; the hook re-removes it after later upgrades.
rm -f /usr/share/wayland-sessions/xfce-wayland.desktop

# The login screen's first pick is Xfce, Scionux's ready-to-use desktop. SDDM
# 0.21 has no setting for a default session: with no last session in its state
# it preselects the first one it lists, and it lists Wayland sessions first, so
# a new install's first login went into dwl (which can't start without a GPU,
# as in a VM: a black screen). Its state names Xfce as the last session instead;
# SDDM rewrites it after each login, so the user's own choice sticks after that.
if [[ ! -f /usr/share/xsessions/xfce.desktop ]]; then
  echo "customize_airootfs: no Xfce session to make the login's default" >&2
  exit 1
fi
install -d -m 0750 -o sddm -g sddm /var/lib/sddm
printf '[Last]\nSession=/usr/share/xsessions/xfce.desktop\n' > /var/lib/sddm/state.conf
chown sddm:sddm /var/lib/sddm/state.conf

# NOTE: SDDM (the macOS greeter) is intentionally NOT enabled on the live ISO.
# The live boot stays agetty->startx->XFCE (which auto-launches Calamares). The
# Calamares installer (scionuxsetup / install.sh) enables sddm, sets
# graphical.target, and points the greeter at the Qt6 binary on the INSTALLED
# system only — so the live ISO never shows the greeter and never autologins via
# a display manager.

# ----------------------------------------------------------------------
# Live ISO: sudoers rule so the live user can launch Calamares without a
# password prompt. sxn-calamares wrapper (in airootfs) calls sudo -E so
# the X display environment is preserved. SETENV is required for sudo -E.
# The scionuxcleanup Calamares module removes this from the installed target.
# ----------------------------------------------------------------------
# /etc/sudoers.d/zz-live-user is placed directly by the archiso profile (profiledef.sh
# sets mode 440). Named zz-* so it sorts AFTER sudoers.d/wheel alphabetically,
# ensuring NOPASSWD: ALL wins over the wheel password requirement for the live user.

# Make sxn-calamares wrapper executable (archiso does not auto-chmod binaries).
chmod 0755 /usr/local/bin/sxn-calamares

# ----------------------------------------------------------------------
# SDDM login wallpaper (per-machine, mutable). The greeter runs as the
# unprivileged `sddm` user and can't read /home, so it reads its background from
# /var/lib/scionux/sddm-wallpaper.jpg. Make that dir wheel-writable (setgid) +
# world-readable so the XFCE session helper (sxn-sddm-wallpaper-sync) can
# mirror the user's chosen wallpaper into it with NO root/polkit, while sddm can
# still read it. Ships defaulted to the greeter's bundled image; scionuxsetup /
# install.sh re-assert these perms on the installed target.
# ----------------------------------------------------------------------
install -d -m 2775 /var/lib/scionux
chgrp wheel /var/lib/scionux
chmod 2775 /var/lib/scionux
if [ -f /var/lib/scionux/sddm-wallpaper.jpg ]; then
  chgrp wheel /var/lib/scionux/sddm-wallpaper.jpg
  chmod 0664 /var/lib/scionux/sddm-wallpaper.jpg
fi
# Per-user login avatars: sxn-sddm-avatar-sync publishes ~/.face here as
# <user>.face.icon and SDDM's FacesDir points at it. Same wheel-writable
# (setgid) + world-readable scheme as the wallpaper dir above.
install -d -m 2775 /var/lib/scionux/faces
chgrp wheel /var/lib/scionux/faces
chmod 2775 /var/lib/scionux/faces
chmod 0755 /usr/local/bin/sxn-sddm-wallpaper-sync
chmod 0755 /usr/local/bin/sxn-sddm-avatar-sync

# ----------------------------------------------------------------------
# Live ISO: Install Scionux desktop shortcut for the live user only.
# Goes directly into /home/user — NOT into /etc/skel — so the installed
# system never inherits it. Uses sxn-calamares (sudo -E) instead of bare
# pkexec, which has no polkit action defined for Calamares.
# The scionuxcleanup Calamares module removes this from the target if it ends up there.
# ----------------------------------------------------------------------
mkdir -p /home/user/Desktop
cat > /home/user/Desktop/install-scionux.desktop << 'EOF'
[Desktop Entry]
Version=1.0
Type=Application
Name=Install Scionux
Comment=Install Scionux to your disk
Exec=sxn-calamares
Icon=calamares
Terminal=false
Categories=System;
EOF
chmod +x /home/user/Desktop/install-scionux.desktop
# metadata::trusted is set at first XFCE login via /etc/xdg/autostart/sxn-trust-launcher.desktop
# (gio set requires GVfs daemon which is not present in the build chroot).
chown -R user:user /home/user/Desktop

# ----------------------------------------------------------------------
# Rebuild fontconfig cache so Geist (and any other bundled fonts) are
# visible to Plymouth's Image.Text() calls during early boot.
# ----------------------------------------------------------------------
fc-cache -f /usr/share/fonts/geist /usr/share/fonts/menlo /usr/share/plymouth/themes/scionux || true

# ----------------------------------------------------------------------
# Set Plymouth default theme before rebuilding initramfs.
# Creates the default.plymouth symlink that the Plymouth mkinitcpio hook
# reads to decide which theme to embed. Must run AFTER fc-cache (above)
# so fc-match "Geist Light 48" resolves correctly. Do NOT add || true —
# if this fails, the wrong theme or no font gets embedded and the splash
# renders as a black screen (Sprite(null) is a silent no-op in Ply).
plymouth-set-default-theme scionux

# Rebuild initramfs. Must run AFTER plymouth-set-default-theme and fc-cache.
# Do NOT add || true — a silent failure here causes the ISO to ship the
# package-install-time initramfs (built before fc-cache), which embeds
# the wrong font and makes the Plymouth splash appear pitch-black.
# ----------------------------------------------------------------------
mkinitcpio -P
