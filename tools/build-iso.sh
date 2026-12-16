#!/usr/bin/env bash
# Build the Scionux archiso.
#
# Usage: sudo bash scionux/tools/build-iso.sh [OUT_DIR]
#
# Work dir: $SXN_BUILD/archiso-work, SXN_BUILD being ~/scionux-build of the user
#   who ran sudo unless set: the home partition, not the root one (a build
#   needs ~25 GB; real disk, not tmpfs — avoids OOM on /tmp)
# Out dir:  /run/media/craftworkson/space2/archiso-out  (or $1 if given)
# SXN_LOCAL: the local repo, when it isn't on space2 (e.g. one made by
#   tools/repackage-installed.sh); [sxn-local] reads it for this build only.
#
# Storage: the "space2" external drive is the sole source of truth.
#   - sxn-local (AUR repo)  → /run/media/craftworkson/space2/sxn-local
#   - archiso-out (ISO output) → /run/media/craftworkson/space2/archiso-out
# pacman download cache uses mkarchiso's default (per-build chroot cache inside
# WORK_DIR, wiped between runs). /mnt/storage is NOT used by this script.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROFILE_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
SXN_BUILD="${SXN_BUILD:-$(getent passwd "${SUDO_USER:-$USER}" | cut -d: -f6)/scionux-build}"
WORK_DIR="$SXN_BUILD/archiso-work"
SXN_LOCAL="${SXN_LOCAL:-/run/media/craftworkson/space2/sxn-local}"

[[ $EUID -eq 0 ]] || { echo "Run as root: sudo bash scionux/tools/build-iso.sh"; exit 1; }

# ---------------------------------------------------------------------------
# Sanity-check the sxn-local repo exists. pacman.conf hardcodes the same
# path (Server = file:///run/media/craftworkson/space2/sxn-local), so if the
# space2 drive isn't mounted we fail fast with a clear message.
# ---------------------------------------------------------------------------
if [[ ! -e "$SXN_LOCAL/sxn-local.db" ]]; then
    echo "ERROR: sxn-local.db not found at $SXN_LOCAL" >&2
    echo "  Mount the space2 external drive, then rerun." >&2
    echo "  Build the repo if missing: bash scionux/tools/build-aur-repo.sh $SXN_LOCAL" >&2
    exit 1
fi

echo "==> sxn-local: $SXN_LOCAL"

OUT_DIR="${1:-/run/media/craftworkson/space2/archiso-out}"
mkdir -p "$OUT_DIR"

echo "==> Cleaning previous work dir: $WORK_DIR"
rm -rf "$WORK_DIR"
# the build area belongs to the user, though root makes the work dir in it
[[ -d $SXN_BUILD ]] || install -d -o "${SUDO_USER:-root}" -g "$(id -gn "${SUDO_USER:-root}")" "$SXN_BUILD"

# ---------------------------------------------------------------------------
# Merge AUR-built package names into packages.x86_64 so mkarchiso installs
# them from [sxn-local]. build-aur-repo.sh produces sxn-aur-built.txt
# but that file can drift (entries appended on "skip-already-built" detection
# are never removed when the .pkg.tar.zst is later deleted). The repo db can
# also list phantoms. Filter against actual on-disk artifacts so mkarchiso
# never asks pacman for a file the repo can't serve. Restore the original
# packages.x86_64 on exit via trap (covers success + failure paths).
# ---------------------------------------------------------------------------
PACKAGES_FILE="$PROFILE_DIR/packages.x86_64"
AUR_BUILT="$SXN_LOCAL/sxn-aur-built.txt"
PACKAGES_BACKUP="$(mktemp -t sxn-packages.XXXXXX)"
FILTERED_BUILT="$(mktemp -t sxn-built-filtered.XXXXXX)"
cp "$PACKAGES_FILE" "$PACKAGES_BACKUP"
trap 'cp "$PACKAGES_BACKUP" "$PACKAGES_FILE"; rm -f "$PACKAGES_BACKUP" "$FILTERED_BUILT"' EXIT

if [[ -f "$AUR_BUILT" ]]; then
    phantom=()
    while IFS= read -r pkg; do
        [[ -z "$pkg" ]] && continue
        if compgen -G "$SXN_LOCAL/${pkg}-*.pkg.tar.zst" >/dev/null; then
            printf '%s\n' "$pkg" >> "$FILTERED_BUILT"
        else
            phantom+=("$pkg")
        fi
    done < "$AUR_BUILT"

    if (( ${#phantom[@]} > 0 )); then
        echo "WARNING: ${#phantom[@]} entries in $AUR_BUILT have no .pkg.tar.zst on disk:" >&2
        printf '    %s\n' "${phantom[@]}" >&2
        echo "    These will be skipped. Heal by rerunning:" >&2
        echo "      bash scionux/tools/build-aur-repo.sh $SXN_LOCAL" >&2
        echo "    (idempotent — only rebuilds what's missing)" >&2
    fi

    new_count=$(grep -vxFf "$PACKAGES_BACKUP" "$FILTERED_BUILT" 2>/dev/null | grep -cv '^[[:space:]]*$' || true)
    {
        printf '\n# --- AUR packages (auto-appended by build-iso.sh from %s) ---\n' "$AUR_BUILT"
        grep -vxFf "$PACKAGES_BACKUP" "$FILTERED_BUILT"
    } >> "$PACKAGES_FILE"
    echo "==> AUR pkg names merged into packages.x86_64: $new_count new entries (on-disk verified)"
else
    echo "WARNING: $AUR_BUILT not found." >&2
    echo "         AUR pkgs (calamares, yay, brave-bin, ...) will be ABSENT from the ISO." >&2
    echo "         Run: bash scionux/tools/build-aur-repo.sh $SXN_LOCAL" >&2
fi

echo "==> Building Scionux ISO"
echo "    profile : $PROFILE_DIR"
echo "    work    : $WORK_DIR"
echo "    out     : $OUT_DIR"
echo

# pacman.conf names the space2 repo; this build reads $SXN_LOCAL instead.
PACMAN_CONF="$(mktemp -t sxn-pacman.XXXXXX)"
sed "s|^Server = file://.*/sxn-local\$|Server = file://$SXN_LOCAL|" "$PROFILE_DIR/pacman.conf" > "$PACMAN_CONF"
trap 'cp "$PACKAGES_BACKUP" "$PACKAGES_FILE"; rm -f "$PACKAGES_BACKUP" "$FILTERED_BUILT" "$PACMAN_CONF"' EXIT
grep -q "^Server = file://$SXN_LOCAL\$" "$PACMAN_CONF" || { echo "ERROR: no [sxn-local] Server line to point at $SXN_LOCAL" >&2; exit 1; }

mkarchiso -v -C "$PACMAN_CONF" -w "$WORK_DIR" -o "$OUT_DIR" "$PROFILE_DIR"

echo
echo "==> Done."
ls -lh "$OUT_DIR"/*.iso 2>/dev/null || echo "(no ISO found in $OUT_DIR)"
