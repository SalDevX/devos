#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Generate the Scionux Plymouth boot-splash assets (Pillow, no network).

Produces, into airootfs/usr/share/plymouth/themes/scionux/, at 1x and at 2x
(the folders 1x/ and 2x/; scionux.script takes 2x on screens 1400 tall or more,
with Plymouth's own scale held at 1 by plymouthd.conf's DeviceScale):
  * bar_track_cap_l/r.png / bar_track_mid.png — pill progress-bar track (gray)
  * bar_fill_cap_l/r.png  / bar_fill_mid.png  — pill progress-bar fill  (near-white)
  * pw_prompt.png / pw_bullet.png             — the LUKS passphrase dialog

and puts the opening's numbers into scionux.script, between its <opening>
markers: what `sxn-intro --splash` writes as opening.script. The opening's
frames themselves are not made here: the scionux-session package draws them
when it is built (pkgbuilds/scionux-session) and installs them in the theme's
opening/ folder, so they always match the first-login welcome they come from.
Run this again when the welcome's timeline or the logo's size changes there;
it needs the session's checkout (SXN_SESSION_SRC, as the package does) and
builds its intro.

Caps are left/right semicircles (each rad×BAR_H) cut from one anti-aliased
circle; scionux.script ABUTS them to a flat stretched mid (no overlap), so the
pill has clean rounded ends with no pinch at the joins AND no alpha stacking on
the semi-transparent track. Everything is a picture: Image.Text draws nothing
in the initramfs (fc-match finds no font in early boot -> black screen).

Usage:  SXN_SESSION_SRC=<the session's checkout> python3 tools/gen-plymouth-assets.py
"""
import os
import re
import subprocess
import sys
import tempfile

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))  # scionux/
THEME = os.path.join(ROOT, "airootfs/usr/share/plymouth/themes/scionux")
FONT = os.path.join(THEME, "Geist-Light.ttf")   # the passphrase prompt's

SS = 6               # supersample factor for crisp anti-aliasing
SCALES = (1, 2)      # the folders 1x/ and 2x/; every size below is 1x's

BAR_H = 8            # pill height (px) — scionux.script bar_h MUST match this
TRACK_ALPHA = 56     # ~0.22 -> gray track on the #111111 background
FILL_ALPHA = 242     # ~0.95 -> near-white fill

# LUKS passphrase dialog (pw_prompt.png + pw_bullet.png). Pre-rendered because
# Image.Text draws nothing in the initramfs. The scionux.script password
# callbacks swap the progress bar for this prompt + one bullet per typed
# character — without them `plymouth ask-for-password` (encrypt hook /
# systemd-cryptsetup) renders NOTHING and an encrypted boot looks hung.
PW_PROMPT = "Enter passphrase"
PW_PT = 20           # prompt size in px
PW_ALPHA = 200       # slightly dimmer than the bar's fill
PW_BULLET_D = 12     # bullet dot diameter (px) — scionux.script reads the PNG size

OPENING_FPS = 30     # MUST match the package's `sxn-intro --splash … 30`


def _save(img, k, name):
    out = os.path.join(THEME, f"{k}x", name)
    os.makedirs(os.path.dirname(out), exist_ok=True)
    img.save(out)
    print("wrote", os.path.relpath(out, ROOT), f"{img.width}x{img.height}")


def _caps(alpha, bar_h):
    """Left + right semicircle caps (each rad×bar_h) cut from one AA circle, so
    they abut the flat mid with no overlap -> no alpha stacking, no pinch."""
    d = bar_h * SS
    big = Image.new("RGBA", (d, d), (0, 0, 0, 0))
    ImageDraw.Draw(big).ellipse([0, 0, d - 1, d - 1], fill=(255, 255, 255, alpha))
    circle = big.resize((bar_h, bar_h), Image.LANCZOS)
    rad = bar_h // 2
    return circle.crop((0, 0, rad, bar_h)), circle.crop((bar_h - rad, 0, bar_h, bar_h))


def _strip(alpha, bar_h):
    return Image.new("RGBA", (4, bar_h), (255, 255, 255, alpha))


def gen_bar(k):
    bar_h = BAR_H * k
    tl, tr = _caps(TRACK_ALPHA, bar_h)
    fl, fr = _caps(FILL_ALPHA, bar_h)
    _save(tl, k, "bar_track_cap_l.png")
    _save(tr, k, "bar_track_cap_r.png")
    _save(fl, k, "bar_fill_cap_l.png")
    _save(fr, k, "bar_fill_cap_r.png")
    _save(_strip(TRACK_ALPHA, bar_h), k, "bar_track_mid.png")
    _save(_strip(FILL_ALPHA, bar_h), k, "bar_fill_mid.png")


def gen_password_assets(k):
    font = ImageFont.truetype(FONT, PW_PT * k * SS)
    box = ImageDraw.Draw(Image.new("RGBA", (10, 10))).textbbox((0, 0), PW_PROMPT, font=font)
    w, h = box[2] - box[0], box[3] - box[1]
    big = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ImageDraw.Draw(big).text((-box[0], -box[1]), PW_PROMPT, font=font, fill=(255, 255, 255, PW_ALPHA))
    _save(big.resize((max(1, w // SS), max(1, h // SS)), Image.LANCZOS), k, "pw_prompt.png")

    d = PW_BULLET_D * k * SS
    big = Image.new("RGBA", (d, d), (0, 0, 0, 0))
    ImageDraw.Draw(big).ellipse([0, 0, d - 1, d - 1], fill=(255, 255, 255, FILL_ALPHA))
    _save(big.resize((PW_BULLET_D * k, PW_BULLET_D * k), Image.LANCZOS), k, "pw_bullet.png")


def opening_numbers():
    """The opening's numbers, as the session's intro writes them."""
    src = os.environ.get("SXN_SESSION_SRC")
    if not src or not os.path.isfile(os.path.join(src, "intro/sxn-intro.c")):
        sys.exit("gen-plymouth-assets: set SXN_SESSION_SRC to the session's checkout")
    subprocess.run(["make", "-s", "-C", os.path.join(src, "intro"), "sxn-intro"], check=True)
    with tempfile.TemporaryDirectory() as tmp:
        subprocess.run([os.path.join(src, "intro/sxn-intro"), "--splash", tmp, str(OPENING_FPS)], check=True)
        with open(os.path.join(tmp, "opening.script")) as f:
            return f.read()


def put_opening(numbers):
    path = os.path.join(THEME, "scionux.script")
    with open(path) as f:
        script = f.read()
    new, n = re.subn(r"(// <opening>[^\n]*\n).*?(// </opening>)",
                     lambda m: m.group(1) + numbers + m.group(2), script, flags=re.S)
    if n != 1:
        sys.exit("gen-plymouth-assets: scionux.script has no <opening> markers")
    with open(path, "w") as f:
        f.write(new)
    print("wrote", os.path.relpath(path, ROOT), "(the opening's numbers)")


def main():
    numbers = opening_numbers()
    for k in SCALES:
        gen_password_assets(k)
        gen_bar(k)
    put_opening(numbers)


if __name__ == "__main__":
    main()
