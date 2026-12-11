#!/bin/bash
# rofi script-mode: files + folders under $HOME, used in the combi on F4
# (XF86LaunchB → ~/.local/bin/rofi-toggle.sh). Selecting an entry opens it
# with xdg-open (folders → file manager).
#
# Listing uses fd: skips hidden files and .gitignore'd stuff; extra excludes
# live in ~/.config/rofi/files.ignore (gitignore syntax).

if [ -n "$ROFI_INFO" ]; then
    # Entry chosen: open it detached so rofi can close immediately.
    setsid -f xdg-open "$ROFI_INFO" >/dev/null 2>&1
    exit 0
fi

cd "$HOME" || exit 1   # ignore-file patterns are relative to the cwd

# Speed: serve the cached list instantly, rebuild it in the background for the
# next launch (so a brand-new file appears from the next F4 press on).
cache="${XDG_CACHE_HOME:-$HOME/.cache}/rofi-files.list"
if [ -z "$1" ] && [ -s "$cache" ]; then
    echo -en "\0no-custom\x1ftrue\n"
    cat "$cache"
    setsid -f "$0" --rebuild >/dev/null 2>&1
    exit 0
fi
if [ "$1" != "--rebuild" ]; then
    "$0" --rebuild; echo -en "\0no-custom\x1ftrue\n"; cat "$cache"   # first run: no cache yet
    exit 0
fi

# one rebuild at a time; each writes its own temp file, then swaps it in
exec 9>"$cache.lock"; flock -n 9 || exit 0
tmp=$(mktemp "$cache.XXXXXX") || exit 1

ignore="$HOME/.config/rofi/files.ignore"
fd --type f --type d --absolute-path --color never \
   ${ignore:+--ignore-file "$ignore"} . "$HOME" 2>/dev/null |
awk -v home="$HOME" '
{
    path = $0; isdir = 0
    if (path ~ /\/$/) { isdir = 1; path = substr(path, 1, length(path)-1) }
    n = split(path, parts, "/"); name = parts[n]
    dir = substr(path, 1, length(path) - length(name) - 1)
    sub("^" home, "~", dir)

    if (isdir) icon = "folder"
    else {
        ext = tolower(name); if (!sub(/.*\./, "", ext)) ext = ""
        icon = "text-x-generic"
        if (ext ~ /^(png|jpe?g|gif|webp|svg|bmp|tiff?|heic|ico|xcf)$/)          icon = "image-x-generic"
        else if (ext ~ /^(mp4|mkv|webm|mov|avi|m4v|flv|wmv)$/)                  icon = "video-x-generic"
        else if (ext ~ /^(mp3|flac|wav|ogg|opus|m4a|aac|aiff?)$/)               icon = "audio-x-generic"
        else if (ext == "pdf")                                                  icon = "application-pdf"
        else if (ext ~ /^(zip|tar|gz|tgz|xz|bz2|zst|7z|rar|deb|rpm)$/)          icon = "package-x-generic"
        else if (ext ~ /^(docx?|odt|rtf)$/)                                     icon = "x-office-document"
        else if (ext ~ /^(xlsx?|ods|csv)$/)                                     icon = "x-office-spreadsheet"
        else if (ext ~ /^(pptx?|odp|key)$/)                                     icon = "x-office-presentation"
        else if (ext ~ /^(sh|bash|zsh|fish)$/)                                  icon = "text-x-script"
        else if (ext == "py")                                                   icon = "text-x-python"
        else if (ext ~ /^(js|mjs|ts|tsx|jsx)$/)                                 icon = "text-x-javascript"
        else if (ext ~ /^(html?|css)$/)                                         icon = "text-html"
        else if (ext ~ /^(c|h|cpp|hpp|rs|go|java|dart|kt|swift|rb|lua)$/)      icon = "text-x-script"
        else if (ext == "md")                                                   icon = "text-x-markdown"
        else if (ext ~ /^(json|ya?ml|toml|ini|conf|xml|rasi)$/)                 icon = "text-x-generic"
        else if (ext == "desktop")                                              icon = "application-x-desktop"
    }
    # shown: file name; also searchable (meta): its folder path
    printf "%s\0icon\x1f%s\x1finfo\x1f%s\x1fmeta\x1f%s\n", name, icon, path, dir
}' > "$tmp" && mv -f "$tmp" "$cache" || rm -f "$tmp"
