#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Generate the installer's (Calamares') pictures from the shared brand assets.

Produces, in airootfs/etc/calamares/branding/scionux/:
  * logo.png      512x512 — the icon (SXN on its tile): productIcon, the window's
  * sidebar.png   512x512 — the mark on clear ground: productLogo, the sidebar's top
  * welcome.png   800x200 — the mark beside SCIONUX on clear ground: productWelcome

The installer runs dark (sxn-calamares sets GTK_THEME), so the pictures are drawn
on clear ground and take the window's. Re-run after changing the logo, and look
at them with tools/preview-installer. Needs rsvg-convert (librsvg) and Pillow;
no network.

Usage:  python3 tools/gen-installer-art.py
"""
import io
import os
import subprocess

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))  # scionux/
BRAND = os.path.join(ROOT, "brand")
OUT = os.path.join(ROOT, "airootfs/etc/calamares/branding/scionux")

SIDEBAR_MARK_W = 472   # of the sidebar square's 512: the rest is its margin
WELCOME_LOCKUP_H = 88  # the lockup's height in the 800x200 banner


def _svg(name, *size):
    """A brand SVG as an RGBA image; size is ("-w", px) or ("-h", px)."""
    png = subprocess.run(["rsvg-convert", *size, os.path.join(BRAND, name)],
                         check=True, capture_output=True).stdout
    return Image.open(io.BytesIO(png)).convert("RGBA")


def _centred(img, w, h, out):
    """img centred on a clear w x h canvas, written to out."""
    canvas = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    canvas.alpha_composite(img, ((w - img.width) // 2, (h - img.height) // 2))
    canvas.save(os.path.join(OUT, out))
    print("wrote", os.path.relpath(os.path.join(OUT, out), ROOT), f"{w}x{h}")


def main():
    _centred(_svg("icon.svg", "-w", "512"), 512, 512, "logo.png")
    _centred(_svg("mark.svg", "-w", str(SIDEBAR_MARK_W)), 512, 512, "sidebar.png")
    _centred(_svg("lockup.svg", "-h", str(WELCOME_LOCKUP_H)), 800, 200, "welcome.png")


if __name__ == "__main__":
    main()
