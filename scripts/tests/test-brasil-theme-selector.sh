#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SCRIPT="$ROOT/scripts/brasil-theme-selector.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
BIN="$TMP/bin"
mkdir -p "$BIN"

cat >"$BIN/xfconf-query" <<'STUB'
#!/usr/bin/env bash
set -Eeuo pipefail
printf '%s\n' "$*" >>"${BRASIL_TEST_LOG:?}"
STUB
cat >"$BIN/notify-send" <<'STUB'
#!/usr/bin/env bash
exit 0
STUB
cat >"$BIN/zenity" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "${BRASIL_TEST_ZENITY_CHOICE:?}"
STUB
chmod 0755 "$BIN/"*

LOG="$TMP/xfconf.log"
PATH="$BIN:$PATH" BRASIL_TEST_LOG="$LOG" bash "$SCRIPT" --theme dark
grep -Fq -- '--channel xsettings --property /Net/ThemeName --create --type string --set BRASIL-Classico-Escuro' "$LOG"
grep -Fq -- '--channel xfwm4 --property /general/theme --create --type string --set BRASIL-Classico-Escuro' "$LOG"

: >"$LOG"
PATH="$BIN:$PATH" BRASIL_TEST_LOG="$LOG" bash "$SCRIPT" --theme light
grep -Fq -- '--channel xsettings --property /Net/ThemeName --create --type string --set BRASIL-Classico' "$LOG"
grep -Fq -- '--channel xfwm4 --property /general/theme --create --type string --set BRASIL-Classico' "$LOG"

: >"$LOG"
PATH="$BIN:$PATH" DISPLAY=:99 BRASIL_TEST_LOG="$LOG" BRASIL_TEST_ZENITY_CHOICE="BRASIL Clássico Escuro" bash "$SCRIPT"
grep -Fq -- '--channel xsettings --property /Net/ThemeName --create --type string --set BRASIL-Classico-Escuro' "$LOG"
grep -Fq -- '--channel xfwm4 --property /general/theme --create --type string --set BRASIL-Classico-Escuro' "$LOG"

if PATH="$BIN:$PATH" BRASIL_TEST_LOG="$LOG" bash "$SCRIPT" --theme unknown >/dev/null 2>&1; then
    echo "ERRO: o seletor aceitou um tema inexistente." >&2
    exit 1
fi

echo "Seletor gráfico BRASIL: temas claro/escuro aplicados em GTK e Xfwm4."
