#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

for command in bash dpkg-deb grep; do
    command -v "$command" >/dev/null || {
        echo "Dependência ausente: $command" >&2
        exit 1
    }
done

OUTPUT="$TMP/packages"
bash "$ROOT/scripts/build-brasil-packages.sh" "$OUTPUT" >/dev/null
PACKAGE="$(find "$OUTPUT" -maxdepth 1 -type f -name 'brasil-xfce-branding_*.deb' -print -quit)"
[[ -s "$PACKAGE" ]]
EXTRACTED="$TMP/extracted"
dpkg-deb -x "$PACKAGE" "$EXTRACTED"

APP="$EXTRACTED/usr/libexec/brasil-linux/brasil-welcome"
AUTOSTART="$EXTRACTED/etc/skel/.config/autostart/brasil-welcome.desktop"
[[ -x "$APP" && -s "$AUTOSTART" ]]
grep -Fqx 'Exec=/usr/libexec/brasil-linux/brasil-welcome' "$AUTOSTART"
grep -Fqx 'OnlyShowIn=XFCE;' "$AUTOSTART"
grep -Fqx 'NoDisplay=true' "$AUTOSTART"
[[ ! -e "$EXTRACTED/etc/xdg/autostart/brasil-welcome.desktop" ]]

mkdir -p "$TMP/bin" "$TMP/home"
cat >"$TMP/bin/xdg-open" <<'SH'
#!/bin/sh
printf '%s\n' "$*" >> "$CALLS"
[ "${FAIL_OPEN:-0}" != 1 ]
SH
chmod +x "$TMP/bin/xdg-open"
export CALLS="$TMP/calls"
export HOME="$TMP/home"
export XDG_STATE_HOME="$TMP/state"
export PATH="$TMP/bin:$PATH"
"$APP"
"$APP"
[[ "$(wc -l <"$CALLS")" -eq 1 ]]
grep -Fqx '/usr/share/brasil-linux/ajuda/comecar.html' "$CALLS"
MARKER="$XDG_STATE_HOME/brasil-linux/welcome-1.0"
[[ -f "$MARKER" && "$(stat -c '%a' "$MARKER")" == 600 ]]

rm -rf "$XDG_STATE_HOME"
export FAIL_OPEN=1
if "$APP"; then
    echo "A falha ao abrir o guia deveria ser propagada." >&2
    exit 1
fi
[[ ! -e "$MARKER" ]]
export FAIL_OPEN=0
"$APP"
[[ -f "$MARKER" ]]
[[ "$(wc -l < "$CALLS")" -eq 3 ]]

echo "Boas-vindas de primeira sessão: pacote, /etc/skel, execução única e nova tentativa após falha validados."
