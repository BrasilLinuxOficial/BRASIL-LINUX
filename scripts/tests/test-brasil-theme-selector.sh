#!/usr/bin/env bash
set -Eeuo pipefail
trap 'status=$?; echo "ERRO: test-brasil-theme-selector.sh falhou na linha ${LINENO}: ${BASH_COMMAND} (status ${status})." >&2; exit "$status"' ERR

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
if [[ "$*" == *"--property /Net/ThemeName"* && "$*" != *"--set"* ]]; then
    printf '%s' "${BRASIL_TEST_ACTIVE_THEME:-}"
fi
STUB

cat >"$BIN/notify-send" <<'STUB'
#!/usr/bin/env bash
exit 0
STUB

cat >"$BIN/zenity" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"${BRASIL_TEST_ZENITY_LOG:?}"
printf '%s\n' "${BRASIL_TEST_ZENITY_CHOICE:?}"
STUB
chmod 0755 "$BIN/"*

LOG="$TMP/xfconf.log"
HOME_DARK="$TMP/home-dark"
mkdir -p "$HOME_DARK/.config/gtk-3.0"
cat >"$HOME_DARK/.config/gtk-3.0/settings.ini" <<'INI'
[Settings]
gtk-theme-name=OldTheme
gtk-icon-theme-name=breeze
gtk-font-name=Sans 11
gtk-application-prefer-dark-theme=false
gtk-key-theme-name=Emacs

[Other]
keep-this=value
INI
chmod 0750 "$HOME_DARK/.config/gtk-3.0"
chmod 0640 "$HOME_DARK/.config/gtk-3.0/settings.ini"

PATH="$BIN:$PATH" HOME="$HOME_DARK" XDG_CONFIG_HOME="$HOME_DARK/.config" BRASIL_TEST_LOG="$LOG" bash "$SCRIPT" --theme dark
grep -Fq -- '--channel xsettings --property /Net/ThemeName --create --type string --set BRASIL-Classico-Escuro' "$LOG"
grep -Fq -- '--channel xfwm4 --property /general/theme --create --type string --set BRASIL-Classico-Escuro' "$LOG"
grep -Fqx 'gtk-theme-name=BRASIL-Classico-Escuro' "$HOME_DARK/.config/gtk-3.0/settings.ini"
grep -Fqx 'gtk-application-prefer-dark-theme=true' "$HOME_DARK/.config/gtk-3.0/settings.ini"
grep -Fqx 'gtk-font-name=Sans 11' "$HOME_DARK/.config/gtk-3.0/settings.ini"
grep -Fqx 'gtk-key-theme-name=Emacs' "$HOME_DARK/.config/gtk-3.0/settings.ini"
grep -Fqx 'keep-this=value' "$HOME_DARK/.config/gtk-3.0/settings.ini"
[[ "$(stat -c '%a' "$HOME_DARK/.config/gtk-3.0")" == "750" ]]
[[ "$(stat -c '%a' "$HOME_DARK/.config/gtk-3.0/settings.ini")" == "640" ]]

: >"$LOG"
HOME_LIGHT="$TMP/home-light"
PATH="$BIN:$PATH" HOME="$HOME_LIGHT" XDG_CONFIG_HOME="$HOME_LIGHT/.config" BRASIL_TEST_LOG="$LOG" bash "$SCRIPT" --theme light
grep -Fq -- '--channel xsettings --property /Net/ThemeName --create --type string --set BRASIL-Classico' "$LOG"
grep -Fq -- '--channel xfwm4 --property /general/theme --create --type string --set BRASIL-Classico' "$LOG"
grep -Fqx '[Settings]' "$HOME_LIGHT/.config/gtk-3.0/settings.ini"
grep -Fqx 'gtk-theme-name=BRASIL-Classico' "$HOME_LIGHT/.config/gtk-3.0/settings.ini"
grep -Fqx 'gtk-application-prefer-dark-theme=false' "$HOME_LIGHT/.config/gtk-3.0/settings.ini"

: >"$LOG"
HOME_GUI="$TMP/home-gui"
PATH="$BIN:$PATH" HOME="$HOME_GUI" XDG_CONFIG_HOME="$HOME_GUI/.config" DISPLAY=:99 BRASIL_TEST_LOG="$LOG" \
    BRASIL_TEST_ZENITY_LOG="$TMP/zenity.log" \
    BRASIL_TEST_ACTIVE_THEME="BRASIL-Classico-Escuro" \
    BRASIL_TEST_ZENITY_CHOICE="BRASIL Clássico Escuro" bash "$SCRIPT"
grep -Fq -- '--channel xsettings --property /Net/ThemeName --create --type string --set BRASIL-Classico-Escuro' "$LOG"
grep -Fq -- '--channel xfwm4 --property /general/theme --create --type string --set BRASIL-Classico-Escuro' "$LOG"
grep -Fqx 'gtk-application-prefer-dark-theme=true' "$HOME_GUI/.config/gtk-3.0/settings.ini"
grep -Fq -- '--print-column=2' "$TMP/zenity.log"
grep -Fq 'FALSE BRASIL Clássico (Claro)' "$TMP/zenity.log"
grep -Fq 'TRUE BRASIL Clássico Escuro' "$TMP/zenity.log"

if PATH="$BIN:$PATH" HOME="$TMP/home-invalid" BRASIL_TEST_LOG="$LOG" bash "$SCRIPT" --theme unknown >/dev/null 2>&1; then
    echo "ERRO: o seletor aceitou um tema inexistente." >&2
    exit 1
fi

echo "Seletor gráfico BRASIL: claro/escuro, coluna retornada, modo ativo e preferências preservadas."
