#!/bin/sh
set -eu

SESSION_FILE="${BRASIL_XFCE_SESSION_FILE:-/usr/share/xsessions/xfce.desktop}"
SDDM_HOME="${BRASIL_SDDM_HOME:-}"

[ -s "$SESSION_FILE" ] || exit 0

if [ -z "$SDDM_HOME" ]; then
    SDDM_ENTRY="$(getent passwd sddm || true)"
    [ -n "$SDDM_ENTRY" ] || {
        echo "ERRO: usuário de sistema sddm não encontrado." >&2
        exit 1
    }
    SDDM_HOME="$(printf '%s\n' "$SDDM_ENTRY" | cut -d: -f6)"
fi

case "$SDDM_HOME" in
    /var/lib/sddm) ;;
    *)
        echo "ERRO: diretório de estado SDDM inesperado: $SDDM_HOME" >&2
        exit 1
        ;;
esac

SDDM_ENTRY="$(getent passwd sddm || true)"
[ -n "$SDDM_ENTRY" ] || {
    echo "ERRO: usuário de sistema sddm não encontrado." >&2
    exit 1
}
SDDM_GROUP="$(printf '%s\n' "$SDDM_ENTRY" | cut -d: -f4)"
SDDM_USER="$(printf '%s\n' "$SDDM_ENTRY" | cut -d: -f1)"
STATE_FILE="$SDDM_HOME/state.conf"

install -d -m 0755 -o "$SDDM_USER" -g "$SDDM_GROUP" "$SDDM_HOME"
TMP_STATE="$(mktemp "$SDDM_HOME/.state.conf.XXXXXX")"
trap 'rm -f "$TMP_STATE"' EXIT HUP INT TERM

if [ -f "$STATE_FILE" ] && [ ! -L "$STATE_FILE" ]; then
    awk '
        BEGIN { in_last = 0; found_last = 0; wrote_session = 0 }
        /^\[Last\][[:space:]]*$/ {
            in_last = 1
            found_last = 1
            print
            next
        }
        /^\[/ {
            if (in_last && !wrote_session) {
                print "Session=xfce.desktop"
                wrote_session = 1
            }
            in_last = 0
        }
        in_last && /^Session=/ {
            if (!wrote_session) {
                print "Session=xfce.desktop"
                wrote_session = 1
            }
            next
        }
        { print }
        END {
            if (!found_last) {
                print "[Last]"
                print "Session=xfce.desktop"
            } else if (in_last && !wrote_session) {
                print "Session=xfce.desktop"
            }
        }
    ' "$STATE_FILE" >"$TMP_STATE"
else
    printf '%s\n' '[Last]' 'Session=xfce.desktop' >"$TMP_STATE"
fi

chmod 0640 "$TMP_STATE"
chown "$SDDM_USER:$SDDM_GROUP" "$TMP_STATE"
mv -f "$TMP_STATE" "$STATE_FILE"
trap - EXIT HUP INT TERM
