#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
STUBS="$TMP/bin"
mkdir -p "$STUBS"

cat >"$STUBS/xfconf-query" <<'STUB'
#!/usr/bin/env bash
set -Eeuo pipefail
channel=""
property=""
value=""
list=false
setting=false
while (($#)); do
    case "$1" in
        -c|--channel) channel="$2"; shift 2 ;;
        -p|--property) property="$2"; shift 2 ;;
        -s|--set) value="$2"; setting=true; shift 2 ;;
        -l|--list) list=true; shift ;;
        -t|--type) shift 2 ;;
        -n|--create) shift ;;
        *) shift ;;
    esac
done
state="${BRASIL_TEST_XFCONF_STATE:?}"
if [[ "$list" == "true" ]]; then
    awk -F '\t' -v channel="$channel" '$1 == channel { print $2 }' "$state"
    exit 0
fi
if [[ "$setting" == "true" ]]; then
    temporary="$state.tmp"
    awk -F '\t' -v channel="$channel" -v property="$property" \
        '$1 != channel || $2 != property { print }' "$state" >"$temporary"
    printf '%s\t%s\t%s\n' "$channel" "$property" "$value" >>"$temporary"
    mv "$temporary" "$state"
    exit 0
fi
awk -F '\t' -v channel="$channel" -v property="$property" \
    '$1 == channel && $2 == property { value=$3; found=1 } END { if (found) print value; else exit 1 }' "$state"
STUB

cat >"$STUBS/xfce4-panel" <<'STUB'
#!/usr/bin/env bash
set -Eeuo pipefail
[[ "${1:-}" == "-r" ]]
: >"${BRASIL_TEST_PANEL_RESTART:?}"
STUB

cat >"$STUBS/xfdesktop" <<'STUB'
#!/usr/bin/env bash
set -Eeuo pipefail
[[ "${1:-}" == "--reload" ]]
: >"${BRASIL_TEST_XFDESKTOP_RELOAD:?}"
STUB
chmod 0755 "$STUBS/xfconf-query" "$STUBS/xfce4-panel" "$STUBS/xfdesktop"

cat >"$STUBS/gsettings" <<'STUB'
#!/usr/bin/env bash
set -Eeuo pipefail
case "${1:-}" in
    list-schemas) printf '%s\\n' org.gnome.desktop.interface ;;
    get)
        [[ "${2:-}" == org.gnome.desktop.interface && "${3:-}" == color-scheme ]] || exit 2
        cat "${BRASIL_TEST_GSETTINGS_SCHEME:?}"
        ;;
    *) exit 2 ;;
esac
STUB

cat >"$STUBS/brasil-theme-selector" <<'STUB'
#!/usr/bin/env bash
set -Eeuo pipefail
printf '%s\\n' "$*" >>"${BRASIL_TEST_THEME_SELECTOR_LOG:?}"
STUB
chmod 0755 "$STUBS/gsettings" "$STUBS/brasil-theme-selector"

BRASIL_WALLPAPER="/usr/share/backgrounds/brasil-linux/brasil-wallpaper-claro.jpg"
DEBIAN_DEFAULT="/usr/share/images/desktop-base/default"
MIGRATOR="$ROOT/scripts/brasil-xfce-branding-migrate.sh"

# An untouched 1.0.9 profile whose compatibility backdrop still points to
# Debian's default receives the BRASIL wallpaper and the classic desktop icons.
HOME_DEFAULT="$TMP/home-default"
mkdir -p "$HOME_DEFAULT/.config/xfce4/panel"
cat >"$HOME_DEFAULT/.config/xfce4/panel/whiskermenu-1.rc" <<'RC'
menu-width=640
menu-height=620
recent-items-max=10
RC
STATE_DEFAULT="$TMP/xfconf-default"
printf '%s\\n' "'default'" >"$TMP/default-color-scheme"
cat >"$STATE_DEFAULT" <<STATE
xfce4-panel	/plugins/plugin-2/show-labels	false
xfce4-desktop	/backdrop/screen0/monitor0/image-path	$DEBIAN_DEFAULT
xfce4-desktop	/backdrop/screen0/monitor0/last-image	$DEBIAN_DEFAULT
xfce4-desktop	/backdrop/screen0/monitor0/last-single-image	$DEBIAN_DEFAULT
xfce4-desktop	/backdrop/screen0/monitor0/workspace0/last-image	$BRASIL_WALLPAPER
xfce4-desktop	/backdrop/screen0/monitor0/workspace0/image-style	5
xfce4-desktop	/backdrop/screen0/monitor1/image-path	$DEBIAN_DEFAULT
xfce4-desktop	/backdrop/screen0/monitor1/last-image	$DEBIAN_DEFAULT
xfce4-desktop	/backdrop/screen0/monitor1/last-single-image	$DEBIAN_DEFAULT
STATE
PATH="$STUBS:$PATH" HOME="$HOME_DEFAULT" \
    XDG_CONFIG_HOME="$HOME_DEFAULT/.config" XDG_STATE_HOME="$HOME_DEFAULT/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_DEFAULT" \
    BRASIL_TEST_GSETTINGS_SCHEME="$TMP/default-color-scheme" \
    BRASIL_TEST_THEME_SELECTOR_LOG="$TMP/theme-selector.log" \
    BRASIL_THEME_SELECTOR="$STUBS/brasil-theme-selector" \
    BRASIL_TEST_PANEL_RESTART="$TMP/panel-restarted" \
    BRASIL_TEST_XFDESKTOP_RELOAD="$TMP/desktop-reloaded" \
    bash "$MIGRATOR"

