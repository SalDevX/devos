#!/usr/bin/env bash
# Scionux archiso profile definition.
# Build:  mkarchiso -v -w /tmp/sxn-work -o ./out .
# shellcheck disable=SC2034

iso_name="scionux"
iso_label="SCIONUX_$(date +%Y%m)"
iso_publisher="Scionux"
iso_application="Scionux Live / Installer (Arch-based, XFCE)"
iso_version="$(date +%Y.%m.%d)"
install_dir="arch"
buildmodes=('iso')
bootmodes=('bios.syslinux'
           'uefi.grub')
arch="x86_64"
pacman_conf="pacman.conf"
airootfs_image_type="squashfs"
airootfs_image_tool_options=('-comp' 'zstd' '-Xcompression-level' '19' '-b' '1M')
bootstrap_tarball_compression=('zstd' '-c' '-T0' '--auto-threads=logical' '--long')
# mkarchiso copies airootfs with cp --no-preserve=mode, so a file's execute bit
# in git is lost: every script run directly (PATH, ExecStart, acpid) needs a line
# here, or it lands at 644 and fails with "Permission denied", or PATH skips it.
# /etc/skel's scripts are chmod'ed in customize_airootfs.sh instead.
file_permissions=(
  ["/etc/shadow"]="0:0:400"
  ["/etc/gshadow"]="0:0:400"
  ["/root"]="0:0:750"
  ["/root/customize_airootfs.sh"]="0:0:755"
  ["/usr/local/bin"]="0:0:755"
  ["/usr/local/bin/sxn-calamares"]="0:0:755"
  ["/usr/local/bin/sxn-sddm-wallpaper-sync"]="0:0:755"
  ["/usr/local/bin/sxn-sddm-avatar-sync"]="0:0:755"
  ["/usr/local/bin/sxn-wifi-driver"]="0:0:755"
  ["/usr/local/bin/sxn-wifi-firmware"]="0:0:755"
  ["/usr/local/bin/sxn-brcmfmac-load"]="0:0:755"
  ["/usr/local/bin/sxn-touchbar-bind"]="0:0:755"
  ["/usr/local/bin/sxn-greeter-tty"]="0:0:755"
  ["/usr/local/bin/sxn-recovery-session"]="0:0:755"
  ["/usr/local/bin/sxn-firstboot"]="0:0:755"
  ["/usr/local/bin/sxn-kernel-entries"]="0:0:755"
  # Found before /usr/bin/picom on PATH: at 644 PATH skipped it, and picom's glx
  # backend on a display without GPU acceleration froze the screen.
  ["/usr/local/bin/picom"]="0:0:755"
  ["/usr/local/sbin/disable-apple-display-audio.sh"]="0:0:755"
  # acpid runs these directly, and logind leaves the lid to it: at 644 closing
  # the lid did nothing.
  ["/etc/acpi/actions/lid.handler.sh"]="0:0:755"
  ["/etc/acpi/handler.sh"]="0:0:755"
  # Shipped but not enabled: it makes the CPU ignore the board's PROCHOT signal,
  # the fix for a Mac pinned at 800 MHz by a replacement battery or charger.
  ["/usr/local/bin/disable-bd-prochot"]="0:0:755"
  ["/etc/skel"]="0:0:755"
  ["/etc/sudoers.d/zz-live-user"]="0:0:440"
  # Calamares post-install logic is now native Python job modules under
  # /etc/calamares/modules/{copyairootfs,scionuxsetup,scionuxcleanup}/main.py —
  # imported by Calamares, not exec'd, so they need no execute bit.
)
