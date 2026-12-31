#!/bin/sh
set -eu

# Seeded only into new accounts through /etc/skel; do not disturb existing users.
[ -n "${HOME:-}" ] || exit 0
state_home="${XDG_STATE_HOME:-$HOME/.local/state}"
state_dir="$state_home/brasil-linux"
marker="$state_dir/welcome-1.0"

[ -e "$marker" ] && exit 0
command -v xdg-open >/dev/null 2>&1 || exit 0

umask 077
mkdir -p "$state_dir"
# noclobber makes the first-session marker atomic if startup is triggered twice.
if (
    set -C
    : >"$marker"
) 2>/dev/null; then
    if xdg-open /usr/share/brasil-linux/ajuda/comecar.html >/dev/null 2>&1; then
        chmod 600 "$marker"
    else
        rm -f "$marker"
        exit 1
    fi
fi