grep -Fqx 'true' <(awk -F '\t' '$1=="xfce4-panel" && $2=="/plugins/plugin-2/show-labels" {print $3}' "$STATE_DEFAULT")
for path in \
    /backdrop/screen0/monitor0/image-path \
    /backdrop/screen0/monitor0/last-image \
    /backdrop/screen0/monitor0/last-single-image \
    /backdrop/screen0/monitor0/workspace0/last-image \
    /backdrop/screen0/monitor1/image-path \
    /backdrop/screen0/monitor1/last-image; do
    grep -Fqx "xfce4-desktop	$path	$BRASIL_WALLPAPER" "$STATE_DEFAULT"
done
for setting in \
    '/desktop-icons/style	2' \
    '/desktop-icons/file-icons/show-home	true' \
    '/desktop-icons/file-icons/show-filesystem	true' \
    '/desktop-icons/file-icons/show-removable	true' \
    '/desktop-icons/file-icons/show-trash	true' \
    '/desktop-icons/icon-size	48'; do
    grep -Fqx "xfce4-desktop	$setting" "$STATE_DEFAULT"
done
grep -Fqx 'menu-width=700' "$HOME_DEFAULT/.config/xfce4/panel/whiskermenu-1.rc"
grep -Fqx 'menu-height=560' "$HOME_DEFAULT/.config/xfce4/panel/whiskermenu-1.rc"
grep -Fqx 'recent-items-max=10' "$HOME_DEFAULT/.config/xfce4/panel/whiskermenu-1.rc"
[[ -e "$TMP/panel-restarted" && -e "$TMP/desktop-reloaded" ]]
grep -Fqx -- '--theme light' "$TMP/theme-selector.log"
grep -Fqx '1.0.12' "$HOME_DEFAULT/.local/state/brasil-linux/xfce-branding-1.0.12"

# Custom wallpaper, icon layout, menu sizing and a hidden Home icon remain
# untouched. Missing secondary icon toggles may still receive safe defaults.
HOME_CUSTOM="$TMP/home-custom"
mkdir -p "$HOME_CUSTOM/.config/xfce4/panel"
cat >"$HOME_CUSTOM/.config/xfce4/panel/whiskermenu-1.rc" <<'RC'
menu-width=620
menu-height=600
recent-items-max=25
RC
CUSTOM_WALLPAPER="$HOME_CUSTOM/Pictures/personal.jpg"
STATE_CUSTOM="$TMP/xfconf-custom"
cat >"$STATE_CUSTOM" <<STATE
xfce4-panel	/plugins/plugin-2/show-labels	true
xfce4-desktop	/backdrop/screen0/monitor0/image-path	$CUSTOM_WALLPAPER
xfce4-desktop	/backdrop/screen0/monitor0/last-image	$CUSTOM_WALLPAPER
xfce4-desktop	/backdrop/screen0/monitor0/last-single-image	$CUSTOM_WALLPAPER
xfce4-desktop	/backdrop/screen0/monitor0/workspace0/last-image	$CUSTOM_WALLPAPER
xfce4-desktop	/desktop-icons/style	1
xfce4-desktop	/desktop-icons/file-icons/show-home	false
xfce4-desktop	/desktop-icons/icon-size	64
STATE
PATH="$STUBS:$PATH" HOME="$HOME_CUSTOM" \
    XDG_CONFIG_HOME="$HOME_CUSTOM/.config" XDG_STATE_HOME="$HOME_CUSTOM/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_CUSTOM" \
    BRASIL_TEST_PANEL_RESTART="$TMP/panel-custom-restarted" \
    BRASIL_TEST_XFDESKTOP_RELOAD="$TMP/desktop-custom-reloaded" \
    bash "$MIGRATOR"

