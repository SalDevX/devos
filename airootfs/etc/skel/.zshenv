# ────────────── ~/.zshenv ──────────────
# Loaded for EVERY zsh instance — interactive, non-interactive, scripts.
# Keep this lean: only what scripts and tools need.
# Never produce output here (breaks scp, rsync, etc.)

# ── Cargo (must come before PATH build) ──
[[ -f "$HOME/.cargo/env" ]] && . "$HOME/.cargo/env"

# ── XDG Base Dirs ──
export XDG_CONFIG_HOME="$HOME/.config"
export XDG_CACHE_HOME="$HOME/.cache"
export XDG_DATA_HOME="$HOME/.local/share"
export XDG_STATE_HOME="$HOME/.local/state"

# ── PATH ──
typeset -U path  # zsh deduplicates automatically
path=(
  "$HOME/go/bin"
  "$HOME/bin"
  "$HOME/.local/bin"
  "$HOME/.cargo/bin"
  "$HOME/.npm-global/bin"
  "$HOME/.local/share/gem/ruby/3.3.0/bin"
  "/usr/local/sbin"
  "/usr/local/bin"
  "/usr/bin"
  "/bin"
  "/sbin"
  $path
)
export PATH

# ── Core env ──
export LANG="en_US.UTF-8"
export EDITOR="nvim"
export VISUAL="nvim"
export GPG_TTY="$(tty)"

# ── Reverse engineering (REA) ──
export GHIDRA_INSTALL_DIR="/opt/ghidra"

# ── Tmux ──
export TMUX_PLUGIN_MANAGER_PATH="$HOME/.tmux/plugins"
export TMUX_CONF="$HOME/.tmux/.tmux.conf"

# ── Audio ──
export LADSPA_PATH="/usr/lib/ladspa"

# ── Misc ──
# SDDM (installed system) sets XAUTHORITY to its own per-session cookie file and
# its Xsession re-execs THIS login shell — so never clobber an inherited value
# or the X session can't authenticate to :0 ("Authorization required" -> the
# greeter bounces straight back to login). Default to ~/.Xauthority only when
# unset, i.e. the live-ISO agetty->startx path.
export XAUTHORITY="${XAUTHORITY:-$HOME/.Xauthority}"
# Personal values (registration codes, tokens) belong in ~/.zshenv.secret
# (sourced below if present, never shipped) — not here.

# ── Secrets (gitignored) ──
[[ -f "$HOME/.zshenv.secret" ]] && source "$HOME/.zshenv.secret"
export FREETYPE_PROPERTIES="truetype:interpreter-version=40 autofitter:no-stem-darkening=0 cff:no-stem-darkening=0"
