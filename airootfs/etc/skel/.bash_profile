# Scionux: load .profile/.bashrc, then auto-start X on the first virtual terminal.
[[ -f ~/.profile ]] && . ~/.profile
[[ -f ~/.bashrc ]] && . ~/.bashrc
if [[ -z ${DISPLAY:-} && ${XDG_SESSION_TYPE:-tty} == "tty" && ${XDG_VTNR:-0} -eq 1 ]]; then
  exec startx
fi