grep -Fqx "xfce4-desktop	/backdrop/screen0/monitor0/image-path	$CUSTOM_WALLPAPER" "$STATE_CUSTOM"
grep -Fqx "xfce4-desktop	/backdrop/screen0/monitor0/workspace0/last-image	$CUSTOM_WALLPAPER" "$STATE_CUSTOM"
grep -Fqx $'xfce4-desktop\t/desktop-icons/style\t1' "$STATE_CUSTOM"
grep -Fqx $'xfce4-desktop\t/desktop-icons/file-icons/show-home\tfalse' "$STATE_CUSTOM"
grep -Fqx $'xfce4-desktop\t/desktop-icons/icon-size\t64' "$STATE_CUSTOM"
grep -Fqx 'menu-width=620' "$HOME_CUSTOM/.config/xfce4/panel/whiskermenu-1.rc"
grep -Fqx 'menu-height=600' "$HOME_CUSTOM/.config/xfce4/panel/whiskermenu-1.rc"
grep -Fqx 'recent-items-max=25' "$HOME_CUSTOM/.config/xfce4/panel/whiskermenu-1.rc"
[[ ! -e "$TMP/panel-custom-restarted" ]]

# Existing dark BRASIL profiles move to prefer-dark if the modern system
# color preference is still at its schema default.
HOME_DARK="$TMP/home-dark"
mkdir -p "$HOME_DARK/.config/xfce4/panel"
STATE_DARK="$TMP/xfconf-dark"
printf '%s\\n' printf 'false\n' >"$TMP/should-not-be-used"
PATH="$STUBS:$PATH" HOME="$HOME_DEFAULT" \
    XDG_CONFIG_HOME="$HOME_DEFAULT/.config" XDG_STATE_HOME="$HOME_DEFAULT/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$TMP/should-not-be-used" \
    BRASIL_TEST_PANEL_RESTART="$TMP/panel-restarted-again" \
    BRASIL_TEST_XFDESKTOP_RELOAD="$TMP/desktop-reloaded-again" \
    bash "$MIGRATOR"
[[ ! -e "$TMP/panel-restarted-again" && ! -e "$TMP/desktop-reloaded-again" ]]

echo "Migração BRASIL Clássico 1.0.12: sincroniza GTK4 sem sobrescrever preferências."
xsettings\\t/Net/ThemeName\\tBRASIL-Classico-Escuro' >"$STATE_DARK"
printf '%s\\n' "'default'" >"$TMP/dark-color-scheme"
PATH="$STUBS:$PATH" HOME="$HOME_DARK" \\
    XDG_CONFIG_HOME="$HOME_DARK/.config" XDG_STATE_HOME="$HOME_DARK/.local/state" \\
    BRASIL_TEST_XFCONF_STATE="$STATE_DARK" \\
    BRASIL_TEST_GSETTINGS_SCHEME="$TMP/dark-color-scheme" \\
    BRASIL_TEST_THEME_SELECTOR_LOG="$TMP/dark-theme-selector.log" \\
    BRASIL_THEME_SELECTOR="$STUBS/brasil-theme-selector" \\
    BRASIL_TEST_PANEL_RESTART="$TMP/dark-panel-restarted" \\
    BRASIL_TEST_XFDESKTOP_RELOAD="$TMP/dark-desktop-reloaded" \\
    bash "$MIGRATOR"
grep -Fqx -- '--theme dark' "$TMP/dark-theme-selector.log"
grep -Fqx '1.0.12' "$HOME_DARK/.local/state/brasil-linux/xfce-branding-1.0.12"

# Preserve an explicit system color-scheme selected independently.
HOME_EXPLICIT="$TMP/home-explicit"
mkdir -p "$HOME_EXPLICIT/.config"
STATE_EXPLICIT="$TMP/xfconf-explicit"
printf '%s\\n' printf 'false\n' >"$TMP/should-not-be-used"
PATH="$STUBS:$PATH" HOME="$HOME_DEFAULT" \
    XDG_CONFIG_HOME="$HOME_DEFAULT/.config" XDG_STATE_HOME="$HOME_DEFAULT/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$TMP/should-not-be-used" \
    BRASIL_TEST_PANEL_RESTART="$TMP/panel-restarted-again" \
    BRASIL_TEST_XFDESKTOP_RELOAD="$TMP/desktop-reloaded-again" \
    bash "$MIGRATOR"
