#!/usr/bin/env bash
# Rebuild packages from what this machine has installed, into a pacman repo,
# the way bacman did: each package's files as installed, with pacman's own
# record of it (.PKGINFO from the local database, its install script, an .MTREE).
# Exactly the versions the build machine runs, with no compiling and no network.
#
#   Usage: sudo tools/repackage-installed.sh REPO_DIR [PKG...]
#          (no PKG: every foreign package, i.e. `pacman -Qqm`, minus *-debug)
#
# Writes REPO_DIR/<name>-<ver>-<arch>.pkg.tar.zst, adds them to
# REPO_DIR/sxn-local.db, and lists the names in REPO_DIR/sxn-aur-built.txt, the
# file build-iso.sh appends to packages.x86_64. A package already in the repo at
# the same version is skipped. Edited config files (pacman's MODIFIED backup
# files) go in as edited, so the build prints them: read them before publishing.
set -euo pipefail

[[ $EUID -eq 0 ]] || { echo "run as root (reads root-only files)" >&2; exit 1; }
REPO="${1:?usage: repackage-installed.sh REPO_DIR [PKG...]}"; shift
mkdir -p "$REPO"
DB=/var/lib/pacman/local

if (( $# )); then pkgs=("$@"); else mapfile -t pkgs < <(pacman -Qqm | grep -v -- '-debug$'); fi

# One field of a local-db file (desc or files), one value per line.
# Dependencies the installed packages name by a name no repository has any
# more. The machine runs fine (another package ships the files), but pacman
# would refuse them in the ISO, so the dependency is written as what provides it.
#   appmenu-glib-translator: shipped by the official appmenu-gtk-module since
#   26.x; vala-panel-appmenu 25.04 from the AUR still names the old package.
renamed() {
  case $1 in
    appmenu-glib-translator) echo appmenu-gtk-module ;;
    *) echo "$1" ;;
  esac
}
field() { awk -v f="%$2%" '$0 == f {on = 1; next} /^%/ {on = 0} on && NF' "$1"; }

made=0; skipped=0
for name in "${pkgs[@]}"; do
  ver="$(pacman -Q "$name" | awk '{print $2}')"
  dir="$DB/$name-$ver"
  arch="$(field "$dir/desc" ARCH)"
  out="$REPO/$name-$ver-$arch.pkg.tar.zst"
  if [[ -e $out ]]; then skipped=$((skipped + 1)); continue; fi

  stage="$(mktemp -d)"
  {
    echo "# Repackaged by Scionux tools/repackage-installed.sh from an installed system"
    echo "pkgname = $name"
    base="$(field "$dir/desc" BASE)"; echo "pkgbase = ${base:-$name}"
    echo "xdata = pkgtype=pkg"
    echo "pkgver = $ver"
    echo "pkgdesc = $(field "$dir/desc" DESC)"
    url="$(field "$dir/desc" URL)"; [[ -n $url ]] && echo "url = $url"
    echo "builddate = $(field "$dir/desc" BUILDDATE)"
    echo "packager = $(field "$dir/desc" PACKAGER)"
    # a package with no files has no %SIZE%; pacman wants 0, not nothing
    size="$(field "$dir/desc" SIZE)"; echo "size = ${size:-0}"
    echo "arch = $arch"
    while read -r v; do echo "license = $v"; done < <(field "$dir/desc" LICENSE)
    while read -r v; do echo "group = $v"; done < <(field "$dir/desc" GROUPS)
    while read -r v; do echo "replaces = $v"; done < <(field "$dir/desc" REPLACES)
    while read -r v; do echo "conflict = $v"; done < <(field "$dir/desc" CONFLICTS)
    while read -r v; do echo "provides = $v"; done < <(field "$dir/desc" PROVIDES)
    while read -r v; do echo "backup = ${v%%	*}"; done < <(field "$dir/files" BACKUP)
    while read -r v; do echo "depend = $(renamed "$v")"; done < <(field "$dir/desc" DEPENDS)
    while read -r v; do echo "optdepend = $v"; done < <(field "$dir/desc" OPTDEPENDS)
  } > "$stage/.PKGINFO"
  [[ -f $dir/install ]] && cp "$dir/install" "$stage/.INSTALL"

  # The files as installed, listed by the package (directories included, so
  # -n keeps tar from adding anything they hold that isn't the package's).
  field "$dir/files" FILES > "$stage/list"
  missing="$(while read -r f; do [[ -e /$f || -L /$f ]] || echo "$f"; done < "$stage/list")"
  if [[ -n $missing ]]; then
    echo "!! $name: files gone from disk, packaged without them:" >&2
    sed 's/^/     /' <<<"$missing" >&2
    grep -vxFf <(printf '%s\n' "$missing") "$stage/list" > "$stage/list.ok" || true
    mv "$stage/list.ok" "$stage/list"
  fi
  modified="$(pacman -Qii "$name" | awk '/^MODIFIED/ {print $2}')"
  [[ -n $modified ]] && echo "!! $name: edited config files go in as edited: $modified" >&2

  meta=(.PKGINFO); [[ -f $stage/.INSTALL ]] && meta+=(.INSTALL)
  # The files as installed, then an .MTREE of metadata and files together (what
  # pacman -Qkk checks against), then one archive: metadata first, as makepkg.
  bsdtar -C / -cnf "$stage/files.tar" -T "$stage/list"
  ( cd "$stage" && bsdtar -cnf meta.tar "${meta[@]}" )
  bsdtar -cf - --format=mtree \
      --options='!all,use-set,type,uid,gid,mode,time,size,md5,sha256,link' \
      @"$stage/meta.tar" @"$stage/files.tar" | gzip -c -f -n > "$stage/.MTREE"
  ( cd "$stage" && bsdtar -cnf meta.tar "${meta[@]}" .MTREE )
  bsdtar -cf - @"$stage/meta.tar" @"$stage/files.tar" | zstd -q -T0 -19 -c > "$out"
  rm -rf "$stage"
  echo "== $name $ver"
  made=$((made + 1))
done

# The repo database, and the names build-iso.sh installs from it.
repo-add -q -R "$REPO/sxn-local.db.tar.zst" "$REPO"/*.pkg.tar.zst
for f in "$REPO"/*.pkg.tar.zst; do bsdtar -xOf "$f" .PKGINFO | awk '$1 == "pkgname" {print $3}'; done \
  | sort -u > "$REPO/sxn-aur-built.txt"
echo "repackaged $made, already there $skipped; repo: $REPO ($(wc -l < "$REPO/sxn-aur-built.txt") packages)"
