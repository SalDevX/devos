#!/usr/bin/env bash
# DevOS archiso profile definition.
# Build:  mkarchiso -v -w /tmp/devos-work -o ./out .
# shellcheck disable=SC2034

iso_name="devos"
iso_label="DEVOS_$(date +%Y%m)"
iso_publisher="DevOS"
iso_application="DevOS Live / Installer (Arch-based, XFCE)"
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
file_permissions=(
  ["/etc/shadow"]="0:0:400"
  ["/etc/gshadow"]="0:0:400"
  ["/root"]="0:0:750"
  ["/root/customize_airootfs.sh"]="0:0:755"
  ["/usr/local/bin"]="0:0:755"
  ["/usr/local/bin/devos-calamares"]="0:0:755"
  ["/usr/local/bin/devos-sddm-wallpaper-sync"]="0:0:755"
  ["/usr/local/bin/devos-sddm-avatar-sync"]="0:0:755"
  ["/usr/local/bin/devos-wifi-driver"]="0:0:755"
  ["/usr/local/bin/devos-wifi-firmware"]="0:0:755"
  ["/usr/local/bin/devos-brcmfmac-load"]="0:0:755"
  ["/usr/local/bin/devos-touchbar-bind"]="0:0:755"
  ["/usr/local/bin/devos-greeter-tty"]="0:0:755"
  ["/usr/local/bin/devos-recovery-session"]="0:0:755"
  ["/etc/skel"]="0:0:755"
  ["/etc/sudoers.d/zz-live-user"]="0:0:440"
  # Calamares post-install logic is now native Python job modules under
  # /etc/calamares/modules/{copyairootfs,devossetup,devoscleanup}/main.py —
  # imported by Calamares, not exec'd, so they need no execute bit.
)