[[ ! -e "$TMP/panel-restarted-again" && ! -e "$TMP/desktop-reloaded-again" ]]

echo "Migração BRASIL Clássico 1.0.10: corrige fundo/ícones e preserva personalizações."
xsettings\\t/Net/ThemeName\\tBRASIL-Classico-Escuro' >"$STATE_EXPLICIT"
printf '%s\\n' "'prefer-light'" >"$TMP/explicit-color-scheme"
PATH="$STUBS:$PATH" HOME="$HOME_EXPLICIT" \\
    XDG_CONFIG_HOME="$HOME_EXPLICIT/.config" XDG_STATE_HOME="$HOME_EXPLICIT/.local/state" \\
    BRASIL_TEST_XFCONF_STATE="$STATE_EXPLICIT" \\
    BRASIL_TEST_GSETTINGS_SCHEME="$TMP/explicit-color-scheme" \\
    BRASIL_TEST_THEME_SELECTOR_LOG="$TMP/explicit-theme-selector.log" \\
    BRASIL_THEME_SELECTOR="$STUBS/brasil-theme-selector" \\
    BRASIL_TEST_PANEL_RESTART="$TMP/explicit-panel-restarted" \\
    BRASIL_TEST_XFDESKTOP_RELOAD="$TMP/explicit-desktop-reloaded" \\
    bash "$MIGRATOR"
[[ ! -e "$TMP/explicit-theme-selector.log" ]]

# Do not overwrite a custom GTK theme, even when color-scheme is default.
HOME_OTHER="$TMP/home-other"
mkdir -p "$HOME_OTHER/.config"
STATE_OTHER="$TMP/xfconf-other"
printf '%s\\n' printf 'false\n' >"$TMP/should-not-be-used"
PATH="$STUBS:$PATH" HOME="$HOME_DEFAULT" \
    XDG_CONFIG_HOME="$HOME_DEFAULT/.config" XDG_STATE_HOME="$HOME_DEFAULT/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$TMP/should-not-be-used" \
    BRASIL_TEST_PANEL_RESTART="$TMP/panel-restarted-again" \
    BRASIL_TEST_XFDESKTOP_RELOAD="$TMP/desktop-reloaded-again" \
    bash "$MIGRATOR"
[[ ! -e "$TMP/panel-restarted-again" && ! -e "$TMP/desktop-reloaded-again" ]]

echo "Migração BRASIL Clássico 1.0.10: corrige fundo/ícones e preserva personalizações."
xsettings\\t/Net/ThemeName\\tAdwaita-dark' >"$STATE_OTHER"
PATH="$STUBS:$PATH" HOME="$HOME_OTHER" \\
    XDG_CONFIG_HOME="$HOME_OTHER/.config" XDG_STATE_HOME="$HOME_OTHER/.local/state" \\
    BRASIL_TEST_XFCONF_STATE="$STATE_OTHER" \\
    BRASIL_TEST_GSETTINGS_SCHEME="$TMP/default-color-scheme" \\
    BRASIL_TEST_THEME_SELECTOR_LOG="$TMP/other-theme-selector.log" \\
    BRASIL_THEME_SELECTOR="$STUBS/brasil-theme-selector" \\
    BRASIL_TEST_PANEL_RESTART="$TMP/other-panel-restarted" \\
    BRASIL_TEST_XFDESKTOP_RELOAD="$TMP/other-desktop-reloaded" \\
    bash "$MIGRATOR"
[[ ! -e "$TMP/other-theme-selector.log" ]]

# The one-time marker prevents repeating migration after a successful run.
printf 'false\n' >"$TMP/should-not-be-used"
PATH="$STUBS:$PATH" HOME="$HOME_DEFAULT" \
    XDG_CONFIG_HOME="$HOME_DEFAULT/.config" XDG_STATE_HOME="$HOME_DEFAULT/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$TMP/should-not-be-used" \
    BRASIL_TEST_PANEL_RESTART="$TMP/panel-restarted-again" \
    BRASIL_TEST_XFDESKTOP_RELOAD="$TMP/desktop-reloaded-again" \
    bash "$MIGRATOR"
[[ ! -e "$TMP/panel-restarted-again" && ! -e "$TMP/desktop-reloaded-again" ]]

echo "Migração BRASIL Clássico 1.0.10: corrige fundo/ícones e preserva personalizações."
