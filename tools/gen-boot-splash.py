#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Generate the Scionux boot-menu splash images from the shared brand assets.

Produces:
  * syslinux/splash.png   640x480  — BIOS boot menu background (vesamenu.c32)
  * grub/background.png   1920x1080 — UEFI GRUB menu background (when wired up)

Both carry the mark (SXN with the orange wedge), drawn from brand/mark.svg at
each background's own size, on the #111111 background (the same
SetBackgroundTopColor the Plymouth script uses). Re-run after changing the
logo. Needs rsvg-convert (librsvg) and Pillow; no network.

Usage:  python3 tools/gen-boot-splash.py
"""
import io
import os
import subprocess

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))  # scionux/
MARK = os.path.join(ROOT, "brand/mark.svg")

BG = (17, 17, 17)  # #111111 — matches Plymouth SetBackgroundTopColor(0.067,...)


def _mark(height):
    """The mark as an RGBA image, height px tall."""
    png = subprocess.run(["rsvg-convert", "-h", str(height), MARK],
                         check=True, capture_output=True).stdout
    return Image.open(io.BytesIO(png)).convert("RGBA")


def _compose(w, h, logo_h, logo_y_frac, out):
    """Dark canvas with the mark, logo_h tall, centred across at logo_y_frac."""
    canvas = Image.new("RGBA", (w, h), BG + (255,))
    mark = _mark(logo_h)
    x = (w - mark.width) // 2
    y = round(h * logo_y_frac)
    canvas.alpha_composite(mark, (x, y))
    os.makedirs(os.path.dirname(out), exist_ok=True)
    canvas.convert("RGB").save(out)  # flatten: bootloaders dislike alpha
    print("wrote", os.path.relpath(out, ROOT), f"{w}x{h}")


def main():
    # BIOS: the mark in the upper third so the vesamenu box (VSHIFT) sits below.
    _compose(640, 480, 64, 0.12, os.path.join(ROOT, "syslinux/splash.png"))
    # UEFI/GRUB: a larger mark, upper third, full-HD canvas.
    _compose(1920, 1080, 120, 0.18, os.path.join(ROOT, "grub/background.png"))


if __name__ == "__main__":
    main()
