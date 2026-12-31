#!/usr/bin/env bash
set -Eeuo pipefail

trap 'status=$?; echo "ERRO: test-xfce-branding-migration.sh falhou na linha ${LINENO}: ${BASH_COMMAND} (status ${status})." >&2; if [[ -s "$TMP/default-migration.trace" ]]; then echo "===== Xfconf migration trace =====" >&2; grep -nE "sync_icon_theme|current_theme|current_icon_theme|old_show_labels|show-labels|old_start_plugin|plugin-1|STATE_FILE|xfconf-query --channel xsettings|xfconf-query --channel xfce4-panel" "$TMP/default-migration.trace" | tail -n 140 >&2; fi; if [[ -s "$TMP/xfconf-query.trace" ]]; then echo "===== Xfconf query trace =====" >&2; cat "$TMP/xfconf-query.trace" >&2; fi; if [[ -n "${STATE_DEFAULT:-}" && -f "${STATE_DEFAULT:-}" ]]; then echo "===== Xfconf default =====" >&2; cat "$STATE_DEFAULT" >&2; fi; if [[ -n "${HOME_DEFAULT:-}" ]]; then echo "===== State markers =====" >&2; find "$HOME_DEFAULT/.local/state/brasil-linux" -maxdepth 1 -type f -printf "%f\\n" 2>/dev/null | sort >&2 || true; fi; exit "$status"' ERR

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
STUBS="$TMP/bin"
NM_PROC_EMPTY="$TMP/proc-empty"
mkdir -p "$STUBS" "$NM_PROC_EMPTY"
export BRASIL_NM_PROC_ROOT="$NM_PROC_EMPTY"
export BRASIL_XFCE_PANEL_WAIT_ATTEMPTS=0

cat >"$STUBS/xfconf-query" <<'STUB'
#!/usr/bin/env bash
set -Eeuo pipefail
channel=""
property=""
list=false
reset=false
setting=false
force_array=false
set_values=()
while (($#)); do
    case "$1" in
        -c|--channel) channel="$2"; shift 2 ;;
        -p|--property) property="$2"; shift 2 ;;
        -s|--set) set_values+=("$2"); setting=true; shift 2 ;;
        -l|--list) list=true; shift ;;
        -t|--type) shift 2 ;;
        -n|--create) shift ;;
        -r|--reset) reset=true; shift ;;
        -a|--force-array) force_array=true; shift ;;
        *) shift ;;
    esac
done
state="${BRASIL_TEST_XFCONF_STATE:?}"
if [[ -n "${BRASIL_TEST_XFCONF_TRACE_FILE:-}" ]]; then
    {
        printf 'CALL channel=%q property=%q state=%q\n' "$channel" "$property" "$state"
        if [[ "$list" != "true" ]]; then
            awk -F '\t' -v ch="$channel" -v prop="$property" '
                $1 == ch && $2 == prop { printf "MATCH value=<%s> marker=<%s>\n", $3, $4; found=1 }
                END { if (!found) print "NO_MATCH" }
            ' "$state"
        fi
    } >>"$BRASIL_TEST_XFCONF_TRACE_FILE"
fi
if [[ "$list" == "true" ]]; then
    if [[ "$channel" == "xfce4-panel" && -n "${BRASIL_TEST_XFCONF_LIST_DELAY_FILE:-}" ]]; then
        list_count=0
        [[ -f "$BRASIL_TEST_XFCONF_LIST_DELAY_FILE" ]] && read -r list_count <"$BRASIL_TEST_XFCONF_LIST_DELAY_FILE"
        list_count=$((list_count + 1))
        printf '%s\n' "$list_count" >"$BRASIL_TEST_XFCONF_LIST_DELAY_FILE"
        if ((list_count < ${BRASIL_TEST_XFCONF_LIST_DELAY:-1})); then
            awk -F '\t' -v wanted_channel="$channel" '$1 == wanted_channel { print $2 }' "$state" |
                grep -vE '^/plugins/plugin-4(/|$)' | sort -u
            exit 0
        fi
    fi
    awk -F '\t' -v wanted_channel="$channel" '$1 == wanted_channel { print $2 }' "$state" | sort -u
    exit 0
fi
temporary="$state.tmp"
if [[ "$reset" == "true" ]]; then
    awk -F '\t' -v wanted_channel="$channel" -v wanted_property="$property" \
        '$1 != wanted_channel || $2 != wanted_property { print }' "$state" >"$temporary"
    mv "$temporary" "$state"
    exit 0
fi
if [[ "$setting" == "true" ]]; then
    awk -F '\t' -v wanted_channel="$channel" -v wanted_property="$property" \
        '$1 != wanted_channel || $2 != wanted_property { print }' "$state" >"$temporary"
    array_marker=""
    if [[ "$force_array" == "true" || "${#set_values[@]}" -gt 1 ]]; then
        array_marker="array"
    fi
    for value in "${set_values[@]}"; do
        if [[ -n "$array_marker" ]]; then
            printf '%s\t%s\t%s\t%s\n' "$channel" "$property" "$value" "$array_marker" >>"$temporary"
        else
            printf '%s\t%s\t%s\n' "$channel" "$property" "$value" >>"$temporary"
        fi
    done
    mv "$temporary" "$state"
    exit 0
fi
awk -F '\t' -v ch="$channel" -v prop="$property" '
    $1 == ch && $2 == prop {
        values[++count] = $3
        if ($4 == "array") is_array = 1
    }
    END {
        if (!count) exit 1
        if (is_array) {
            if (ENVIRON["LC_ALL"] == "C") {
                printf "Value is an array with %d items:\n\n", count
            } else {
                printf "O valor é uma matriz com %d itens:\n\n", count
            }
            for (i = 1; i <= count; i++) print values[i]
        } else {
            print values[1]
        }
    }
' "$state"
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
cat >"$STUBS/pgrep" <<'STUB'
#!/usr/bin/env bash
[[ "${BRASIL_TEST_XFCE_PANEL_RUNNING:-0}" == "1" && "${1:-}" == "-x" && "${2:-}" == "xfce4-panel" ]]
STUB
chmod 0755 "$STUBS/pgrep"

# The active connector can be absent from Xfconf until Thunar sets a wallpaper.
cat >"$STUBS/xrandr" <<'STUB'
#!/usr/bin/env bash
[[ "${1:-}" == "--listmonitors" ]]
cat <<'MONITORS'
Monitors: 1
 0: +eDP 1366/309x768/173+0+0 eDP
MONITORS
STUB
chmod 0755 "$STUBS/xrandr"

cat >"$STUBS/gsettings" <<'STUB'
#!/usr/bin/env bash
set -Eeuo pipefail
case "${1:-}" in
    list-schemas)
        echo org.gnome.desktop.interface
        ;;
    writable)
        [[ "${2:-}" == org.gnome.desktop.interface && "${3:-}" == icon-theme ]] || exit 2
        echo true
        ;;
    get)
        [[ "${2:-}" == org.gnome.desktop.interface ]] || exit 2
        case "${3:-}" in
            color-scheme) cat "${BRASIL_TEST_GSETTINGS_SCHEME:?}" ;;
            icon-theme) cat "${BRASIL_TEST_GSETTINGS_ICON_THEME:?}" ;;
            *) exit 2 ;;
        esac
        ;;
    set)
        [[ "${2:-}" == org.gnome.desktop.interface && "${3:-}" == icon-theme ]] || exit 2
        printf '%s\n' "${4:?}" >"${BRASIL_TEST_GSETTINGS_ICON_THEME:?}"
        ;;
    *) exit 2 ;;
esac
STUB

cat >"$STUBS/brasil-theme-selector" <<'STUB'
#!/usr/bin/env bash
set -Eeuo pipefail
echo "$*" >>"${BRASIL_TEST_THEME_SELECTOR_LOG:?}"
STUB
chmod 0755 "$STUBS/gsettings" "$STUBS/brasil-theme-selector"

BRASIL_WALLPAPER="/usr/share/backgrounds/brasil-linux/brasil-wallpaper-claro.jpg"
DEBIAN_DEFAULT="/usr/share/images/desktop-base/default"
MIGRATOR="$ROOT/scripts/brasil-xfce-branding-migrate.sh"
NM_AUTOSTART_TEMPLATE="$TMP/skel/.config/autostart/nm-applet.desktop"
mkdir -p "$(dirname "$NM_AUTOSTART_TEMPLATE")"
cat >"$NM_AUTOSTART_TEMPLATE" <<'DESKTOP'
[Desktop Entry]
Type=Application
Name=NetworkManager Applet
TryExec=/usr/bin/nm-applet
Exec=/usr/bin/nm-applet --indicator
OnlyShowIn=XFCE;
NoDisplay=true
Terminal=false
DESKTOP
export BRASIL_NM_AUTOSTART_TEMPLATE="$NM_AUTOSTART_TEMPLATE"

# Wallpaper migration runs independently of the legacy desktop marker and
# preserves a custom wallpaper on a second monitor.
HOME_WALLPAPER="$TMP/home-wallpaper"
mkdir -p "$HOME_WALLPAPER/.config" "$HOME_WALLPAPER/.local/state/brasil-linux"
printf '%s\n' '1.0.25' >"$HOME_WALLPAPER/.local/state/brasil-linux/xfce-branding-1.0.25"
STATE_WALLPAPER="$TMP/xfconf-wallpaper"
CUSTOM_WALLPAPER="$HOME_WALLPAPER/Pictures/familia.jpg"
cat >"$STATE_WALLPAPER" <<STATE
xfce4-desktop	/backdrop/screen0/monitor0/image-path	$DEBIAN_DEFAULT
xfce4-desktop	/backdrop/screen0/monitor0/last-image	$DEBIAN_DEFAULT
xfce4-desktop	/backdrop/screen0/monitor0/last-single-image	$DEBIAN_DEFAULT
xfce4-desktop	/backdrop/screen0/monitor0/workspace0/last-image	$DEBIAN_DEFAULT
xfce4-desktop	/backdrop/screen0/monitor1/image-path	$CUSTOM_WALLPAPER
xfce4-desktop	/backdrop/screen0/monitor1/last-image	$CUSTOM_WALLPAPER
xfce4-desktop	/backdrop/screen0/monitor1/last-single-image	$CUSTOM_WALLPAPER
xfce4-desktop	/backdrop/screen0/monitor1/workspace0/last-image	$CUSTOM_WALLPAPER
STATE
PATH="$STUBS:$PATH" HOME="$HOME_WALLPAPER" \
    XDG_CONFIG_HOME="$HOME_WALLPAPER/.config" XDG_STATE_HOME="$HOME_WALLPAPER/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_WALLPAPER" \
    BRASIL_TEST_XFDESKTOP_RELOAD="$TMP/wallpaper-desktop-reloaded" \
    bash "$MIGRATOR"
for property in image-path last-image last-single-image workspace0/last-image; do
    grep -Fqx $'xfce4-desktop\t/backdrop/screen0/monitor0/'"$property"$'\t'"$BRASIL_WALLPAPER" "$STATE_WALLPAPER"
done
for property in image-path last-image last-single-image workspace0/last-image; do
    grep -Fqx 
[[ -e "$TMP/wallpaper-desktop-reloaded" ]]

# An untouched 1.0.9 profile whose compatibility backdrop still points to
# Debian's default receives the BRASIL wallpaper and the classic desktop icons.
HOME_DEFAULT="$TMP/home-default"
mkdir -p "$HOME_DEFAULT/.config/xfce4/panel" "$HOME_DEFAULT/.config/gtk-3.0" "$HOME_DEFAULT/.config/gtk-4.0"
cat >"$HOME_DEFAULT/.config/gtk-3.0/settings.ini" <<'INI'
[Settings]
gtk-icon-theme-name=breeze
gtk-font-name=Sans 10
INI
cat >"$HOME_DEFAULT/.config/gtk-4.0/settings.ini" <<'INI'
[Settings]
gtk-icon-theme-name=breeze
INI
cat >"$HOME_DEFAULT/.config/xfce4/panel/whiskermenu-1.rc" <<'RC'
menu-width=640
menu-height=620
recent-items-max=10
RC
STATE_DEFAULT="$TMP/xfconf-default"
printf '%s\n' "'default'" >"$TMP/default-color-scheme"
cat >"$STATE_DEFAULT" <<STATE
xfce4-panel	/plugins/plugin-2/show-labels	true
xfce4-panel	/plugins/plugin-1	whiskermenu
xfce4-panel	/plugins/plugin-4	systray
xfce4-panel	/plugins/plugin-4/icon-size	24
xfce4-panel	/plugins/plugin-4/single-row	true
xfce4-panel	/plugins/plugin-4/square-icons	true
xfce4-panel	/plugins/plugin-4/known-legacy-items	network	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	networkmanager applet	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	rede	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	miniaplicativo gerenciador de redes	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	Wi-Fi network connection “Office” active: 75%	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	wired network connection “Ethernet” active: 100%	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	blueman	array
xfce4-panel	/plugins/plugin-4/hidden-legacy-items	printer-applet
xfce4-panel	/plugins/plugin-4/hidden-legacy-items	network	array
xfce4-panel	/plugins/plugin-4/hidden-legacy-items	miniaplicativo gerenciador de redes	array
xfce4-panel	/plugins/plugin-4/hidden-legacy-items	wired network connection “Ethernet” active: 100%	array
xfce4-panel	/plugins/plugin-4/known-items	nm-applet
xsettings	/Net/ThemeName	BRASIL-Classico
xsettings	/Net/IconThemeName	breeze
xfce4-desktop	/backdrop/screen0/monitor0/image-path	$DEBIAN_DEFAULT
xfce4-desktop	/backdrop/screen0/monitor0/last-image	$DEBIAN_DEFAULT
xfce4-desktop	/backdrop/screen0/monitor0/last-single-image	$DEBIAN_DEFAULT
xfce4-desktop	/backdrop/screen0/monitor0/workspace0/last-image	$BRASIL_WALLPAPER
xfce4-desktop	/backdrop/screen0/monitor0/workspace0/image-style	5
xfce4-desktop	/backdrop/screen0/monitor1/image-path	$DEBIAN_DEFAULT
xfce4-desktop	/backdrop/screen0/monitor1/last-image	$DEBIAN_DEFAULT
xfce4-desktop	/backdrop/screen0/monitor1/last-single-image	$DEBIAN_DEFAULT
STATE
NM_PROC_LEGACY="$TMP/proc-legacy"
mkdir -p "$NM_PROC_LEGACY/4242"
printf '%s\0' '/usr/bin/nm-applet' >"$NM_PROC_LEGACY/4242/cmdline"
LC_ALL=pt_BR.UTF-8 PATH="$STUBS:$PATH" HOME="$HOME_DEFAULT" \
    XDG_CONFIG_HOME="$HOME_DEFAULT/.config" XDG_STATE_HOME="$HOME_DEFAULT/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_DEFAULT" \
    BRASIL_TEST_GSETTINGS_SCHEME="$TMP/default-color-scheme" \
    BRASIL_TEST_THEME_SELECTOR_LOG="$TMP/theme-selector.log" \
    BRASIL_THEME_SELECTOR="$STUBS/brasil-theme-selector" \
    BRASIL_TEST_PANEL_RESTART="$TMP/panel-restarted" \
    BRASIL_TEST_XFDESKTOP_RELOAD="$TMP/desktop-reloaded" \
    BRASIL_TEST_XFCONF_TRACE_FILE="$TMP/xfconf-query.trace" \
    BRASIL_NM_PROC_ROOT="$NM_PROC_LEGACY" \
    BRASIL_TEST_NM_PROCESS_ACTION_LOG="$TMP/nm-applet-process.log" \
    bash -x "$MIGRATOR" 2>"$TMP/default-migration.trace"

grep -Fqx 'false' <(awk -F '\t' '$1=="xfce4-panel" && $2=="/plugins/plugin-2/show-labels" {print $3}' "$STATE_DEFAULT")
grep -Fqx $'xfce4-panel\t/plugins/plugin-1\tlauncher' "$STATE_DEFAULT"
grep -Fqx $'xfce4-panel\t/plugins/plugin-1/items\t/usr/share/applications/brasil-start-menu.desktop\tarray' "$STATE_DEFAULT"
grep -Fqx $'xsettings\t/Net/IconThemeName\tBRASIL' "$STATE_DEFAULT"
grep -Fqx 'gtk-icon-theme-name=BRASIL' "$HOME_DEFAULT/.config/gtk-3.0/settings.ini"
grep -Fqx 'gtk-icon-theme-name=BRASIL' "$HOME_DEFAULT/.config/gtk-4.0/settings.ini"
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
grep -Fqx 'menu-width=580' "$HOME_DEFAULT/.config/xfce4/panel/whiskermenu-1.rc"
grep -Fqx 'menu-height=520' "$HOME_DEFAULT/.config/xfce4/panel/whiskermenu-1.rc"
grep -Fqx 'recent-items-max=10' "$HOME_DEFAULT/.config/xfce4/panel/whiskermenu-1.rc"
[[ -e "$TMP/panel-restarted" && -e "$TMP/desktop-reloaded" ]]
grep -Fqx -- "--theme light" "$TMP/theme-selector.log"
grep -Fqx '1.0.25' "$HOME_DEFAULT/.local/state/brasil-linux/xfce-branding-1.0.25"
grep -Fqx '1.0.45' "$HOME_DEFAULT/.local/state/brasil-linux/nm-applet-modern-only-1.0.45"
grep -Fqx 'Exec=/usr/bin/nm-applet --indicator' "$HOME_DEFAULT/.config/autostart/nm-applet.desktop"
grep -Fqx 'stop 4242' "$TMP/nm-applet-process.log"
grep -Fqx 'start /usr/bin/nm-applet --indicator' "$TMP/nm-applet-process.log"
[[ ! -e "$NM_PROC_LEGACY/4242/cmdline" ]]

# A running modern AppIndicator instance is preserved while any legacy duplicate is stopped.
NM_PROC_BOTH="$TMP/proc-both"
mkdir -p "$NM_PROC_BOTH/4243" "$NM_PROC_BOTH/4244"
printf '%s\0' '/usr/bin/nm-applet' >"$NM_PROC_BOTH/4243/cmdline"
printf '%s\0%s\0' '/usr/bin/nm-applet' '--indicator' >"$NM_PROC_BOTH/4244/cmdline"
LC_ALL=pt_BR.UTF-8 PATH="$STUBS:$PATH" HOME="$HOME_DEFAULT" \
    XDG_CONFIG_HOME="$HOME_DEFAULT/.config" XDG_STATE_HOME="$HOME_DEFAULT/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_DEFAULT" \
    BRASIL_TEST_GSETTINGS_SCHEME="$TMP/default-color-scheme" \
    BRASIL_TEST_THEME_SELECTOR_LOG="$TMP/theme-selector.log" \
    BRASIL_THEME_SELECTOR="$STUBS/brasil-theme-selector" \
    BRASIL_TEST_PANEL_RESTART="$TMP/panel-restarted" \
    BRASIL_TEST_XFDESKTOP_RELOAD="$TMP/desktop-reloaded" \
    BRASIL_NM_PROC_ROOT="$NM_PROC_BOTH" \
    BRASIL_TEST_NM_PROCESS_ACTION_LOG="$TMP/nm-applet-process-both.log" \
    bash "$MIGRATOR"
grep -Fqx 'stop 4243' "$TMP/nm-applet-process-both.log"
if grep -Fq 'start /usr/bin/nm-applet --indicator' "$TMP/nm-applet-process-both.log"; then
    echo "A migração duplicou um indicador moderno que já estava ativo." >&2
    exit 1
fi
[[ -e "$NM_PROC_BOTH/4244/cmdline" ]]
grep -Fqx '1.0.37' "$HOME_DEFAULT/.local/state/brasil-linux/xfce-status-tray-icons-1.0.37"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/icon-size\t0' "$STATE_DEFAULT"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/size-max\t24' "$STATE_DEFAULT"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/symbolic-icons\tfalse' "$STATE_DEFAULT"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tblueman\tarray' "$STATE_DEFAULT"
if grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tnetwork' "$STATE_DEFAULT" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tnetworkmanager applet' "$STATE_DEFAULT" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tWi-Fi network connection' "$STATE_DEFAULT" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\twired network connection' "$STATE_DEFAULT" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\trede' "$STATE_DEFAULT" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tminiaplicativo gerenciador de redes' "$STATE_DEFAULT"; then
    echo "Entradas legadas do NetworkManager permaneceram visíveis na bandeja." >&2
    exit 1
fi
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\tprinter-applet\tarray' "$STATE_DEFAULT"
if grep -Fq $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\tnetwork' "$STATE_DEFAULT" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\trede' "$STATE_DEFAULT" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\tminiaplicativo gerenciador de redes' "$STATE_DEFAULT" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\twired network connection' "$STATE_DEFAULT"; then
    echo "Entradas legadas do NetworkManager permaneceram na lista oculta." >&2
    exit 1
fi
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/known-items\tnm-applet' "$STATE_DEFAULT"
grep -Fqx '1.0.45' "$HOME_DEFAULT/.local/state/brasil-linux/nm-applet-modern-only-1.0.45"
[[ ! -e "$HOME_DEFAULT/.local/state/brasil-linux/nm-applet-legacy-tray-cleanup-1.0.43" ]]
grep -Fqx $'thunar\t/last-view\tThunarDetailsView' "$STATE_DEFAULT"
grep -Fqx $'thunar\t/last-side-pane\tThunarShortcutsPane' "$STATE_DEFAULT"
grep -Fqx $'thunar\t/last-location-bar\tThunarLocationButtons' "$STATE_DEFAULT"
grep -Fqx $'thunar\t/last-details-view-visible-columns\tTHUNAR_COLUMN_NAME,THUNAR_COLUMN_SIZE,THUNAR_COLUMN_TYPE,THUNAR_COLUMN_DATE_MODIFIED' "$STATE_DEFAULT"
grep -Fqx $'thunar\t/last-show-hidden\tfalse' "$STATE_DEFAULT"
grep -Fqx $'thunar\t/last-statusbar-visible\ttrue' "$STATE_DEFAULT"
grep -Fqx $'thunar\t/misc-single-click\tfalse' "$STATE_DEFAULT"
grep -Fqx $'thunar\t/misc-confirm-move-to-trash\ttrue' "$STATE_DEFAULT"

# Custom wallpaper, icon layout, menu sizing and a hidden Home icon remain
# untouched. Missing secondary icon toggles may still receive safe defaults.
HOME_CUSTOM="$TMP/home-custom"
mkdir -p "$HOME_CUSTOM/.config/xfce4/panel" "$HOME_CUSTOM/.config/autostart"
cat >"$HOME_CUSTOM/.config/autostart/nm-applet.desktop" <<'DESKTOP'
[Desktop Entry]
Type=Application
Name=User Network Applet
Exec=/usr/bin/nm-applet --user-custom-option
DESKTOP
cat >"$HOME_CUSTOM/.config/autostart/nm-applet.desktop.bak" <<'DESKTOP'
[Desktop Entry]
Exec=/usr/bin/nm-applet
DESKTOP
cat >"$HOME_CUSTOM/.config/xfce4/panel/whiskermenu-1.rc" <<'RC'
menu-width=620
menu-height=600
recent-items-max=25
RC
CUSTOM_WALLPAPER="$HOME_CUSTOM/Pictures/personal.jpg"
STATE_CUSTOM="$TMP/xfconf-custom"
cat >"$STATE_CUSTOM" <<STATE
xfce4-panel	/plugins/plugin-2/show-labels	false
xsettings	/Net/ThemeName	BRASIL-Classico
xsettings	/Net/IconThemeName	Papirus
thunar	/last-view	ThunarIconView
xfce4-desktop	/backdrop/screen0/monitor0/image-path	$CUSTOM_WALLPAPER
xfce4-desktop	/backdrop/screen0/monitor0/last-image	$CUSTOM_WALLPAPER
xfce4-desktop	/backdrop/screen0/monitor0/last-single-image	$CUSTOM_WALLPAPER
xfce4-desktop	/backdrop/screen0/monitor0/workspace0/last-image	$CUSTOM_WALLPAPER
xfce4-desktop	/desktop-icons/style	1
xfce4-desktop	/desktop-icons/file-icons/show-home	false
xfce4-desktop	/desktop-icons/icon-size	64
xfce4-panel	/plugins/plugin-1	launcher
xfce4-panel	/plugins/plugin-1/items	custom-menu.desktop
xfce4-panel	/plugins/plugin-4	systray
xfce4-panel	/plugins/plugin-4/icon-size	20
xfce4-panel	/plugins/plugin-4/size-max	20
xfce4-panel	/plugins/plugin-4/symbolic-icons	true
xfce4-panel	/plugins/plugin-4/single-row	true
xfce4-panel	/plugins/plugin-4/square-icons	true
xfce4-panel	/plugins/plugin-4/known-legacy-items	blueman	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	printer-applet	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	rede	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	miniaplicativo gerenciador de redes	array
STATE
PATH="$STUBS:$PATH" HOME="$HOME_CUSTOM" \
    XDG_CONFIG_HOME="$HOME_CUSTOM/.config" XDG_STATE_HOME="$HOME_CUSTOM/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_CUSTOM" \
    BRASIL_TEST_PANEL_RESTART="$TMP/panel-custom-restarted" \
    BRASIL_TEST_XFDESKTOP_RELOAD="$TMP/desktop-custom-reloaded" \
    bash "$MIGRATOR"

grep -Fqx $'xfce4-panel\t/plugins/plugin-1\tlauncher' "$STATE_CUSTOM"
grep -Fqx $'xfce4-panel\t/plugins/plugin-1/items\tcustom-menu.desktop' "$STATE_CUSTOM"
grep -Fqx $'xsettings\t/Net/IconThemeName\tPapirus' "$STATE_CUSTOM"
grep -Fqx 'Exec=/usr/bin/nm-applet --indicator' "$HOME_CUSTOM/.config/autostart/nm-applet.desktop"
[[ ! -e "$HOME_CUSTOM/.config/autostart/nm-applet.desktop.bak" ]]
grep -Fqx '1.0.37' "$HOME_CUSTOM/.local/state/brasil-linux/xfce-status-tray-icons-1.0.37"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/icon-size\t20' "$STATE_CUSTOM"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/size-max\t20' "$STATE_CUSTOM"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/symbolic-icons\ttrue' "$STATE_CUSTOM"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tblueman\tarray' "$STATE_CUSTOM"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tprinter-applet\tarray' "$STATE_CUSTOM"
if grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\trede' "$STATE_CUSTOM" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tminiaplicativo gerenciador de redes' "$STATE_CUSTOM"; then
    echo "Perfil personalizado manteve entradas legadas do NetworkManager." >&2
    exit 1
fi
[[ -e "$HOME_CUSTOM/.local/state/brasil-linux/nm-applet-modern-only-1.0.45" ]]
grep -Fqx $'thunar\t/last-view\tThunarIconView' "$STATE_CUSTOM"
grep -Fqx $'thunar\t/last-location-bar\tThunarLocationButtons' "$STATE_CUSTOM"
grep -Fqx "xfce4-desktop	/backdrop/screen0/monitor0/image-path	$CUSTOM_WALLPAPER" "$STATE_CUSTOM"
grep -Fqx "xfce4-desktop	/backdrop/screen0/monitor0/workspace0/last-image	$CUSTOM_WALLPAPER" "$STATE_CUSTOM"
grep -Fqx $'xfce4-desktop\t/desktop-icons/style\t1' "$STATE_CUSTOM"
grep -Fqx $'xfce4-desktop\t/desktop-icons/file-icons/show-home\tfalse' "$STATE_CUSTOM"
grep -Fqx $'xfce4-desktop\t/desktop-icons/icon-size\t64' "$STATE_CUSTOM"
grep -Fqx 'menu-width=620' "$HOME_CUSTOM/.config/xfce4/panel/whiskermenu-1.rc"
grep -Fqx 'menu-height=600' "$HOME_CUSTOM/.config/xfce4/panel/whiskermenu-1.rc"
grep -Fqx 'recent-items-max=25' "$HOME_CUSTOM/.config/xfce4/panel/whiskermenu-1.rc"
[[ -e "$TMP/panel-custom-restarted" ]]

# An account that already completed the old desktop migration still receives
# the independent NetworkManager StatusNotifier override.
HOME_MIGRATED="$TMP/home-migrated"
mkdir -p "$HOME_MIGRATED/.config" "$HOME_MIGRATED/.local/state/brasil-linux"
printf '%s\n' '1.0.25' >"$HOME_MIGRATED/.local/state/brasil-linux/xfce-branding-1.0.25"
STATE_MIGRATED="$TMP/xfconf-migrated"
cat >"$STATE_MIGRATED" <<'STATE'
xfce4-panel	/plugins/plugin-4	systray
xfce4-panel	/plugins/plugin-4/icon-size	24
xfce4-panel	/plugins/plugin-4/known-legacy-items	network	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	networkmanager applet	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	rede	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	miniaplicativo gerenciador de redes	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	Wi-Fi network connection “Office” active: 75%	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	blueman	array
xfce4-panel	/plugins/plugin-4/hidden-legacy-items	network	array
xfce4-panel	/plugins/plugin-4/hidden-legacy-items	miniaplicativo gerenciador de redes	array
STATE
LC_ALL=pt_BR.UTF-8 PATH="$STUBS:$PATH" HOME="$HOME_MIGRATED" \
    XDG_CONFIG_HOME="$HOME_MIGRATED/.config" XDG_STATE_HOME="$HOME_MIGRATED/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_MIGRATED" \
    BRASIL_TEST_PANEL_RESTART="$TMP/panel-migrated-restarted" \
    bash "$MIGRATOR"
grep -Fqx '1.0.25' "$HOME_MIGRATED/.local/state/brasil-linux/xfce-branding-1.0.25"
grep -Fqx '1.0.45' "$HOME_MIGRATED/.local/state/brasil-linux/nm-applet-modern-only-1.0.45"
grep -Fqx 'Exec=/usr/bin/nm-applet --indicator' "$HOME_MIGRATED/.config/autostart/nm-applet.desktop"
grep -Fqx '1.0.37' "$HOME_MIGRATED/.local/state/brasil-linux/xfce-status-tray-icons-1.0.37"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/icon-size\t0' "$STATE_MIGRATED"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/size-max\t24' "$STATE_MIGRATED"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/symbolic-icons\tfalse' "$STATE_MIGRATED"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tblueman\tarray' "$STATE_MIGRATED"
if grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tnetwork' "$STATE_MIGRATED" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\trede' "$STATE_MIGRATED" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tminiaplicativo gerenciador de redes' "$STATE_MIGRATED" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\tnetwork' "$STATE_MIGRATED" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\trede' "$STATE_MIGRATED" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\tminiaplicativo gerenciador de redes' "$STATE_MIGRATED"; then
    echo "Perfil previamente migrado manteve entradas legacy do NetworkManager." >&2
    exit 1
fi
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tblueman\tarray' "$STATE_MIGRATED"
[[ -e "$HOME_MIGRATED/.local/state/brasil-linux/nm-applet-modern-only-1.0.45" ]]
[[ -e "$TMP/panel-migrated-restarted" ]]

# Even when Debian's system autostart has the legacy Exec, BRASIL enforces
# the modern per-user override and deletes every NetworkManager legacy tray label.
HOME_SYSTEM="$TMP/home-system"
mkdir -p "$HOME_SYSTEM/.config/autostart" "$HOME_SYSTEM/.local/state/brasil-linux"
printf '%s\n' '1.0.25' >"$HOME_SYSTEM/.local/state/brasil-linux/xfce-branding-1.0.25"
printf '%s\n' '1.0.36' >"$HOME_SYSTEM/.local/state/brasil-linux/nm-applet-status-notifier-1.0.36"
printf '%s\n' '1.0.43' >"$HOME_SYSTEM/.local/state/brasil-linux/nm-applet-legacy-tray-cleanup-1.0.43"
STATE_SYSTEM="$TMP/xfconf-system"
cat >"$STATE_SYSTEM" <<'STATE'
xfce4-panel	/plugins/plugin-4	systray
xfce4-panel	/plugins/plugin-4/known-legacy-items	rede	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	miniaplicativo gerenciador de redes	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	blueman	array
xfce4-panel	/plugins/plugin-4/hidden-legacy-items	network	array
xfce4-panel	/plugins/plugin-4/hidden-legacy-items	printer-applet	array
STATE
LC_ALL=pt_BR.UTF-8 PATH="$STUBS:$PATH" HOME="$HOME_SYSTEM" \
    XDG_CONFIG_HOME="$HOME_SYSTEM/.config" XDG_STATE_HOME="$HOME_SYSTEM/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_SYSTEM" \
    bash "$MIGRATOR"
grep -Fqx 'Exec=/usr/bin/nm-applet --indicator' "$HOME_SYSTEM/.config/autostart/nm-applet.desktop"
if grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\trede' "$STATE_SYSTEM" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tminiaplicativo gerenciador de redes' "$STATE_SYSTEM" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\tnetwork' "$STATE_SYSTEM"; then
    echo "Autostart Debian legacy não foi substituído completamente." >&2
    exit 1
fi
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tblueman\tarray' "$STATE_SYSTEM"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\tprinter-applet\tarray' "$STATE_SYSTEM"
[[ ! -e "$HOME_SYSTEM/.local/state/brasil-linux/nm-applet-legacy-tray-cleanup-1.0.43" ]]
[[ ! -e "$HOME_SYSTEM/.local/state/brasil-linux/nm-applet-status-notifier-1.0.36" ]]
[[ -e "$HOME_SYSTEM/.local/state/brasil-linux/nm-applet-modern-only-1.0.45" ]]

# An existing dark BRASIL profile migrates to prefer-dark if the modern
# color scheme is still untouched.
HOME_DARK="$TMP/home-dark"
mkdir -p "$HOME_DARK/.config"
STATE_DARK="$TMP/xfconf-dark"
printf '%s\t%s\t%s\n' xsettings /Net/ThemeName BRASIL-Classico-Escuro >"$STATE_DARK"
printf '%s\n' "'default'" >"$TMP/dark-color-scheme"
PATH="$STUBS:$PATH" HOME="$HOME_DARK" \
    XDG_CONFIG_HOME="$HOME_DARK/.config" XDG_STATE_HOME="$HOME_DARK/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_DARK" \
    BRASIL_TEST_GSETTINGS_SCHEME="$TMP/dark-color-scheme" \
    BRASIL_TEST_THEME_SELECTOR_LOG="$TMP/dark-theme-selector.log" \
    BRASIL_THEME_SELECTOR="$STUBS/brasil-theme-selector" \
    BRASIL_TEST_PANEL_RESTART="$TMP/dark-panel-restarted" \
    BRASIL_TEST_XFDESKTOP_RELOAD="$TMP/dark-desktop-reloaded" \
    bash "$MIGRATOR"
grep -Fqx -- "--theme dark" "$TMP/dark-theme-selector.log"
grep -Fqx $'xsettings\t/Net/IconThemeName\tBRASIL' "$STATE_DARK"
grep -Fqx '1.0.25' "$HOME_DARK/.local/state/brasil-linux/xfce-branding-1.0.25"

# An explicit modern color preference is independent of the current BRASIL
# theme and must not be overwritten.
HOME_EXPLICIT="$TMP/home-explicit"
mkdir -p "$HOME_EXPLICIT/.config"
STATE_EXPLICIT="$TMP/xfconf-explicit"
printf '%s\t%s\t%s\n' xsettings /Net/ThemeName BRASIL-Classico-Escuro >"$STATE_EXPLICIT"
printf '%s\n' "'prefer-light'" >"$TMP/explicit-color-scheme"
PATH="$STUBS:$PATH" HOME="$HOME_EXPLICIT" \
    XDG_CONFIG_HOME="$HOME_EXPLICIT/.config" XDG_STATE_HOME="$HOME_EXPLICIT/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_EXPLICIT" \
    BRASIL_TEST_GSETTINGS_SCHEME="$TMP/explicit-color-scheme" \
    BRASIL_TEST_THEME_SELECTOR_LOG="$TMP/explicit-theme-selector.log" \
    BRASIL_THEME_SELECTOR="$STUBS/brasil-theme-selector" \
    BRASIL_TEST_PANEL_RESTART="$TMP/explicit-panel-restarted" \
    BRASIL_TEST_XFDESKTOP_RELOAD="$TMP/explicit-desktop-reloaded" \
    bash "$MIGRATOR"
[[ ! -e "$TMP/explicit-theme-selector.log" ]]

# A non-BRASIL GTK theme is not changed by this one-time profile migration.
HOME_OTHER="$TMP/home-other"
mkdir -p "$HOME_OTHER/.config"
STATE_OTHER="$TMP/xfconf-other"
printf '%s\t%s\t%s\n' xsettings /Net/ThemeName Adwaita-dark >"$STATE_OTHER"
PATH="$STUBS:$PATH" HOME="$HOME_OTHER" \
    XDG_CONFIG_HOME="$HOME_OTHER/.config" XDG_STATE_HOME="$HOME_OTHER/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_OTHER" \
    BRASIL_TEST_GSETTINGS_SCHEME="$TMP/default-color-scheme" \
    BRASIL_TEST_THEME_SELECTOR_LOG="$TMP/other-theme-selector.log" \
    BRASIL_THEME_SELECTOR="$STUBS/brasil-theme-selector" \
    BRASIL_TEST_PANEL_RESTART="$TMP/other-panel-restarted" \
    BRASIL_TEST_XFDESKTOP_RELOAD="$TMP/other-desktop-reloaded" \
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

# First-login autostart may race xfce4-panel restoring its plugin tree.
# Simulate the systray plugin appearing only after the migration has started.
HOME_PANEL_RACE="$TMP/home-panel-race"
mkdir -p "$HOME_PANEL_RACE/.config"
STATE_PANEL_RACE="$TMP/xfconf-panel-race"
printf 'xfce4-panel\t/plugins/plugin-4\tsystray\nxfce4-panel\t/plugins/plugin-4/known-legacy-items\trede\tarray\nxfce4-panel\t/plugins/plugin-4/known-legacy-items\tblueman\tarray\n' >"$STATE_PANEL_RACE"
PATH="$STUBS:$PATH" HOME="$HOME_PANEL_RACE" \
    XDG_CONFIG_HOME="$HOME_PANEL_RACE/.config" XDG_STATE_HOME="$HOME_PANEL_RACE/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_PANEL_RACE" \
    BRASIL_TEST_XFCONF_LIST_DELAY_FILE="$TMP/panel-list-count" \
    BRASIL_TEST_XFCONF_LIST_DELAY=3 \
    BRASIL_TEST_XFCE_PANEL_RUNNING=1 BRASIL_XFCE_PANEL_WAIT_ATTEMPTS=20 \
    bash "$MIGRATOR"
if grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\trede' "$STATE_PANEL_RACE"; then
    echo "A migração perdeu a janela de inicialização do plugin systray." >&2
    exit 1
fi
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tblueman\tarray' "$STATE_PANEL_RACE"

echo "Migração BRASIL Clássico 1.0.25: troca o Whisker pelo menu próprio e preserva plugins personalizados."
xfce4-desktop\t/backdrop/screen0/monitor1/'"$property"
[[ -e "$TMP/wallpaper-desktop-reloaded" ]]

# An untouched 1.0.9 profile whose compatibility backdrop still points to
# Debian's default receives the BRASIL wallpaper and the classic desktop icons.
HOME_DEFAULT="$TMP/home-default"
mkdir -p "$HOME_DEFAULT/.config/xfce4/panel" "$HOME_DEFAULT/.config/gtk-3.0" "$HOME_DEFAULT/.config/gtk-4.0"
cat >"$HOME_DEFAULT/.config/gtk-3.0/settings.ini" <<'INI'
[Settings]
gtk-icon-theme-name=breeze
gtk-font-name=Sans 10
INI
cat >"$HOME_DEFAULT/.config/gtk-4.0/settings.ini" <<'INI'
[Settings]
gtk-icon-theme-name=breeze
INI
cat >"$HOME_DEFAULT/.config/xfce4/panel/whiskermenu-1.rc" <<'RC'
menu-width=640
menu-height=620
recent-items-max=10
RC
STATE_DEFAULT="$TMP/xfconf-default"
printf '%s\n' "'default'" >"$TMP/default-color-scheme"
cat >"$STATE_DEFAULT" <<STATE
xfce4-panel	/plugins/plugin-2/show-labels	true
xfce4-panel	/plugins/plugin-1	whiskermenu
xfce4-panel	/plugins/plugin-4	systray
xfce4-panel	/plugins/plugin-4/icon-size	24
xfce4-panel	/plugins/plugin-4/single-row	true
xfce4-panel	/plugins/plugin-4/square-icons	true
xfce4-panel	/plugins/plugin-4/known-legacy-items	network	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	networkmanager applet	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	rede	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	miniaplicativo gerenciador de redes	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	Wi-Fi network connection “Office” active: 75%	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	wired network connection “Ethernet” active: 100%	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	blueman	array
xfce4-panel	/plugins/plugin-4/hidden-legacy-items	printer-applet
xfce4-panel	/plugins/plugin-4/hidden-legacy-items	network	array
xfce4-panel	/plugins/plugin-4/hidden-legacy-items	miniaplicativo gerenciador de redes	array
xfce4-panel	/plugins/plugin-4/hidden-legacy-items	wired network connection “Ethernet” active: 100%	array
xfce4-panel	/plugins/plugin-4/known-items	nm-applet
xsettings	/Net/ThemeName	BRASIL-Classico
xsettings	/Net/IconThemeName	breeze
xfce4-desktop	/backdrop/screen0/monitor0/image-path	$DEBIAN_DEFAULT
xfce4-desktop	/backdrop/screen0/monitor0/last-image	$DEBIAN_DEFAULT
xfce4-desktop	/backdrop/screen0/monitor0/last-single-image	$DEBIAN_DEFAULT
xfce4-desktop	/backdrop/screen0/monitor0/workspace0/last-image	$BRASIL_WALLPAPER
xfce4-desktop	/backdrop/screen0/monitor0/workspace0/image-style	5
xfce4-desktop	/backdrop/screen0/monitor1/image-path	$DEBIAN_DEFAULT
xfce4-desktop	/backdrop/screen0/monitor1/last-image	$DEBIAN_DEFAULT
xfce4-desktop	/backdrop/screen0/monitor1/last-single-image	$DEBIAN_DEFAULT
STATE
NM_PROC_LEGACY="$TMP/proc-legacy"
mkdir -p "$NM_PROC_LEGACY/4242"
printf '%s\0' '/usr/bin/nm-applet' >"$NM_PROC_LEGACY/4242/cmdline"
LC_ALL=pt_BR.UTF-8 PATH="$STUBS:$PATH" HOME="$HOME_DEFAULT" \
    XDG_CONFIG_HOME="$HOME_DEFAULT/.config" XDG_STATE_HOME="$HOME_DEFAULT/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_DEFAULT" \
    BRASIL_TEST_GSETTINGS_SCHEME="$TMP/default-color-scheme" \
    BRASIL_TEST_THEME_SELECTOR_LOG="$TMP/theme-selector.log" \
    BRASIL_THEME_SELECTOR="$STUBS/brasil-theme-selector" \
    BRASIL_TEST_PANEL_RESTART="$TMP/panel-restarted" \
    BRASIL_TEST_XFDESKTOP_RELOAD="$TMP/desktop-reloaded" \
    BRASIL_TEST_XFCONF_TRACE_FILE="$TMP/xfconf-query.trace" \
    BRASIL_NM_PROC_ROOT="$NM_PROC_LEGACY" \
    BRASIL_TEST_NM_PROCESS_ACTION_LOG="$TMP/nm-applet-process.log" \
    bash -x "$MIGRATOR" 2>"$TMP/default-migration.trace"

grep -Fqx 'false' <(awk -F '\t' '$1=="xfce4-panel" && $2=="/plugins/plugin-2/show-labels" {print $3}' "$STATE_DEFAULT")
grep -Fqx $'xfce4-panel\t/plugins/plugin-1\tlauncher' "$STATE_DEFAULT"
grep -Fqx $'xfce4-panel\t/plugins/plugin-1/items\t/usr/share/applications/brasil-start-menu.desktop\tarray' "$STATE_DEFAULT"
grep -Fqx $'xsettings\t/Net/IconThemeName\tBRASIL' "$STATE_DEFAULT"
grep -Fqx 'gtk-icon-theme-name=BRASIL' "$HOME_DEFAULT/.config/gtk-3.0/settings.ini"
grep -Fqx 'gtk-icon-theme-name=BRASIL' "$HOME_DEFAULT/.config/gtk-4.0/settings.ini"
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
grep -Fqx 'menu-width=580' "$HOME_DEFAULT/.config/xfce4/panel/whiskermenu-1.rc"
grep -Fqx 'menu-height=520' "$HOME_DEFAULT/.config/xfce4/panel/whiskermenu-1.rc"
grep -Fqx 'recent-items-max=10' "$HOME_DEFAULT/.config/xfce4/panel/whiskermenu-1.rc"
[[ -e "$TMP/panel-restarted" && -e "$TMP/desktop-reloaded" ]]
grep -Fqx -- "--theme light" "$TMP/theme-selector.log"
grep -Fqx '1.0.25' "$HOME_DEFAULT/.local/state/brasil-linux/xfce-branding-1.0.25"
grep -Fqx '1.0.45' "$HOME_DEFAULT/.local/state/brasil-linux/nm-applet-modern-only-1.0.45"
grep -Fqx 'Exec=/usr/bin/nm-applet --indicator' "$HOME_DEFAULT/.config/autostart/nm-applet.desktop"
grep -Fqx 'stop 4242' "$TMP/nm-applet-process.log"
grep -Fqx 'start /usr/bin/nm-applet --indicator' "$TMP/nm-applet-process.log"
[[ ! -e "$NM_PROC_LEGACY/4242/cmdline" ]]

# A running modern AppIndicator instance is preserved while any legacy duplicate is stopped.
NM_PROC_BOTH="$TMP/proc-both"
mkdir -p "$NM_PROC_BOTH/4243" "$NM_PROC_BOTH/4244"
printf '%s\0' '/usr/bin/nm-applet' >"$NM_PROC_BOTH/4243/cmdline"
printf '%s\0%s\0' '/usr/bin/nm-applet' '--indicator' >"$NM_PROC_BOTH/4244/cmdline"
LC_ALL=pt_BR.UTF-8 PATH="$STUBS:$PATH" HOME="$HOME_DEFAULT" \
    XDG_CONFIG_HOME="$HOME_DEFAULT/.config" XDG_STATE_HOME="$HOME_DEFAULT/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_DEFAULT" \
    BRASIL_TEST_GSETTINGS_SCHEME="$TMP/default-color-scheme" \
    BRASIL_TEST_THEME_SELECTOR_LOG="$TMP/theme-selector.log" \
    BRASIL_THEME_SELECTOR="$STUBS/brasil-theme-selector" \
    BRASIL_TEST_PANEL_RESTART="$TMP/panel-restarted" \
    BRASIL_TEST_XFDESKTOP_RELOAD="$TMP/desktop-reloaded" \
    BRASIL_NM_PROC_ROOT="$NM_PROC_BOTH" \
    BRASIL_TEST_NM_PROCESS_ACTION_LOG="$TMP/nm-applet-process-both.log" \
    bash "$MIGRATOR"
grep -Fqx 'stop 4243' "$TMP/nm-applet-process-both.log"
if grep -Fq 'start /usr/bin/nm-applet --indicator' "$TMP/nm-applet-process-both.log"; then
    echo "A migração duplicou um indicador moderno que já estava ativo." >&2
    exit 1
fi
[[ -e "$NM_PROC_BOTH/4244/cmdline" ]]
grep -Fqx '1.0.37' "$HOME_DEFAULT/.local/state/brasil-linux/xfce-status-tray-icons-1.0.37"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/icon-size\t0' "$STATE_DEFAULT"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/size-max\t24' "$STATE_DEFAULT"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/symbolic-icons\tfalse' "$STATE_DEFAULT"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tblueman\tarray' "$STATE_DEFAULT"
if grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tnetwork' "$STATE_DEFAULT" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tnetworkmanager applet' "$STATE_DEFAULT" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tWi-Fi network connection' "$STATE_DEFAULT" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\twired network connection' "$STATE_DEFAULT" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\trede' "$STATE_DEFAULT" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tminiaplicativo gerenciador de redes' "$STATE_DEFAULT"; then
    echo "Entradas legadas do NetworkManager permaneceram visíveis na bandeja." >&2
    exit 1
fi
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\tprinter-applet\tarray' "$STATE_DEFAULT"
if grep -Fq $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\tnetwork' "$STATE_DEFAULT" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\trede' "$STATE_DEFAULT" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\tminiaplicativo gerenciador de redes' "$STATE_DEFAULT" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\twired network connection' "$STATE_DEFAULT"; then
    echo "Entradas legadas do NetworkManager permaneceram na lista oculta." >&2
    exit 1
fi
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/known-items\tnm-applet' "$STATE_DEFAULT"
grep -Fqx '1.0.45' "$HOME_DEFAULT/.local/state/brasil-linux/nm-applet-modern-only-1.0.45"
[[ ! -e "$HOME_DEFAULT/.local/state/brasil-linux/nm-applet-legacy-tray-cleanup-1.0.43" ]]
grep -Fqx $'thunar\t/last-view\tThunarDetailsView' "$STATE_DEFAULT"
grep -Fqx $'thunar\t/last-side-pane\tThunarShortcutsPane' "$STATE_DEFAULT"
grep -Fqx $'thunar\t/last-location-bar\tThunarLocationButtons' "$STATE_DEFAULT"
grep -Fqx $'thunar\t/last-details-view-visible-columns\tTHUNAR_COLUMN_NAME,THUNAR_COLUMN_SIZE,THUNAR_COLUMN_TYPE,THUNAR_COLUMN_DATE_MODIFIED' "$STATE_DEFAULT"
grep -Fqx $'thunar\t/last-show-hidden\tfalse' "$STATE_DEFAULT"
grep -Fqx $'thunar\t/last-statusbar-visible\ttrue' "$STATE_DEFAULT"
grep -Fqx $'thunar\t/misc-single-click\tfalse' "$STATE_DEFAULT"
grep -Fqx $'thunar\t/misc-confirm-move-to-trash\ttrue' "$STATE_DEFAULT"

# Custom wallpaper, icon layout, menu sizing and a hidden Home icon remain
# untouched. Missing secondary icon toggles may still receive safe defaults.
HOME_CUSTOM="$TMP/home-custom"
mkdir -p "$HOME_CUSTOM/.config/xfce4/panel" "$HOME_CUSTOM/.config/autostart"
cat >"$HOME_CUSTOM/.config/autostart/nm-applet.desktop" <<'DESKTOP'
[Desktop Entry]
Type=Application
Name=User Network Applet
Exec=/usr/bin/nm-applet --user-custom-option
DESKTOP
cat >"$HOME_CUSTOM/.config/autostart/nm-applet.desktop.bak" <<'DESKTOP'
[Desktop Entry]
Exec=/usr/bin/nm-applet
DESKTOP
cat >"$HOME_CUSTOM/.config/xfce4/panel/whiskermenu-1.rc" <<'RC'
menu-width=620
menu-height=600
recent-items-max=25
RC
CUSTOM_WALLPAPER="$HOME_CUSTOM/Pictures/personal.jpg"
STATE_CUSTOM="$TMP/xfconf-custom"
cat >"$STATE_CUSTOM" <<STATE
xfce4-panel	/plugins/plugin-2/show-labels	false
xsettings	/Net/ThemeName	BRASIL-Classico
xsettings	/Net/IconThemeName	Papirus
thunar	/last-view	ThunarIconView
xfce4-desktop	/backdrop/screen0/monitor0/image-path	$CUSTOM_WALLPAPER
xfce4-desktop	/backdrop/screen0/monitor0/last-image	$CUSTOM_WALLPAPER
xfce4-desktop	/backdrop/screen0/monitor0/last-single-image	$CUSTOM_WALLPAPER
xfce4-desktop	/backdrop/screen0/monitor0/workspace0/last-image	$CUSTOM_WALLPAPER
xfce4-desktop	/desktop-icons/style	1
xfce4-desktop	/desktop-icons/file-icons/show-home	false
xfce4-desktop	/desktop-icons/icon-size	64
xfce4-panel	/plugins/plugin-1	launcher
xfce4-panel	/plugins/plugin-1/items	custom-menu.desktop
xfce4-panel	/plugins/plugin-4	systray
xfce4-panel	/plugins/plugin-4/icon-size	20
xfce4-panel	/plugins/plugin-4/size-max	20
xfce4-panel	/plugins/plugin-4/symbolic-icons	true
xfce4-panel	/plugins/plugin-4/single-row	true
xfce4-panel	/plugins/plugin-4/square-icons	true
xfce4-panel	/plugins/plugin-4/known-legacy-items	blueman	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	printer-applet	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	rede	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	miniaplicativo gerenciador de redes	array
STATE
PATH="$STUBS:$PATH" HOME="$HOME_CUSTOM" \
    XDG_CONFIG_HOME="$HOME_CUSTOM/.config" XDG_STATE_HOME="$HOME_CUSTOM/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_CUSTOM" \
    BRASIL_TEST_PANEL_RESTART="$TMP/panel-custom-restarted" \
    BRASIL_TEST_XFDESKTOP_RELOAD="$TMP/desktop-custom-reloaded" \
    bash "$MIGRATOR"

grep -Fqx $'xfce4-panel\t/plugins/plugin-1\tlauncher' "$STATE_CUSTOM"
grep -Fqx $'xfce4-panel\t/plugins/plugin-1/items\tcustom-menu.desktop' "$STATE_CUSTOM"
grep -Fqx $'xsettings\t/Net/IconThemeName\tPapirus' "$STATE_CUSTOM"
grep -Fqx 'Exec=/usr/bin/nm-applet --indicator' "$HOME_CUSTOM/.config/autostart/nm-applet.desktop"
[[ ! -e "$HOME_CUSTOM/.config/autostart/nm-applet.desktop.bak" ]]
grep -Fqx '1.0.37' "$HOME_CUSTOM/.local/state/brasil-linux/xfce-status-tray-icons-1.0.37"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/icon-size\t20' "$STATE_CUSTOM"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/size-max\t20' "$STATE_CUSTOM"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/symbolic-icons\ttrue' "$STATE_CUSTOM"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tblueman\tarray' "$STATE_CUSTOM"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tprinter-applet\tarray' "$STATE_CUSTOM"
if grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\trede' "$STATE_CUSTOM" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tminiaplicativo gerenciador de redes' "$STATE_CUSTOM"; then
    echo "Perfil personalizado manteve entradas legadas do NetworkManager." >&2
    exit 1
fi
[[ -e "$HOME_CUSTOM/.local/state/brasil-linux/nm-applet-modern-only-1.0.45" ]]
grep -Fqx $'thunar\t/last-view\tThunarIconView' "$STATE_CUSTOM"
grep -Fqx $'thunar\t/last-location-bar\tThunarLocationButtons' "$STATE_CUSTOM"
grep -Fqx "xfce4-desktop	/backdrop/screen0/monitor0/image-path	$CUSTOM_WALLPAPER" "$STATE_CUSTOM"
grep -Fqx "xfce4-desktop	/backdrop/screen0/monitor0/workspace0/last-image	$CUSTOM_WALLPAPER" "$STATE_CUSTOM"
grep -Fqx $'xfce4-desktop\t/desktop-icons/style\t1' "$STATE_CUSTOM"
grep -Fqx $'xfce4-desktop\t/desktop-icons/file-icons/show-home\tfalse' "$STATE_CUSTOM"
grep -Fqx $'xfce4-desktop\t/desktop-icons/icon-size\t64' "$STATE_CUSTOM"
grep -Fqx 'menu-width=620' "$HOME_CUSTOM/.config/xfce4/panel/whiskermenu-1.rc"
grep -Fqx 'menu-height=600' "$HOME_CUSTOM/.config/xfce4/panel/whiskermenu-1.rc"
grep -Fqx 'recent-items-max=25' "$HOME_CUSTOM/.config/xfce4/panel/whiskermenu-1.rc"
[[ -e "$TMP/panel-custom-restarted" ]]

# An account that already completed the old desktop migration still receives
# the independent NetworkManager StatusNotifier override.
HOME_MIGRATED="$TMP/home-migrated"
mkdir -p "$HOME_MIGRATED/.config" "$HOME_MIGRATED/.local/state/brasil-linux"
printf '%s\n' '1.0.25' >"$HOME_MIGRATED/.local/state/brasil-linux/xfce-branding-1.0.25"
STATE_MIGRATED="$TMP/xfconf-migrated"
cat >"$STATE_MIGRATED" <<'STATE'
xfce4-panel	/plugins/plugin-4	systray
xfce4-panel	/plugins/plugin-4/icon-size	24
xfce4-panel	/plugins/plugin-4/known-legacy-items	network	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	networkmanager applet	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	rede	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	miniaplicativo gerenciador de redes	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	Wi-Fi network connection “Office” active: 75%	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	blueman	array
xfce4-panel	/plugins/plugin-4/hidden-legacy-items	network	array
xfce4-panel	/plugins/plugin-4/hidden-legacy-items	miniaplicativo gerenciador de redes	array
STATE
LC_ALL=pt_BR.UTF-8 PATH="$STUBS:$PATH" HOME="$HOME_MIGRATED" \
    XDG_CONFIG_HOME="$HOME_MIGRATED/.config" XDG_STATE_HOME="$HOME_MIGRATED/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_MIGRATED" \
    BRASIL_TEST_PANEL_RESTART="$TMP/panel-migrated-restarted" \
    bash "$MIGRATOR"
grep -Fqx '1.0.25' "$HOME_MIGRATED/.local/state/brasil-linux/xfce-branding-1.0.25"
grep -Fqx '1.0.45' "$HOME_MIGRATED/.local/state/brasil-linux/nm-applet-modern-only-1.0.45"
grep -Fqx 'Exec=/usr/bin/nm-applet --indicator' "$HOME_MIGRATED/.config/autostart/nm-applet.desktop"
grep -Fqx '1.0.37' "$HOME_MIGRATED/.local/state/brasil-linux/xfce-status-tray-icons-1.0.37"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/icon-size\t0' "$STATE_MIGRATED"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/size-max\t24' "$STATE_MIGRATED"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/symbolic-icons\tfalse' "$STATE_MIGRATED"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tblueman\tarray' "$STATE_MIGRATED"
if grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tnetwork' "$STATE_MIGRATED" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\trede' "$STATE_MIGRATED" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tminiaplicativo gerenciador de redes' "$STATE_MIGRATED" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\tnetwork' "$STATE_MIGRATED" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\trede' "$STATE_MIGRATED" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\tminiaplicativo gerenciador de redes' "$STATE_MIGRATED"; then
    echo "Perfil previamente migrado manteve entradas legacy do NetworkManager." >&2
    exit 1
fi
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tblueman\tarray' "$STATE_MIGRATED"
[[ -e "$HOME_MIGRATED/.local/state/brasil-linux/nm-applet-modern-only-1.0.45" ]]
[[ -e "$TMP/panel-migrated-restarted" ]]

# Even when Debian's system autostart has the legacy Exec, BRASIL enforces
# the modern per-user override and deletes every NetworkManager legacy tray label.
HOME_SYSTEM="$TMP/home-system"
mkdir -p "$HOME_SYSTEM/.config/autostart" "$HOME_SYSTEM/.local/state/brasil-linux"
printf '%s\n' '1.0.25' >"$HOME_SYSTEM/.local/state/brasil-linux/xfce-branding-1.0.25"
printf '%s\n' '1.0.36' >"$HOME_SYSTEM/.local/state/brasil-linux/nm-applet-status-notifier-1.0.36"
printf '%s\n' '1.0.43' >"$HOME_SYSTEM/.local/state/brasil-linux/nm-applet-legacy-tray-cleanup-1.0.43"
STATE_SYSTEM="$TMP/xfconf-system"
cat >"$STATE_SYSTEM" <<'STATE'
xfce4-panel	/plugins/plugin-4	systray
xfce4-panel	/plugins/plugin-4/known-legacy-items	rede	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	miniaplicativo gerenciador de redes	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	blueman	array
xfce4-panel	/plugins/plugin-4/hidden-legacy-items	network	array
xfce4-panel	/plugins/plugin-4/hidden-legacy-items	printer-applet	array
STATE
LC_ALL=pt_BR.UTF-8 PATH="$STUBS:$PATH" HOME="$HOME_SYSTEM" \
    XDG_CONFIG_HOME="$HOME_SYSTEM/.config" XDG_STATE_HOME="$HOME_SYSTEM/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_SYSTEM" \
    bash "$MIGRATOR"
grep -Fqx 'Exec=/usr/bin/nm-applet --indicator' "$HOME_SYSTEM/.config/autostart/nm-applet.desktop"
if grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\trede' "$STATE_SYSTEM" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tminiaplicativo gerenciador de redes' "$STATE_SYSTEM" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\tnetwork' "$STATE_SYSTEM"; then
    echo "Autostart Debian legacy não foi substituído completamente." >&2
    exit 1
fi
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tblueman\tarray' "$STATE_SYSTEM"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\tprinter-applet\tarray' "$STATE_SYSTEM"
[[ ! -e "$HOME_SYSTEM/.local/state/brasil-linux/nm-applet-legacy-tray-cleanup-1.0.43" ]]
[[ ! -e "$HOME_SYSTEM/.local/state/brasil-linux/nm-applet-status-notifier-1.0.36" ]]
[[ -e "$HOME_SYSTEM/.local/state/brasil-linux/nm-applet-modern-only-1.0.45" ]]

# An existing dark BRASIL profile migrates to prefer-dark if the modern
# color scheme is still untouched.
HOME_DARK="$TMP/home-dark"
mkdir -p "$HOME_DARK/.config"
STATE_DARK="$TMP/xfconf-dark"
printf '%s\t%s\t%s\n' xsettings /Net/ThemeName BRASIL-Classico-Escuro >"$STATE_DARK"
printf '%s\n' "'default'" >"$TMP/dark-color-scheme"
PATH="$STUBS:$PATH" HOME="$HOME_DARK" \
    XDG_CONFIG_HOME="$HOME_DARK/.config" XDG_STATE_HOME="$HOME_DARK/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_DARK" \
    BRASIL_TEST_GSETTINGS_SCHEME="$TMP/dark-color-scheme" \
    BRASIL_TEST_THEME_SELECTOR_LOG="$TMP/dark-theme-selector.log" \
    BRASIL_THEME_SELECTOR="$STUBS/brasil-theme-selector" \
    BRASIL_TEST_PANEL_RESTART="$TMP/dark-panel-restarted" \
    BRASIL_TEST_XFDESKTOP_RELOAD="$TMP/dark-desktop-reloaded" \
    bash "$MIGRATOR"
grep -Fqx -- "--theme dark" "$TMP/dark-theme-selector.log"
grep -Fqx $'xsettings\t/Net/IconThemeName\tBRASIL' "$STATE_DARK"
grep -Fqx '1.0.25' "$HOME_DARK/.local/state/brasil-linux/xfce-branding-1.0.25"

# An explicit modern color preference is independent of the current BRASIL
# theme and must not be overwritten.
HOME_EXPLICIT="$TMP/home-explicit"
mkdir -p "$HOME_EXPLICIT/.config"
STATE_EXPLICIT="$TMP/xfconf-explicit"
printf '%s\t%s\t%s\n' xsettings /Net/ThemeName BRASIL-Classico-Escuro >"$STATE_EXPLICIT"
printf '%s\n' "'prefer-light'" >"$TMP/explicit-color-scheme"
PATH="$STUBS:$PATH" HOME="$HOME_EXPLICIT" \
    XDG_CONFIG_HOME="$HOME_EXPLICIT/.config" XDG_STATE_HOME="$HOME_EXPLICIT/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_EXPLICIT" \
    BRASIL_TEST_GSETTINGS_SCHEME="$TMP/explicit-color-scheme" \
    BRASIL_TEST_THEME_SELECTOR_LOG="$TMP/explicit-theme-selector.log" \
    BRASIL_THEME_SELECTOR="$STUBS/brasil-theme-selector" \
    BRASIL_TEST_PANEL_RESTART="$TMP/explicit-panel-restarted" \
    BRASIL_TEST_XFDESKTOP_RELOAD="$TMP/explicit-desktop-reloaded" \
    bash "$MIGRATOR"
[[ ! -e "$TMP/explicit-theme-selector.log" ]]

# A non-BRASIL GTK theme is not changed by this one-time profile migration.
HOME_OTHER="$TMP/home-other"
mkdir -p "$HOME_OTHER/.config"
STATE_OTHER="$TMP/xfconf-other"
printf '%s\t%s\t%s\n' xsettings /Net/ThemeName Adwaita-dark >"$STATE_OTHER"
PATH="$STUBS:$PATH" HOME="$HOME_OTHER" \
    XDG_CONFIG_HOME="$HOME_OTHER/.config" XDG_STATE_HOME="$HOME_OTHER/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_OTHER" \
    BRASIL_TEST_GSETTINGS_SCHEME="$TMP/default-color-scheme" \
    BRASIL_TEST_THEME_SELECTOR_LOG="$TMP/other-theme-selector.log" \
    BRASIL_THEME_SELECTOR="$STUBS/brasil-theme-selector" \
    BRASIL_TEST_PANEL_RESTART="$TMP/other-panel-restarted" \
    BRASIL_TEST_XFDESKTOP_RELOAD="$TMP/other-desktop-reloaded" \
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

# First-login autostart may race xfce4-panel restoring its plugin tree.
# Simulate the systray plugin appearing only after the migration has started.
HOME_PANEL_RACE="$TMP/home-panel-race"
mkdir -p "$HOME_PANEL_RACE/.config"
STATE_PANEL_RACE="$TMP/xfconf-panel-race"
printf 'xfce4-panel\t/plugins/plugin-4\tsystray\nxfce4-panel\t/plugins/plugin-4/known-legacy-items\trede\tarray\nxfce4-panel\t/plugins/plugin-4/known-legacy-items\tblueman\tarray\n' >"$STATE_PANEL_RACE"
PATH="$STUBS:$PATH" HOME="$HOME_PANEL_RACE" \
    XDG_CONFIG_HOME="$HOME_PANEL_RACE/.config" XDG_STATE_HOME="$HOME_PANEL_RACE/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_PANEL_RACE" \
    BRASIL_TEST_XFCONF_LIST_DELAY_FILE="$TMP/panel-list-count" \
    BRASIL_TEST_XFCONF_LIST_DELAY=3 \
    BRASIL_TEST_XFCE_PANEL_RUNNING=1 BRASIL_XFCE_PANEL_WAIT_ATTEMPTS=20 \
    bash "$MIGRATOR"
if grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\trede' "$STATE_PANEL_RACE"; then
    echo "A migração perdeu a janela de inicialização do plugin systray." >&2
    exit 1
fi
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tblueman\tarray' "$STATE_PANEL_RACE"

echo "Migração BRASIL Clássico 1.0.25: troca o Whisker pelo menu próprio e preserva plugins personalizados."
\t'"$CUSTOM_WALLPAPER" "$STATE_WALLPAPER"
done
# The active eDP connector had no initial Xfconf properties and must still
# receive BRASIL defaults; the unrelated custom monitor remains untouched.
for property in image-path last-image last-single-image workspace0/last-image; do
    grep -Fqx 
[[ -e "$TMP/wallpaper-desktop-reloaded" ]]

# An untouched 1.0.9 profile whose compatibility backdrop still points to
# Debian's default receives the BRASIL wallpaper and the classic desktop icons.
HOME_DEFAULT="$TMP/home-default"
mkdir -p "$HOME_DEFAULT/.config/xfce4/panel" "$HOME_DEFAULT/.config/gtk-3.0" "$HOME_DEFAULT/.config/gtk-4.0"
cat >"$HOME_DEFAULT/.config/gtk-3.0/settings.ini" <<'INI'
[Settings]
gtk-icon-theme-name=breeze
gtk-font-name=Sans 10
INI
cat >"$HOME_DEFAULT/.config/gtk-4.0/settings.ini" <<'INI'
[Settings]
gtk-icon-theme-name=breeze
INI
cat >"$HOME_DEFAULT/.config/xfce4/panel/whiskermenu-1.rc" <<'RC'
menu-width=640
menu-height=620
recent-items-max=10
RC
STATE_DEFAULT="$TMP/xfconf-default"
printf '%s\n' "'default'" >"$TMP/default-color-scheme"
cat >"$STATE_DEFAULT" <<STATE
xfce4-panel	/plugins/plugin-2/show-labels	true
xfce4-panel	/plugins/plugin-1	whiskermenu
xfce4-panel	/plugins/plugin-4	systray
xfce4-panel	/plugins/plugin-4/icon-size	24
xfce4-panel	/plugins/plugin-4/single-row	true
xfce4-panel	/plugins/plugin-4/square-icons	true
xfce4-panel	/plugins/plugin-4/known-legacy-items	network	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	networkmanager applet	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	rede	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	miniaplicativo gerenciador de redes	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	Wi-Fi network connection “Office” active: 75%	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	wired network connection “Ethernet” active: 100%	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	blueman	array
xfce4-panel	/plugins/plugin-4/hidden-legacy-items	printer-applet
xfce4-panel	/plugins/plugin-4/hidden-legacy-items	network	array
xfce4-panel	/plugins/plugin-4/hidden-legacy-items	miniaplicativo gerenciador de redes	array
xfce4-panel	/plugins/plugin-4/hidden-legacy-items	wired network connection “Ethernet” active: 100%	array
xfce4-panel	/plugins/plugin-4/known-items	nm-applet
xsettings	/Net/ThemeName	BRASIL-Classico
xsettings	/Net/IconThemeName	breeze
xfce4-desktop	/backdrop/screen0/monitor0/image-path	$DEBIAN_DEFAULT
xfce4-desktop	/backdrop/screen0/monitor0/last-image	$DEBIAN_DEFAULT
xfce4-desktop	/backdrop/screen0/monitor0/last-single-image	$DEBIAN_DEFAULT
xfce4-desktop	/backdrop/screen0/monitor0/workspace0/last-image	$BRASIL_WALLPAPER
xfce4-desktop	/backdrop/screen0/monitor0/workspace0/image-style	5
xfce4-desktop	/backdrop/screen0/monitor1/image-path	$DEBIAN_DEFAULT
xfce4-desktop	/backdrop/screen0/monitor1/last-image	$DEBIAN_DEFAULT
xfce4-desktop	/backdrop/screen0/monitor1/last-single-image	$DEBIAN_DEFAULT
STATE
NM_PROC_LEGACY="$TMP/proc-legacy"
mkdir -p "$NM_PROC_LEGACY/4242"
printf '%s\0' '/usr/bin/nm-applet' >"$NM_PROC_LEGACY/4242/cmdline"
LC_ALL=pt_BR.UTF-8 PATH="$STUBS:$PATH" HOME="$HOME_DEFAULT" \
    XDG_CONFIG_HOME="$HOME_DEFAULT/.config" XDG_STATE_HOME="$HOME_DEFAULT/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_DEFAULT" \
    BRASIL_TEST_GSETTINGS_SCHEME="$TMP/default-color-scheme" \
    BRASIL_TEST_THEME_SELECTOR_LOG="$TMP/theme-selector.log" \
    BRASIL_THEME_SELECTOR="$STUBS/brasil-theme-selector" \
    BRASIL_TEST_PANEL_RESTART="$TMP/panel-restarted" \
    BRASIL_TEST_XFDESKTOP_RELOAD="$TMP/desktop-reloaded" \
    BRASIL_TEST_XFCONF_TRACE_FILE="$TMP/xfconf-query.trace" \
    BRASIL_NM_PROC_ROOT="$NM_PROC_LEGACY" \
    BRASIL_TEST_NM_PROCESS_ACTION_LOG="$TMP/nm-applet-process.log" \
    bash -x "$MIGRATOR" 2>"$TMP/default-migration.trace"

grep -Fqx 'false' <(awk -F '\t' '$1=="xfce4-panel" && $2=="/plugins/plugin-2/show-labels" {print $3}' "$STATE_DEFAULT")
grep -Fqx $'xfce4-panel\t/plugins/plugin-1\tlauncher' "$STATE_DEFAULT"
grep -Fqx $'xfce4-panel\t/plugins/plugin-1/items\t/usr/share/applications/brasil-start-menu.desktop\tarray' "$STATE_DEFAULT"
grep -Fqx $'xsettings\t/Net/IconThemeName\tBRASIL' "$STATE_DEFAULT"
grep -Fqx 'gtk-icon-theme-name=BRASIL' "$HOME_DEFAULT/.config/gtk-3.0/settings.ini"
grep -Fqx 'gtk-icon-theme-name=BRASIL' "$HOME_DEFAULT/.config/gtk-4.0/settings.ini"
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
grep -Fqx 'menu-width=580' "$HOME_DEFAULT/.config/xfce4/panel/whiskermenu-1.rc"
grep -Fqx 'menu-height=520' "$HOME_DEFAULT/.config/xfce4/panel/whiskermenu-1.rc"
grep -Fqx 'recent-items-max=10' "$HOME_DEFAULT/.config/xfce4/panel/whiskermenu-1.rc"
[[ -e "$TMP/panel-restarted" && -e "$TMP/desktop-reloaded" ]]
grep -Fqx -- "--theme light" "$TMP/theme-selector.log"
grep -Fqx '1.0.25' "$HOME_DEFAULT/.local/state/brasil-linux/xfce-branding-1.0.25"
grep -Fqx '1.0.45' "$HOME_DEFAULT/.local/state/brasil-linux/nm-applet-modern-only-1.0.45"
grep -Fqx 'Exec=/usr/bin/nm-applet --indicator' "$HOME_DEFAULT/.config/autostart/nm-applet.desktop"
grep -Fqx 'stop 4242' "$TMP/nm-applet-process.log"
grep -Fqx 'start /usr/bin/nm-applet --indicator' "$TMP/nm-applet-process.log"
[[ ! -e "$NM_PROC_LEGACY/4242/cmdline" ]]

# A running modern AppIndicator instance is preserved while any legacy duplicate is stopped.
NM_PROC_BOTH="$TMP/proc-both"
mkdir -p "$NM_PROC_BOTH/4243" "$NM_PROC_BOTH/4244"
printf '%s\0' '/usr/bin/nm-applet' >"$NM_PROC_BOTH/4243/cmdline"
printf '%s\0%s\0' '/usr/bin/nm-applet' '--indicator' >"$NM_PROC_BOTH/4244/cmdline"
LC_ALL=pt_BR.UTF-8 PATH="$STUBS:$PATH" HOME="$HOME_DEFAULT" \
    XDG_CONFIG_HOME="$HOME_DEFAULT/.config" XDG_STATE_HOME="$HOME_DEFAULT/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_DEFAULT" \
    BRASIL_TEST_GSETTINGS_SCHEME="$TMP/default-color-scheme" \
    BRASIL_TEST_THEME_SELECTOR_LOG="$TMP/theme-selector.log" \
    BRASIL_THEME_SELECTOR="$STUBS/brasil-theme-selector" \
    BRASIL_TEST_PANEL_RESTART="$TMP/panel-restarted" \
    BRASIL_TEST_XFDESKTOP_RELOAD="$TMP/desktop-reloaded" \
    BRASIL_NM_PROC_ROOT="$NM_PROC_BOTH" \
    BRASIL_TEST_NM_PROCESS_ACTION_LOG="$TMP/nm-applet-process-both.log" \
    bash "$MIGRATOR"
grep -Fqx 'stop 4243' "$TMP/nm-applet-process-both.log"
if grep -Fq 'start /usr/bin/nm-applet --indicator' "$TMP/nm-applet-process-both.log"; then
    echo "A migração duplicou um indicador moderno que já estava ativo." >&2
    exit 1
fi
[[ -e "$NM_PROC_BOTH/4244/cmdline" ]]
grep -Fqx '1.0.37' "$HOME_DEFAULT/.local/state/brasil-linux/xfce-status-tray-icons-1.0.37"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/icon-size\t0' "$STATE_DEFAULT"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/size-max\t24' "$STATE_DEFAULT"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/symbolic-icons\tfalse' "$STATE_DEFAULT"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tblueman\tarray' "$STATE_DEFAULT"
if grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tnetwork' "$STATE_DEFAULT" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tnetworkmanager applet' "$STATE_DEFAULT" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tWi-Fi network connection' "$STATE_DEFAULT" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\twired network connection' "$STATE_DEFAULT" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\trede' "$STATE_DEFAULT" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tminiaplicativo gerenciador de redes' "$STATE_DEFAULT"; then
    echo "Entradas legadas do NetworkManager permaneceram visíveis na bandeja." >&2
    exit 1
fi
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\tprinter-applet\tarray' "$STATE_DEFAULT"
if grep -Fq $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\tnetwork' "$STATE_DEFAULT" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\trede' "$STATE_DEFAULT" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\tminiaplicativo gerenciador de redes' "$STATE_DEFAULT" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\twired network connection' "$STATE_DEFAULT"; then
    echo "Entradas legadas do NetworkManager permaneceram na lista oculta." >&2
    exit 1
fi
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/known-items\tnm-applet' "$STATE_DEFAULT"
grep -Fqx '1.0.45' "$HOME_DEFAULT/.local/state/brasil-linux/nm-applet-modern-only-1.0.45"
[[ ! -e "$HOME_DEFAULT/.local/state/brasil-linux/nm-applet-legacy-tray-cleanup-1.0.43" ]]
grep -Fqx $'thunar\t/last-view\tThunarDetailsView' "$STATE_DEFAULT"
grep -Fqx $'thunar\t/last-side-pane\tThunarShortcutsPane' "$STATE_DEFAULT"
grep -Fqx $'thunar\t/last-location-bar\tThunarLocationButtons' "$STATE_DEFAULT"
grep -Fqx $'thunar\t/last-details-view-visible-columns\tTHUNAR_COLUMN_NAME,THUNAR_COLUMN_SIZE,THUNAR_COLUMN_TYPE,THUNAR_COLUMN_DATE_MODIFIED' "$STATE_DEFAULT"
grep -Fqx $'thunar\t/last-show-hidden\tfalse' "$STATE_DEFAULT"
grep -Fqx $'thunar\t/last-statusbar-visible\ttrue' "$STATE_DEFAULT"
grep -Fqx $'thunar\t/misc-single-click\tfalse' "$STATE_DEFAULT"
grep -Fqx $'thunar\t/misc-confirm-move-to-trash\ttrue' "$STATE_DEFAULT"

# Custom wallpaper, icon layout, menu sizing and a hidden Home icon remain
# untouched. Missing secondary icon toggles may still receive safe defaults.
HOME_CUSTOM="$TMP/home-custom"
mkdir -p "$HOME_CUSTOM/.config/xfce4/panel" "$HOME_CUSTOM/.config/autostart"
cat >"$HOME_CUSTOM/.config/autostart/nm-applet.desktop" <<'DESKTOP'
[Desktop Entry]
Type=Application
Name=User Network Applet
Exec=/usr/bin/nm-applet --user-custom-option
DESKTOP
cat >"$HOME_CUSTOM/.config/autostart/nm-applet.desktop.bak" <<'DESKTOP'
[Desktop Entry]
Exec=/usr/bin/nm-applet
DESKTOP
cat >"$HOME_CUSTOM/.config/xfce4/panel/whiskermenu-1.rc" <<'RC'
menu-width=620
menu-height=600
recent-items-max=25
RC
CUSTOM_WALLPAPER="$HOME_CUSTOM/Pictures/personal.jpg"
STATE_CUSTOM="$TMP/xfconf-custom"
cat >"$STATE_CUSTOM" <<STATE
xfce4-panel	/plugins/plugin-2/show-labels	false
xsettings	/Net/ThemeName	BRASIL-Classico
xsettings	/Net/IconThemeName	Papirus
thunar	/last-view	ThunarIconView
xfce4-desktop	/backdrop/screen0/monitor0/image-path	$CUSTOM_WALLPAPER
xfce4-desktop	/backdrop/screen0/monitor0/last-image	$CUSTOM_WALLPAPER
xfce4-desktop	/backdrop/screen0/monitor0/last-single-image	$CUSTOM_WALLPAPER
xfce4-desktop	/backdrop/screen0/monitor0/workspace0/last-image	$CUSTOM_WALLPAPER
xfce4-desktop	/desktop-icons/style	1
xfce4-desktop	/desktop-icons/file-icons/show-home	false
xfce4-desktop	/desktop-icons/icon-size	64
xfce4-panel	/plugins/plugin-1	launcher
xfce4-panel	/plugins/plugin-1/items	custom-menu.desktop
xfce4-panel	/plugins/plugin-4	systray
xfce4-panel	/plugins/plugin-4/icon-size	20
xfce4-panel	/plugins/plugin-4/size-max	20
xfce4-panel	/plugins/plugin-4/symbolic-icons	true
xfce4-panel	/plugins/plugin-4/single-row	true
xfce4-panel	/plugins/plugin-4/square-icons	true
xfce4-panel	/plugins/plugin-4/known-legacy-items	blueman	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	printer-applet	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	rede	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	miniaplicativo gerenciador de redes	array
STATE
PATH="$STUBS:$PATH" HOME="$HOME_CUSTOM" \
    XDG_CONFIG_HOME="$HOME_CUSTOM/.config" XDG_STATE_HOME="$HOME_CUSTOM/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_CUSTOM" \
    BRASIL_TEST_PANEL_RESTART="$TMP/panel-custom-restarted" \
    BRASIL_TEST_XFDESKTOP_RELOAD="$TMP/desktop-custom-reloaded" \
    bash "$MIGRATOR"

grep -Fqx $'xfce4-panel\t/plugins/plugin-1\tlauncher' "$STATE_CUSTOM"
grep -Fqx $'xfce4-panel\t/plugins/plugin-1/items\tcustom-menu.desktop' "$STATE_CUSTOM"
grep -Fqx $'xsettings\t/Net/IconThemeName\tPapirus' "$STATE_CUSTOM"
grep -Fqx 'Exec=/usr/bin/nm-applet --indicator' "$HOME_CUSTOM/.config/autostart/nm-applet.desktop"
[[ ! -e "$HOME_CUSTOM/.config/autostart/nm-applet.desktop.bak" ]]
grep -Fqx '1.0.37' "$HOME_CUSTOM/.local/state/brasil-linux/xfce-status-tray-icons-1.0.37"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/icon-size\t20' "$STATE_CUSTOM"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/size-max\t20' "$STATE_CUSTOM"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/symbolic-icons\ttrue' "$STATE_CUSTOM"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tblueman\tarray' "$STATE_CUSTOM"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tprinter-applet\tarray' "$STATE_CUSTOM"
if grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\trede' "$STATE_CUSTOM" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tminiaplicativo gerenciador de redes' "$STATE_CUSTOM"; then
    echo "Perfil personalizado manteve entradas legadas do NetworkManager." >&2
    exit 1
fi
[[ -e "$HOME_CUSTOM/.local/state/brasil-linux/nm-applet-modern-only-1.0.45" ]]
grep -Fqx $'thunar\t/last-view\tThunarIconView' "$STATE_CUSTOM"
grep -Fqx $'thunar\t/last-location-bar\tThunarLocationButtons' "$STATE_CUSTOM"
grep -Fqx "xfce4-desktop	/backdrop/screen0/monitor0/image-path	$CUSTOM_WALLPAPER" "$STATE_CUSTOM"
grep -Fqx "xfce4-desktop	/backdrop/screen0/monitor0/workspace0/last-image	$CUSTOM_WALLPAPER" "$STATE_CUSTOM"
grep -Fqx $'xfce4-desktop\t/desktop-icons/style\t1' "$STATE_CUSTOM"
grep -Fqx $'xfce4-desktop\t/desktop-icons/file-icons/show-home\tfalse' "$STATE_CUSTOM"
grep -Fqx $'xfce4-desktop\t/desktop-icons/icon-size\t64' "$STATE_CUSTOM"
grep -Fqx 'menu-width=620' "$HOME_CUSTOM/.config/xfce4/panel/whiskermenu-1.rc"
grep -Fqx 'menu-height=600' "$HOME_CUSTOM/.config/xfce4/panel/whiskermenu-1.rc"
grep -Fqx 'recent-items-max=25' "$HOME_CUSTOM/.config/xfce4/panel/whiskermenu-1.rc"
[[ -e "$TMP/panel-custom-restarted" ]]

# An account that already completed the old desktop migration still receives
# the independent NetworkManager StatusNotifier override.
HOME_MIGRATED="$TMP/home-migrated"
mkdir -p "$HOME_MIGRATED/.config" "$HOME_MIGRATED/.local/state/brasil-linux"
printf '%s\n' '1.0.25' >"$HOME_MIGRATED/.local/state/brasil-linux/xfce-branding-1.0.25"
STATE_MIGRATED="$TMP/xfconf-migrated"
cat >"$STATE_MIGRATED" <<'STATE'
xfce4-panel	/plugins/plugin-4	systray
xfce4-panel	/plugins/plugin-4/icon-size	24
xfce4-panel	/plugins/plugin-4/known-legacy-items	network	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	networkmanager applet	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	rede	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	miniaplicativo gerenciador de redes	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	Wi-Fi network connection “Office” active: 75%	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	blueman	array
xfce4-panel	/plugins/plugin-4/hidden-legacy-items	network	array
xfce4-panel	/plugins/plugin-4/hidden-legacy-items	miniaplicativo gerenciador de redes	array
STATE
LC_ALL=pt_BR.UTF-8 PATH="$STUBS:$PATH" HOME="$HOME_MIGRATED" \
    XDG_CONFIG_HOME="$HOME_MIGRATED/.config" XDG_STATE_HOME="$HOME_MIGRATED/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_MIGRATED" \
    BRASIL_TEST_PANEL_RESTART="$TMP/panel-migrated-restarted" \
    bash "$MIGRATOR"
grep -Fqx '1.0.25' "$HOME_MIGRATED/.local/state/brasil-linux/xfce-branding-1.0.25"
grep -Fqx '1.0.45' "$HOME_MIGRATED/.local/state/brasil-linux/nm-applet-modern-only-1.0.45"
grep -Fqx 'Exec=/usr/bin/nm-applet --indicator' "$HOME_MIGRATED/.config/autostart/nm-applet.desktop"
grep -Fqx '1.0.37' "$HOME_MIGRATED/.local/state/brasil-linux/xfce-status-tray-icons-1.0.37"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/icon-size\t0' "$STATE_MIGRATED"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/size-max\t24' "$STATE_MIGRATED"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/symbolic-icons\tfalse' "$STATE_MIGRATED"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tblueman\tarray' "$STATE_MIGRATED"
if grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tnetwork' "$STATE_MIGRATED" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\trede' "$STATE_MIGRATED" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tminiaplicativo gerenciador de redes' "$STATE_MIGRATED" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\tnetwork' "$STATE_MIGRATED" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\trede' "$STATE_MIGRATED" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\tminiaplicativo gerenciador de redes' "$STATE_MIGRATED"; then
    echo "Perfil previamente migrado manteve entradas legacy do NetworkManager." >&2
    exit 1
fi
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tblueman\tarray' "$STATE_MIGRATED"
[[ -e "$HOME_MIGRATED/.local/state/brasil-linux/nm-applet-modern-only-1.0.45" ]]
[[ -e "$TMP/panel-migrated-restarted" ]]

# Even when Debian's system autostart has the legacy Exec, BRASIL enforces
# the modern per-user override and deletes every NetworkManager legacy tray label.
HOME_SYSTEM="$TMP/home-system"
mkdir -p "$HOME_SYSTEM/.config/autostart" "$HOME_SYSTEM/.local/state/brasil-linux"
printf '%s\n' '1.0.25' >"$HOME_SYSTEM/.local/state/brasil-linux/xfce-branding-1.0.25"
printf '%s\n' '1.0.36' >"$HOME_SYSTEM/.local/state/brasil-linux/nm-applet-status-notifier-1.0.36"
printf '%s\n' '1.0.43' >"$HOME_SYSTEM/.local/state/brasil-linux/nm-applet-legacy-tray-cleanup-1.0.43"
STATE_SYSTEM="$TMP/xfconf-system"
cat >"$STATE_SYSTEM" <<'STATE'
xfce4-panel	/plugins/plugin-4	systray
xfce4-panel	/plugins/plugin-4/known-legacy-items	rede	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	miniaplicativo gerenciador de redes	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	blueman	array
xfce4-panel	/plugins/plugin-4/hidden-legacy-items	network	array
xfce4-panel	/plugins/plugin-4/hidden-legacy-items	printer-applet	array
STATE
LC_ALL=pt_BR.UTF-8 PATH="$STUBS:$PATH" HOME="$HOME_SYSTEM" \
    XDG_CONFIG_HOME="$HOME_SYSTEM/.config" XDG_STATE_HOME="$HOME_SYSTEM/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_SYSTEM" \
    bash "$MIGRATOR"
grep -Fqx 'Exec=/usr/bin/nm-applet --indicator' "$HOME_SYSTEM/.config/autostart/nm-applet.desktop"
if grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\trede' "$STATE_SYSTEM" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tminiaplicativo gerenciador de redes' "$STATE_SYSTEM" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\tnetwork' "$STATE_SYSTEM"; then
    echo "Autostart Debian legacy não foi substituído completamente." >&2
    exit 1
fi
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tblueman\tarray' "$STATE_SYSTEM"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\tprinter-applet\tarray' "$STATE_SYSTEM"
[[ ! -e "$HOME_SYSTEM/.local/state/brasil-linux/nm-applet-legacy-tray-cleanup-1.0.43" ]]
[[ ! -e "$HOME_SYSTEM/.local/state/brasil-linux/nm-applet-status-notifier-1.0.36" ]]
[[ -e "$HOME_SYSTEM/.local/state/brasil-linux/nm-applet-modern-only-1.0.45" ]]

# An existing dark BRASIL profile migrates to prefer-dark if the modern
# color scheme is still untouched.
HOME_DARK="$TMP/home-dark"
mkdir -p "$HOME_DARK/.config"
STATE_DARK="$TMP/xfconf-dark"
printf '%s\t%s\t%s\n' xsettings /Net/ThemeName BRASIL-Classico-Escuro >"$STATE_DARK"
printf '%s\n' "'default'" >"$TMP/dark-color-scheme"
PATH="$STUBS:$PATH" HOME="$HOME_DARK" \
    XDG_CONFIG_HOME="$HOME_DARK/.config" XDG_STATE_HOME="$HOME_DARK/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_DARK" \
    BRASIL_TEST_GSETTINGS_SCHEME="$TMP/dark-color-scheme" \
    BRASIL_TEST_THEME_SELECTOR_LOG="$TMP/dark-theme-selector.log" \
    BRASIL_THEME_SELECTOR="$STUBS/brasil-theme-selector" \
    BRASIL_TEST_PANEL_RESTART="$TMP/dark-panel-restarted" \
    BRASIL_TEST_XFDESKTOP_RELOAD="$TMP/dark-desktop-reloaded" \
    bash "$MIGRATOR"
grep -Fqx -- "--theme dark" "$TMP/dark-theme-selector.log"
grep -Fqx $'xsettings\t/Net/IconThemeName\tBRASIL' "$STATE_DARK"
grep -Fqx '1.0.25' "$HOME_DARK/.local/state/brasil-linux/xfce-branding-1.0.25"

# An explicit modern color preference is independent of the current BRASIL
# theme and must not be overwritten.
HOME_EXPLICIT="$TMP/home-explicit"
mkdir -p "$HOME_EXPLICIT/.config"
STATE_EXPLICIT="$TMP/xfconf-explicit"
printf '%s\t%s\t%s\n' xsettings /Net/ThemeName BRASIL-Classico-Escuro >"$STATE_EXPLICIT"
printf '%s\n' "'prefer-light'" >"$TMP/explicit-color-scheme"
PATH="$STUBS:$PATH" HOME="$HOME_EXPLICIT" \
    XDG_CONFIG_HOME="$HOME_EXPLICIT/.config" XDG_STATE_HOME="$HOME_EXPLICIT/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_EXPLICIT" \
    BRASIL_TEST_GSETTINGS_SCHEME="$TMP/explicit-color-scheme" \
    BRASIL_TEST_THEME_SELECTOR_LOG="$TMP/explicit-theme-selector.log" \
    BRASIL_THEME_SELECTOR="$STUBS/brasil-theme-selector" \
    BRASIL_TEST_PANEL_RESTART="$TMP/explicit-panel-restarted" \
    BRASIL_TEST_XFDESKTOP_RELOAD="$TMP/explicit-desktop-reloaded" \
    bash "$MIGRATOR"
[[ ! -e "$TMP/explicit-theme-selector.log" ]]

# A non-BRASIL GTK theme is not changed by this one-time profile migration.
HOME_OTHER="$TMP/home-other"
mkdir -p "$HOME_OTHER/.config"
STATE_OTHER="$TMP/xfconf-other"
printf '%s\t%s\t%s\n' xsettings /Net/ThemeName Adwaita-dark >"$STATE_OTHER"
PATH="$STUBS:$PATH" HOME="$HOME_OTHER" \
    XDG_CONFIG_HOME="$HOME_OTHER/.config" XDG_STATE_HOME="$HOME_OTHER/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_OTHER" \
    BRASIL_TEST_GSETTINGS_SCHEME="$TMP/default-color-scheme" \
    BRASIL_TEST_THEME_SELECTOR_LOG="$TMP/other-theme-selector.log" \
    BRASIL_THEME_SELECTOR="$STUBS/brasil-theme-selector" \
    BRASIL_TEST_PANEL_RESTART="$TMP/other-panel-restarted" \
    BRASIL_TEST_XFDESKTOP_RELOAD="$TMP/other-desktop-reloaded" \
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

# First-login autostart may race xfce4-panel restoring its plugin tree.
# Simulate the systray plugin appearing only after the migration has started.
HOME_PANEL_RACE="$TMP/home-panel-race"
mkdir -p "$HOME_PANEL_RACE/.config"
STATE_PANEL_RACE="$TMP/xfconf-panel-race"
printf 'xfce4-panel\t/plugins/plugin-4\tsystray\nxfce4-panel\t/plugins/plugin-4/known-legacy-items\trede\tarray\nxfce4-panel\t/plugins/plugin-4/known-legacy-items\tblueman\tarray\n' >"$STATE_PANEL_RACE"
PATH="$STUBS:$PATH" HOME="$HOME_PANEL_RACE" \
    XDG_CONFIG_HOME="$HOME_PANEL_RACE/.config" XDG_STATE_HOME="$HOME_PANEL_RACE/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_PANEL_RACE" \
    BRASIL_TEST_XFCONF_LIST_DELAY_FILE="$TMP/panel-list-count" \
    BRASIL_TEST_XFCONF_LIST_DELAY=3 \
    BRASIL_TEST_XFCE_PANEL_RUNNING=1 BRASIL_XFCE_PANEL_WAIT_ATTEMPTS=20 \
    bash "$MIGRATOR"
if grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\trede' "$STATE_PANEL_RACE"; then
    echo "A migração perdeu a janela de inicialização do plugin systray." >&2
    exit 1
fi
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tblueman\tarray' "$STATE_PANEL_RACE"

echo "Migração BRASIL Clássico 1.0.25: troca o Whisker pelo menu próprio e preserva plugins personalizados."
xfce4-desktop\t/backdrop/screen0/monitoreDP/'"$property"
[[ -e "$TMP/wallpaper-desktop-reloaded" ]]

# An untouched 1.0.9 profile whose compatibility backdrop still points to
# Debian's default receives the BRASIL wallpaper and the classic desktop icons.
HOME_DEFAULT="$TMP/home-default"
mkdir -p "$HOME_DEFAULT/.config/xfce4/panel" "$HOME_DEFAULT/.config/gtk-3.0" "$HOME_DEFAULT/.config/gtk-4.0"
cat >"$HOME_DEFAULT/.config/gtk-3.0/settings.ini" <<'INI'
[Settings]
gtk-icon-theme-name=breeze
gtk-font-name=Sans 10
INI
cat >"$HOME_DEFAULT/.config/gtk-4.0/settings.ini" <<'INI'
[Settings]
gtk-icon-theme-name=breeze
INI
cat >"$HOME_DEFAULT/.config/xfce4/panel/whiskermenu-1.rc" <<'RC'
menu-width=640
menu-height=620
recent-items-max=10
RC
STATE_DEFAULT="$TMP/xfconf-default"
printf '%s\n' "'default'" >"$TMP/default-color-scheme"
cat >"$STATE_DEFAULT" <<STATE
xfce4-panel	/plugins/plugin-2/show-labels	true
xfce4-panel	/plugins/plugin-1	whiskermenu
xfce4-panel	/plugins/plugin-4	systray
xfce4-panel	/plugins/plugin-4/icon-size	24
xfce4-panel	/plugins/plugin-4/single-row	true
xfce4-panel	/plugins/plugin-4/square-icons	true
xfce4-panel	/plugins/plugin-4/known-legacy-items	network	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	networkmanager applet	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	rede	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	miniaplicativo gerenciador de redes	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	Wi-Fi network connection “Office” active: 75%	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	wired network connection “Ethernet” active: 100%	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	blueman	array
xfce4-panel	/plugins/plugin-4/hidden-legacy-items	printer-applet
xfce4-panel	/plugins/plugin-4/hidden-legacy-items	network	array
xfce4-panel	/plugins/plugin-4/hidden-legacy-items	miniaplicativo gerenciador de redes	array
xfce4-panel	/plugins/plugin-4/hidden-legacy-items	wired network connection “Ethernet” active: 100%	array
xfce4-panel	/plugins/plugin-4/known-items	nm-applet
xsettings	/Net/ThemeName	BRASIL-Classico
xsettings	/Net/IconThemeName	breeze
xfce4-desktop	/backdrop/screen0/monitor0/image-path	$DEBIAN_DEFAULT
xfce4-desktop	/backdrop/screen0/monitor0/last-image	$DEBIAN_DEFAULT
xfce4-desktop	/backdrop/screen0/monitor0/last-single-image	$DEBIAN_DEFAULT
xfce4-desktop	/backdrop/screen0/monitor0/workspace0/last-image	$BRASIL_WALLPAPER
xfce4-desktop	/backdrop/screen0/monitor0/workspace0/image-style	5
xfce4-desktop	/backdrop/screen0/monitor1/image-path	$DEBIAN_DEFAULT
xfce4-desktop	/backdrop/screen0/monitor1/last-image	$DEBIAN_DEFAULT
xfce4-desktop	/backdrop/screen0/monitor1/last-single-image	$DEBIAN_DEFAULT
STATE
NM_PROC_LEGACY="$TMP/proc-legacy"
mkdir -p "$NM_PROC_LEGACY/4242"
printf '%s\0' '/usr/bin/nm-applet' >"$NM_PROC_LEGACY/4242/cmdline"
LC_ALL=pt_BR.UTF-8 PATH="$STUBS:$PATH" HOME="$HOME_DEFAULT" \
    XDG_CONFIG_HOME="$HOME_DEFAULT/.config" XDG_STATE_HOME="$HOME_DEFAULT/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_DEFAULT" \
    BRASIL_TEST_GSETTINGS_SCHEME="$TMP/default-color-scheme" \
    BRASIL_TEST_THEME_SELECTOR_LOG="$TMP/theme-selector.log" \
    BRASIL_THEME_SELECTOR="$STUBS/brasil-theme-selector" \
    BRASIL_TEST_PANEL_RESTART="$TMP/panel-restarted" \
    BRASIL_TEST_XFDESKTOP_RELOAD="$TMP/desktop-reloaded" \
    BRASIL_TEST_XFCONF_TRACE_FILE="$TMP/xfconf-query.trace" \
    BRASIL_NM_PROC_ROOT="$NM_PROC_LEGACY" \
    BRASIL_TEST_NM_PROCESS_ACTION_LOG="$TMP/nm-applet-process.log" \
    bash -x "$MIGRATOR" 2>"$TMP/default-migration.trace"

grep -Fqx 'false' <(awk -F '\t' '$1=="xfce4-panel" && $2=="/plugins/plugin-2/show-labels" {print $3}' "$STATE_DEFAULT")
grep -Fqx $'xfce4-panel\t/plugins/plugin-1\tlauncher' "$STATE_DEFAULT"
grep -Fqx $'xfce4-panel\t/plugins/plugin-1/items\t/usr/share/applications/brasil-start-menu.desktop\tarray' "$STATE_DEFAULT"
grep -Fqx $'xsettings\t/Net/IconThemeName\tBRASIL' "$STATE_DEFAULT"
grep -Fqx 'gtk-icon-theme-name=BRASIL' "$HOME_DEFAULT/.config/gtk-3.0/settings.ini"
grep -Fqx 'gtk-icon-theme-name=BRASIL' "$HOME_DEFAULT/.config/gtk-4.0/settings.ini"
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
grep -Fqx 'menu-width=580' "$HOME_DEFAULT/.config/xfce4/panel/whiskermenu-1.rc"
grep -Fqx 'menu-height=520' "$HOME_DEFAULT/.config/xfce4/panel/whiskermenu-1.rc"
grep -Fqx 'recent-items-max=10' "$HOME_DEFAULT/.config/xfce4/panel/whiskermenu-1.rc"
[[ -e "$TMP/panel-restarted" && -e "$TMP/desktop-reloaded" ]]
grep -Fqx -- "--theme light" "$TMP/theme-selector.log"
grep -Fqx '1.0.25' "$HOME_DEFAULT/.local/state/brasil-linux/xfce-branding-1.0.25"
grep -Fqx '1.0.45' "$HOME_DEFAULT/.local/state/brasil-linux/nm-applet-modern-only-1.0.45"
grep -Fqx 'Exec=/usr/bin/nm-applet --indicator' "$HOME_DEFAULT/.config/autostart/nm-applet.desktop"
grep -Fqx 'stop 4242' "$TMP/nm-applet-process.log"
grep -Fqx 'start /usr/bin/nm-applet --indicator' "$TMP/nm-applet-process.log"
[[ ! -e "$NM_PROC_LEGACY/4242/cmdline" ]]

# A running modern AppIndicator instance is preserved while any legacy duplicate is stopped.
NM_PROC_BOTH="$TMP/proc-both"
mkdir -p "$NM_PROC_BOTH/4243" "$NM_PROC_BOTH/4244"
printf '%s\0' '/usr/bin/nm-applet' >"$NM_PROC_BOTH/4243/cmdline"
printf '%s\0%s\0' '/usr/bin/nm-applet' '--indicator' >"$NM_PROC_BOTH/4244/cmdline"
LC_ALL=pt_BR.UTF-8 PATH="$STUBS:$PATH" HOME="$HOME_DEFAULT" \
    XDG_CONFIG_HOME="$HOME_DEFAULT/.config" XDG_STATE_HOME="$HOME_DEFAULT/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_DEFAULT" \
    BRASIL_TEST_GSETTINGS_SCHEME="$TMP/default-color-scheme" \
    BRASIL_TEST_THEME_SELECTOR_LOG="$TMP/theme-selector.log" \
    BRASIL_THEME_SELECTOR="$STUBS/brasil-theme-selector" \
    BRASIL_TEST_PANEL_RESTART="$TMP/panel-restarted" \
    BRASIL_TEST_XFDESKTOP_RELOAD="$TMP/desktop-reloaded" \
    BRASIL_NM_PROC_ROOT="$NM_PROC_BOTH" \
    BRASIL_TEST_NM_PROCESS_ACTION_LOG="$TMP/nm-applet-process-both.log" \
    bash "$MIGRATOR"
grep -Fqx 'stop 4243' "$TMP/nm-applet-process-both.log"
if grep -Fq 'start /usr/bin/nm-applet --indicator' "$TMP/nm-applet-process-both.log"; then
    echo "A migração duplicou um indicador moderno que já estava ativo." >&2
    exit 1
fi
[[ -e "$NM_PROC_BOTH/4244/cmdline" ]]
grep -Fqx '1.0.37' "$HOME_DEFAULT/.local/state/brasil-linux/xfce-status-tray-icons-1.0.37"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/icon-size\t0' "$STATE_DEFAULT"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/size-max\t24' "$STATE_DEFAULT"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/symbolic-icons\tfalse' "$STATE_DEFAULT"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tblueman\tarray' "$STATE_DEFAULT"
if grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tnetwork' "$STATE_DEFAULT" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tnetworkmanager applet' "$STATE_DEFAULT" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tWi-Fi network connection' "$STATE_DEFAULT" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\twired network connection' "$STATE_DEFAULT" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\trede' "$STATE_DEFAULT" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tminiaplicativo gerenciador de redes' "$STATE_DEFAULT"; then
    echo "Entradas legadas do NetworkManager permaneceram visíveis na bandeja." >&2
    exit 1
fi
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\tprinter-applet\tarray' "$STATE_DEFAULT"
if grep -Fq $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\tnetwork' "$STATE_DEFAULT" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\trede' "$STATE_DEFAULT" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\tminiaplicativo gerenciador de redes' "$STATE_DEFAULT" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\twired network connection' "$STATE_DEFAULT"; then
    echo "Entradas legadas do NetworkManager permaneceram na lista oculta." >&2
    exit 1
fi
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/known-items\tnm-applet' "$STATE_DEFAULT"
grep -Fqx '1.0.45' "$HOME_DEFAULT/.local/state/brasil-linux/nm-applet-modern-only-1.0.45"
[[ ! -e "$HOME_DEFAULT/.local/state/brasil-linux/nm-applet-legacy-tray-cleanup-1.0.43" ]]
grep -Fqx $'thunar\t/last-view\tThunarDetailsView' "$STATE_DEFAULT"
grep -Fqx $'thunar\t/last-side-pane\tThunarShortcutsPane' "$STATE_DEFAULT"
grep -Fqx $'thunar\t/last-location-bar\tThunarLocationButtons' "$STATE_DEFAULT"
grep -Fqx $'thunar\t/last-details-view-visible-columns\tTHUNAR_COLUMN_NAME,THUNAR_COLUMN_SIZE,THUNAR_COLUMN_TYPE,THUNAR_COLUMN_DATE_MODIFIED' "$STATE_DEFAULT"
grep -Fqx $'thunar\t/last-show-hidden\tfalse' "$STATE_DEFAULT"
grep -Fqx $'thunar\t/last-statusbar-visible\ttrue' "$STATE_DEFAULT"
grep -Fqx $'thunar\t/misc-single-click\tfalse' "$STATE_DEFAULT"
grep -Fqx $'thunar\t/misc-confirm-move-to-trash\ttrue' "$STATE_DEFAULT"

# Custom wallpaper, icon layout, menu sizing and a hidden Home icon remain
# untouched. Missing secondary icon toggles may still receive safe defaults.
HOME_CUSTOM="$TMP/home-custom"
mkdir -p "$HOME_CUSTOM/.config/xfce4/panel" "$HOME_CUSTOM/.config/autostart"
cat >"$HOME_CUSTOM/.config/autostart/nm-applet.desktop" <<'DESKTOP'
[Desktop Entry]
Type=Application
Name=User Network Applet
Exec=/usr/bin/nm-applet --user-custom-option
DESKTOP
cat >"$HOME_CUSTOM/.config/autostart/nm-applet.desktop.bak" <<'DESKTOP'
[Desktop Entry]
Exec=/usr/bin/nm-applet
DESKTOP
cat >"$HOME_CUSTOM/.config/xfce4/panel/whiskermenu-1.rc" <<'RC'
menu-width=620
menu-height=600
recent-items-max=25
RC
CUSTOM_WALLPAPER="$HOME_CUSTOM/Pictures/personal.jpg"
STATE_CUSTOM="$TMP/xfconf-custom"
cat >"$STATE_CUSTOM" <<STATE
xfce4-panel	/plugins/plugin-2/show-labels	false
xsettings	/Net/ThemeName	BRASIL-Classico
xsettings	/Net/IconThemeName	Papirus
thunar	/last-view	ThunarIconView
xfce4-desktop	/backdrop/screen0/monitor0/image-path	$CUSTOM_WALLPAPER
xfce4-desktop	/backdrop/screen0/monitor0/last-image	$CUSTOM_WALLPAPER
xfce4-desktop	/backdrop/screen0/monitor0/last-single-image	$CUSTOM_WALLPAPER
xfce4-desktop	/backdrop/screen0/monitor0/workspace0/last-image	$CUSTOM_WALLPAPER
xfce4-desktop	/desktop-icons/style	1
xfce4-desktop	/desktop-icons/file-icons/show-home	false
xfce4-desktop	/desktop-icons/icon-size	64
xfce4-panel	/plugins/plugin-1	launcher
xfce4-panel	/plugins/plugin-1/items	custom-menu.desktop
xfce4-panel	/plugins/plugin-4	systray
xfce4-panel	/plugins/plugin-4/icon-size	20
xfce4-panel	/plugins/plugin-4/size-max	20
xfce4-panel	/plugins/plugin-4/symbolic-icons	true
xfce4-panel	/plugins/plugin-4/single-row	true
xfce4-panel	/plugins/plugin-4/square-icons	true
xfce4-panel	/plugins/plugin-4/known-legacy-items	blueman	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	printer-applet	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	rede	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	miniaplicativo gerenciador de redes	array
STATE
PATH="$STUBS:$PATH" HOME="$HOME_CUSTOM" \
    XDG_CONFIG_HOME="$HOME_CUSTOM/.config" XDG_STATE_HOME="$HOME_CUSTOM/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_CUSTOM" \
    BRASIL_TEST_PANEL_RESTART="$TMP/panel-custom-restarted" \
    BRASIL_TEST_XFDESKTOP_RELOAD="$TMP/desktop-custom-reloaded" \
    bash "$MIGRATOR"

grep -Fqx $'xfce4-panel\t/plugins/plugin-1\tlauncher' "$STATE_CUSTOM"
grep -Fqx $'xfce4-panel\t/plugins/plugin-1/items\tcustom-menu.desktop' "$STATE_CUSTOM"
grep -Fqx $'xsettings\t/Net/IconThemeName\tPapirus' "$STATE_CUSTOM"
grep -Fqx 'Exec=/usr/bin/nm-applet --indicator' "$HOME_CUSTOM/.config/autostart/nm-applet.desktop"
[[ ! -e "$HOME_CUSTOM/.config/autostart/nm-applet.desktop.bak" ]]
grep -Fqx '1.0.37' "$HOME_CUSTOM/.local/state/brasil-linux/xfce-status-tray-icons-1.0.37"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/icon-size\t20' "$STATE_CUSTOM"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/size-max\t20' "$STATE_CUSTOM"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/symbolic-icons\ttrue' "$STATE_CUSTOM"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tblueman\tarray' "$STATE_CUSTOM"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tprinter-applet\tarray' "$STATE_CUSTOM"
if grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\trede' "$STATE_CUSTOM" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tminiaplicativo gerenciador de redes' "$STATE_CUSTOM"; then
    echo "Perfil personalizado manteve entradas legadas do NetworkManager." >&2
    exit 1
fi
[[ -e "$HOME_CUSTOM/.local/state/brasil-linux/nm-applet-modern-only-1.0.45" ]]
grep -Fqx $'thunar\t/last-view\tThunarIconView' "$STATE_CUSTOM"
grep -Fqx $'thunar\t/last-location-bar\tThunarLocationButtons' "$STATE_CUSTOM"
grep -Fqx "xfce4-desktop	/backdrop/screen0/monitor0/image-path	$CUSTOM_WALLPAPER" "$STATE_CUSTOM"
grep -Fqx "xfce4-desktop	/backdrop/screen0/monitor0/workspace0/last-image	$CUSTOM_WALLPAPER" "$STATE_CUSTOM"
grep -Fqx $'xfce4-desktop\t/desktop-icons/style\t1' "$STATE_CUSTOM"
grep -Fqx $'xfce4-desktop\t/desktop-icons/file-icons/show-home\tfalse' "$STATE_CUSTOM"
grep -Fqx $'xfce4-desktop\t/desktop-icons/icon-size\t64' "$STATE_CUSTOM"
grep -Fqx 'menu-width=620' "$HOME_CUSTOM/.config/xfce4/panel/whiskermenu-1.rc"
grep -Fqx 'menu-height=600' "$HOME_CUSTOM/.config/xfce4/panel/whiskermenu-1.rc"
grep -Fqx 'recent-items-max=25' "$HOME_CUSTOM/.config/xfce4/panel/whiskermenu-1.rc"
[[ -e "$TMP/panel-custom-restarted" ]]

# An account that already completed the old desktop migration still receives
# the independent NetworkManager StatusNotifier override.
HOME_MIGRATED="$TMP/home-migrated"
mkdir -p "$HOME_MIGRATED/.config" "$HOME_MIGRATED/.local/state/brasil-linux"
printf '%s\n' '1.0.25' >"$HOME_MIGRATED/.local/state/brasil-linux/xfce-branding-1.0.25"
STATE_MIGRATED="$TMP/xfconf-migrated"
cat >"$STATE_MIGRATED" <<'STATE'
xfce4-panel	/plugins/plugin-4	systray
xfce4-panel	/plugins/plugin-4/icon-size	24
xfce4-panel	/plugins/plugin-4/known-legacy-items	network	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	networkmanager applet	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	rede	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	miniaplicativo gerenciador de redes	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	Wi-Fi network connection “Office” active: 75%	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	blueman	array
xfce4-panel	/plugins/plugin-4/hidden-legacy-items	network	array
xfce4-panel	/plugins/plugin-4/hidden-legacy-items	miniaplicativo gerenciador de redes	array
STATE
LC_ALL=pt_BR.UTF-8 PATH="$STUBS:$PATH" HOME="$HOME_MIGRATED" \
    XDG_CONFIG_HOME="$HOME_MIGRATED/.config" XDG_STATE_HOME="$HOME_MIGRATED/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_MIGRATED" \
    BRASIL_TEST_PANEL_RESTART="$TMP/panel-migrated-restarted" \
    bash "$MIGRATOR"
grep -Fqx '1.0.25' "$HOME_MIGRATED/.local/state/brasil-linux/xfce-branding-1.0.25"
grep -Fqx '1.0.45' "$HOME_MIGRATED/.local/state/brasil-linux/nm-applet-modern-only-1.0.45"
grep -Fqx 'Exec=/usr/bin/nm-applet --indicator' "$HOME_MIGRATED/.config/autostart/nm-applet.desktop"
grep -Fqx '1.0.37' "$HOME_MIGRATED/.local/state/brasil-linux/xfce-status-tray-icons-1.0.37"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/icon-size\t0' "$STATE_MIGRATED"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/size-max\t24' "$STATE_MIGRATED"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/symbolic-icons\tfalse' "$STATE_MIGRATED"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tblueman\tarray' "$STATE_MIGRATED"
if grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tnetwork' "$STATE_MIGRATED" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\trede' "$STATE_MIGRATED" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tminiaplicativo gerenciador de redes' "$STATE_MIGRATED" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\tnetwork' "$STATE_MIGRATED" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\trede' "$STATE_MIGRATED" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\tminiaplicativo gerenciador de redes' "$STATE_MIGRATED"; then
    echo "Perfil previamente migrado manteve entradas legacy do NetworkManager." >&2
    exit 1
fi
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tblueman\tarray' "$STATE_MIGRATED"
[[ -e "$HOME_MIGRATED/.local/state/brasil-linux/nm-applet-modern-only-1.0.45" ]]
[[ -e "$TMP/panel-migrated-restarted" ]]

# Even when Debian's system autostart has the legacy Exec, BRASIL enforces
# the modern per-user override and deletes every NetworkManager legacy tray label.
HOME_SYSTEM="$TMP/home-system"
mkdir -p "$HOME_SYSTEM/.config/autostart" "$HOME_SYSTEM/.local/state/brasil-linux"
printf '%s\n' '1.0.25' >"$HOME_SYSTEM/.local/state/brasil-linux/xfce-branding-1.0.25"
printf '%s\n' '1.0.36' >"$HOME_SYSTEM/.local/state/brasil-linux/nm-applet-status-notifier-1.0.36"
printf '%s\n' '1.0.43' >"$HOME_SYSTEM/.local/state/brasil-linux/nm-applet-legacy-tray-cleanup-1.0.43"
STATE_SYSTEM="$TMP/xfconf-system"
cat >"$STATE_SYSTEM" <<'STATE'
xfce4-panel	/plugins/plugin-4	systray
xfce4-panel	/plugins/plugin-4/known-legacy-items	rede	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	miniaplicativo gerenciador de redes	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	blueman	array
xfce4-panel	/plugins/plugin-4/hidden-legacy-items	network	array
xfce4-panel	/plugins/plugin-4/hidden-legacy-items	printer-applet	array
STATE
LC_ALL=pt_BR.UTF-8 PATH="$STUBS:$PATH" HOME="$HOME_SYSTEM" \
    XDG_CONFIG_HOME="$HOME_SYSTEM/.config" XDG_STATE_HOME="$HOME_SYSTEM/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_SYSTEM" \
    bash "$MIGRATOR"
grep -Fqx 'Exec=/usr/bin/nm-applet --indicator' "$HOME_SYSTEM/.config/autostart/nm-applet.desktop"
if grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\trede' "$STATE_SYSTEM" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tminiaplicativo gerenciador de redes' "$STATE_SYSTEM" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\tnetwork' "$STATE_SYSTEM"; then
    echo "Autostart Debian legacy não foi substituído completamente." >&2
    exit 1
fi
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tblueman\tarray' "$STATE_SYSTEM"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\tprinter-applet\tarray' "$STATE_SYSTEM"
[[ ! -e "$HOME_SYSTEM/.local/state/brasil-linux/nm-applet-legacy-tray-cleanup-1.0.43" ]]
[[ ! -e "$HOME_SYSTEM/.local/state/brasil-linux/nm-applet-status-notifier-1.0.36" ]]
[[ -e "$HOME_SYSTEM/.local/state/brasil-linux/nm-applet-modern-only-1.0.45" ]]

# An existing dark BRASIL profile migrates to prefer-dark if the modern
# color scheme is still untouched.
HOME_DARK="$TMP/home-dark"
mkdir -p "$HOME_DARK/.config"
STATE_DARK="$TMP/xfconf-dark"
printf '%s\t%s\t%s\n' xsettings /Net/ThemeName BRASIL-Classico-Escuro >"$STATE_DARK"
printf '%s\n' "'default'" >"$TMP/dark-color-scheme"
PATH="$STUBS:$PATH" HOME="$HOME_DARK" \
    XDG_CONFIG_HOME="$HOME_DARK/.config" XDG_STATE_HOME="$HOME_DARK/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_DARK" \
    BRASIL_TEST_GSETTINGS_SCHEME="$TMP/dark-color-scheme" \
    BRASIL_TEST_THEME_SELECTOR_LOG="$TMP/dark-theme-selector.log" \
    BRASIL_THEME_SELECTOR="$STUBS/brasil-theme-selector" \
    BRASIL_TEST_PANEL_RESTART="$TMP/dark-panel-restarted" \
    BRASIL_TEST_XFDESKTOP_RELOAD="$TMP/dark-desktop-reloaded" \
    bash "$MIGRATOR"
grep -Fqx -- "--theme dark" "$TMP/dark-theme-selector.log"
grep -Fqx $'xsettings\t/Net/IconThemeName\tBRASIL' "$STATE_DARK"
grep -Fqx '1.0.25' "$HOME_DARK/.local/state/brasil-linux/xfce-branding-1.0.25"

# An explicit modern color preference is independent of the current BRASIL
# theme and must not be overwritten.
HOME_EXPLICIT="$TMP/home-explicit"
mkdir -p "$HOME_EXPLICIT/.config"
STATE_EXPLICIT="$TMP/xfconf-explicit"
printf '%s\t%s\t%s\n' xsettings /Net/ThemeName BRASIL-Classico-Escuro >"$STATE_EXPLICIT"
printf '%s\n' "'prefer-light'" >"$TMP/explicit-color-scheme"
PATH="$STUBS:$PATH" HOME="$HOME_EXPLICIT" \
    XDG_CONFIG_HOME="$HOME_EXPLICIT/.config" XDG_STATE_HOME="$HOME_EXPLICIT/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_EXPLICIT" \
    BRASIL_TEST_GSETTINGS_SCHEME="$TMP/explicit-color-scheme" \
    BRASIL_TEST_THEME_SELECTOR_LOG="$TMP/explicit-theme-selector.log" \
    BRASIL_THEME_SELECTOR="$STUBS/brasil-theme-selector" \
    BRASIL_TEST_PANEL_RESTART="$TMP/explicit-panel-restarted" \
    BRASIL_TEST_XFDESKTOP_RELOAD="$TMP/explicit-desktop-reloaded" \
    bash "$MIGRATOR"
[[ ! -e "$TMP/explicit-theme-selector.log" ]]

# A non-BRASIL GTK theme is not changed by this one-time profile migration.
HOME_OTHER="$TMP/home-other"
mkdir -p "$HOME_OTHER/.config"
STATE_OTHER="$TMP/xfconf-other"
printf '%s\t%s\t%s\n' xsettings /Net/ThemeName Adwaita-dark >"$STATE_OTHER"
PATH="$STUBS:$PATH" HOME="$HOME_OTHER" \
    XDG_CONFIG_HOME="$HOME_OTHER/.config" XDG_STATE_HOME="$HOME_OTHER/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_OTHER" \
    BRASIL_TEST_GSETTINGS_SCHEME="$TMP/default-color-scheme" \
    BRASIL_TEST_THEME_SELECTOR_LOG="$TMP/other-theme-selector.log" \
    BRASIL_THEME_SELECTOR="$STUBS/brasil-theme-selector" \
    BRASIL_TEST_PANEL_RESTART="$TMP/other-panel-restarted" \
    BRASIL_TEST_XFDESKTOP_RELOAD="$TMP/other-desktop-reloaded" \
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

# First-login autostart may race xfce4-panel restoring its plugin tree.
# Simulate the systray plugin appearing only after the migration has started.
HOME_PANEL_RACE="$TMP/home-panel-race"
mkdir -p "$HOME_PANEL_RACE/.config"
STATE_PANEL_RACE="$TMP/xfconf-panel-race"
printf 'xfce4-panel\t/plugins/plugin-4\tsystray\nxfce4-panel\t/plugins/plugin-4/known-legacy-items\trede\tarray\nxfce4-panel\t/plugins/plugin-4/known-legacy-items\tblueman\tarray\n' >"$STATE_PANEL_RACE"
PATH="$STUBS:$PATH" HOME="$HOME_PANEL_RACE" \
    XDG_CONFIG_HOME="$HOME_PANEL_RACE/.config" XDG_STATE_HOME="$HOME_PANEL_RACE/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_PANEL_RACE" \
    BRASIL_TEST_XFCONF_LIST_DELAY_FILE="$TMP/panel-list-count" \
    BRASIL_TEST_XFCONF_LIST_DELAY=3 \
    BRASIL_TEST_XFCE_PANEL_RUNNING=1 BRASIL_XFCE_PANEL_WAIT_ATTEMPTS=20 \
    bash "$MIGRATOR"
if grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\trede' "$STATE_PANEL_RACE"; then
    echo "A migração perdeu a janela de inicialização do plugin systray." >&2
    exit 1
fi
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tblueman\tarray' "$STATE_PANEL_RACE"

echo "Migração BRASIL Clássico 1.0.25: troca o Whisker pelo menu próprio e preserva plugins personalizados."
\t'"$BRASIL_WALLPAPER" "$STATE_WALLPAPER"
done
grep -Fqx 
[[ -e "$TMP/wallpaper-desktop-reloaded" ]]

# An untouched 1.0.9 profile whose compatibility backdrop still points to
# Debian's default receives the BRASIL wallpaper and the classic desktop icons.
HOME_DEFAULT="$TMP/home-default"
mkdir -p "$HOME_DEFAULT/.config/xfce4/panel" "$HOME_DEFAULT/.config/gtk-3.0" "$HOME_DEFAULT/.config/gtk-4.0"
cat >"$HOME_DEFAULT/.config/gtk-3.0/settings.ini" <<'INI'
[Settings]
gtk-icon-theme-name=breeze
gtk-font-name=Sans 10
INI
cat >"$HOME_DEFAULT/.config/gtk-4.0/settings.ini" <<'INI'
[Settings]
gtk-icon-theme-name=breeze
INI
cat >"$HOME_DEFAULT/.config/xfce4/panel/whiskermenu-1.rc" <<'RC'
menu-width=640
menu-height=620
recent-items-max=10
RC
STATE_DEFAULT="$TMP/xfconf-default"
printf '%s\n' "'default'" >"$TMP/default-color-scheme"
cat >"$STATE_DEFAULT" <<STATE
xfce4-panel	/plugins/plugin-2/show-labels	true
xfce4-panel	/plugins/plugin-1	whiskermenu
xfce4-panel	/plugins/plugin-4	systray
xfce4-panel	/plugins/plugin-4/icon-size	24
xfce4-panel	/plugins/plugin-4/single-row	true
xfce4-panel	/plugins/plugin-4/square-icons	true
xfce4-panel	/plugins/plugin-4/known-legacy-items	network	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	networkmanager applet	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	rede	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	miniaplicativo gerenciador de redes	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	Wi-Fi network connection “Office” active: 75%	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	wired network connection “Ethernet” active: 100%	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	blueman	array
xfce4-panel	/plugins/plugin-4/hidden-legacy-items	printer-applet
xfce4-panel	/plugins/plugin-4/hidden-legacy-items	network	array
xfce4-panel	/plugins/plugin-4/hidden-legacy-items	miniaplicativo gerenciador de redes	array
xfce4-panel	/plugins/plugin-4/hidden-legacy-items	wired network connection “Ethernet” active: 100%	array
xfce4-panel	/plugins/plugin-4/known-items	nm-applet
xsettings	/Net/ThemeName	BRASIL-Classico
xsettings	/Net/IconThemeName	breeze
xfce4-desktop	/backdrop/screen0/monitor0/image-path	$DEBIAN_DEFAULT
xfce4-desktop	/backdrop/screen0/monitor0/last-image	$DEBIAN_DEFAULT
xfce4-desktop	/backdrop/screen0/monitor0/last-single-image	$DEBIAN_DEFAULT
xfce4-desktop	/backdrop/screen0/monitor0/workspace0/last-image	$BRASIL_WALLPAPER
xfce4-desktop	/backdrop/screen0/monitor0/workspace0/image-style	5
xfce4-desktop	/backdrop/screen0/monitor1/image-path	$DEBIAN_DEFAULT
xfce4-desktop	/backdrop/screen0/monitor1/last-image	$DEBIAN_DEFAULT
xfce4-desktop	/backdrop/screen0/monitor1/last-single-image	$DEBIAN_DEFAULT
STATE
NM_PROC_LEGACY="$TMP/proc-legacy"
mkdir -p "$NM_PROC_LEGACY/4242"
printf '%s\0' '/usr/bin/nm-applet' >"$NM_PROC_LEGACY/4242/cmdline"
LC_ALL=pt_BR.UTF-8 PATH="$STUBS:$PATH" HOME="$HOME_DEFAULT" \
    XDG_CONFIG_HOME="$HOME_DEFAULT/.config" XDG_STATE_HOME="$HOME_DEFAULT/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_DEFAULT" \
    BRASIL_TEST_GSETTINGS_SCHEME="$TMP/default-color-scheme" \
    BRASIL_TEST_THEME_SELECTOR_LOG="$TMP/theme-selector.log" \
    BRASIL_THEME_SELECTOR="$STUBS/brasil-theme-selector" \
    BRASIL_TEST_PANEL_RESTART="$TMP/panel-restarted" \
    BRASIL_TEST_XFDESKTOP_RELOAD="$TMP/desktop-reloaded" \
    BRASIL_TEST_XFCONF_TRACE_FILE="$TMP/xfconf-query.trace" \
    BRASIL_NM_PROC_ROOT="$NM_PROC_LEGACY" \
    BRASIL_TEST_NM_PROCESS_ACTION_LOG="$TMP/nm-applet-process.log" \
    bash -x "$MIGRATOR" 2>"$TMP/default-migration.trace"

grep -Fqx 'false' <(awk -F '\t' '$1=="xfce4-panel" && $2=="/plugins/plugin-2/show-labels" {print $3}' "$STATE_DEFAULT")
grep -Fqx $'xfce4-panel\t/plugins/plugin-1\tlauncher' "$STATE_DEFAULT"
grep -Fqx $'xfce4-panel\t/plugins/plugin-1/items\t/usr/share/applications/brasil-start-menu.desktop\tarray' "$STATE_DEFAULT"
grep -Fqx $'xsettings\t/Net/IconThemeName\tBRASIL' "$STATE_DEFAULT"
grep -Fqx 'gtk-icon-theme-name=BRASIL' "$HOME_DEFAULT/.config/gtk-3.0/settings.ini"
grep -Fqx 'gtk-icon-theme-name=BRASIL' "$HOME_DEFAULT/.config/gtk-4.0/settings.ini"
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
grep -Fqx 'menu-width=580' "$HOME_DEFAULT/.config/xfce4/panel/whiskermenu-1.rc"
grep -Fqx 'menu-height=520' "$HOME_DEFAULT/.config/xfce4/panel/whiskermenu-1.rc"
grep -Fqx 'recent-items-max=10' "$HOME_DEFAULT/.config/xfce4/panel/whiskermenu-1.rc"
[[ -e "$TMP/panel-restarted" && -e "$TMP/desktop-reloaded" ]]
grep -Fqx -- "--theme light" "$TMP/theme-selector.log"
grep -Fqx '1.0.25' "$HOME_DEFAULT/.local/state/brasil-linux/xfce-branding-1.0.25"
grep -Fqx '1.0.45' "$HOME_DEFAULT/.local/state/brasil-linux/nm-applet-modern-only-1.0.45"
grep -Fqx 'Exec=/usr/bin/nm-applet --indicator' "$HOME_DEFAULT/.config/autostart/nm-applet.desktop"
grep -Fqx 'stop 4242' "$TMP/nm-applet-process.log"
grep -Fqx 'start /usr/bin/nm-applet --indicator' "$TMP/nm-applet-process.log"
[[ ! -e "$NM_PROC_LEGACY/4242/cmdline" ]]

# A running modern AppIndicator instance is preserved while any legacy duplicate is stopped.
NM_PROC_BOTH="$TMP/proc-both"
mkdir -p "$NM_PROC_BOTH/4243" "$NM_PROC_BOTH/4244"
printf '%s\0' '/usr/bin/nm-applet' >"$NM_PROC_BOTH/4243/cmdline"
printf '%s\0%s\0' '/usr/bin/nm-applet' '--indicator' >"$NM_PROC_BOTH/4244/cmdline"
LC_ALL=pt_BR.UTF-8 PATH="$STUBS:$PATH" HOME="$HOME_DEFAULT" \
    XDG_CONFIG_HOME="$HOME_DEFAULT/.config" XDG_STATE_HOME="$HOME_DEFAULT/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_DEFAULT" \
    BRASIL_TEST_GSETTINGS_SCHEME="$TMP/default-color-scheme" \
    BRASIL_TEST_THEME_SELECTOR_LOG="$TMP/theme-selector.log" \
    BRASIL_THEME_SELECTOR="$STUBS/brasil-theme-selector" \
    BRASIL_TEST_PANEL_RESTART="$TMP/panel-restarted" \
    BRASIL_TEST_XFDESKTOP_RELOAD="$TMP/desktop-reloaded" \
    BRASIL_NM_PROC_ROOT="$NM_PROC_BOTH" \
    BRASIL_TEST_NM_PROCESS_ACTION_LOG="$TMP/nm-applet-process-both.log" \
    bash "$MIGRATOR"
grep -Fqx 'stop 4243' "$TMP/nm-applet-process-both.log"
if grep -Fq 'start /usr/bin/nm-applet --indicator' "$TMP/nm-applet-process-both.log"; then
    echo "A migração duplicou um indicador moderno que já estava ativo." >&2
    exit 1
fi
[[ -e "$NM_PROC_BOTH/4244/cmdline" ]]
grep -Fqx '1.0.37' "$HOME_DEFAULT/.local/state/brasil-linux/xfce-status-tray-icons-1.0.37"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/icon-size\t0' "$STATE_DEFAULT"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/size-max\t24' "$STATE_DEFAULT"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/symbolic-icons\tfalse' "$STATE_DEFAULT"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tblueman\tarray' "$STATE_DEFAULT"
if grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tnetwork' "$STATE_DEFAULT" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tnetworkmanager applet' "$STATE_DEFAULT" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tWi-Fi network connection' "$STATE_DEFAULT" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\twired network connection' "$STATE_DEFAULT" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\trede' "$STATE_DEFAULT" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tminiaplicativo gerenciador de redes' "$STATE_DEFAULT"; then
    echo "Entradas legadas do NetworkManager permaneceram visíveis na bandeja." >&2
    exit 1
fi
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\tprinter-applet\tarray' "$STATE_DEFAULT"
if grep -Fq $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\tnetwork' "$STATE_DEFAULT" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\trede' "$STATE_DEFAULT" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\tminiaplicativo gerenciador de redes' "$STATE_DEFAULT" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\twired network connection' "$STATE_DEFAULT"; then
    echo "Entradas legadas do NetworkManager permaneceram na lista oculta." >&2
    exit 1
fi
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/known-items\tnm-applet' "$STATE_DEFAULT"
grep -Fqx '1.0.45' "$HOME_DEFAULT/.local/state/brasil-linux/nm-applet-modern-only-1.0.45"
[[ ! -e "$HOME_DEFAULT/.local/state/brasil-linux/nm-applet-legacy-tray-cleanup-1.0.43" ]]
grep -Fqx $'thunar\t/last-view\tThunarDetailsView' "$STATE_DEFAULT"
grep -Fqx $'thunar\t/last-side-pane\tThunarShortcutsPane' "$STATE_DEFAULT"
grep -Fqx $'thunar\t/last-location-bar\tThunarLocationButtons' "$STATE_DEFAULT"
grep -Fqx $'thunar\t/last-details-view-visible-columns\tTHUNAR_COLUMN_NAME,THUNAR_COLUMN_SIZE,THUNAR_COLUMN_TYPE,THUNAR_COLUMN_DATE_MODIFIED' "$STATE_DEFAULT"
grep -Fqx $'thunar\t/last-show-hidden\tfalse' "$STATE_DEFAULT"
grep -Fqx $'thunar\t/last-statusbar-visible\ttrue' "$STATE_DEFAULT"
grep -Fqx $'thunar\t/misc-single-click\tfalse' "$STATE_DEFAULT"
grep -Fqx $'thunar\t/misc-confirm-move-to-trash\ttrue' "$STATE_DEFAULT"

# Custom wallpaper, icon layout, menu sizing and a hidden Home icon remain
# untouched. Missing secondary icon toggles may still receive safe defaults.
HOME_CUSTOM="$TMP/home-custom"
mkdir -p "$HOME_CUSTOM/.config/xfce4/panel" "$HOME_CUSTOM/.config/autostart"
cat >"$HOME_CUSTOM/.config/autostart/nm-applet.desktop" <<'DESKTOP'
[Desktop Entry]
Type=Application
Name=User Network Applet
Exec=/usr/bin/nm-applet --user-custom-option
DESKTOP
cat >"$HOME_CUSTOM/.config/autostart/nm-applet.desktop.bak" <<'DESKTOP'
[Desktop Entry]
Exec=/usr/bin/nm-applet
DESKTOP
cat >"$HOME_CUSTOM/.config/xfce4/panel/whiskermenu-1.rc" <<'RC'
menu-width=620
menu-height=600
recent-items-max=25
RC
CUSTOM_WALLPAPER="$HOME_CUSTOM/Pictures/personal.jpg"
STATE_CUSTOM="$TMP/xfconf-custom"
cat >"$STATE_CUSTOM" <<STATE
xfce4-panel	/plugins/plugin-2/show-labels	false
xsettings	/Net/ThemeName	BRASIL-Classico
xsettings	/Net/IconThemeName	Papirus
thunar	/last-view	ThunarIconView
xfce4-desktop	/backdrop/screen0/monitor0/image-path	$CUSTOM_WALLPAPER
xfce4-desktop	/backdrop/screen0/monitor0/last-image	$CUSTOM_WALLPAPER
xfce4-desktop	/backdrop/screen0/monitor0/last-single-image	$CUSTOM_WALLPAPER
xfce4-desktop	/backdrop/screen0/monitor0/workspace0/last-image	$CUSTOM_WALLPAPER
xfce4-desktop	/desktop-icons/style	1
xfce4-desktop	/desktop-icons/file-icons/show-home	false
xfce4-desktop	/desktop-icons/icon-size	64
xfce4-panel	/plugins/plugin-1	launcher
xfce4-panel	/plugins/plugin-1/items	custom-menu.desktop
xfce4-panel	/plugins/plugin-4	systray
xfce4-panel	/plugins/plugin-4/icon-size	20
xfce4-panel	/plugins/plugin-4/size-max	20
xfce4-panel	/plugins/plugin-4/symbolic-icons	true
xfce4-panel	/plugins/plugin-4/single-row	true
xfce4-panel	/plugins/plugin-4/square-icons	true
xfce4-panel	/plugins/plugin-4/known-legacy-items	blueman	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	printer-applet	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	rede	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	miniaplicativo gerenciador de redes	array
STATE
PATH="$STUBS:$PATH" HOME="$HOME_CUSTOM" \
    XDG_CONFIG_HOME="$HOME_CUSTOM/.config" XDG_STATE_HOME="$HOME_CUSTOM/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_CUSTOM" \
    BRASIL_TEST_PANEL_RESTART="$TMP/panel-custom-restarted" \
    BRASIL_TEST_XFDESKTOP_RELOAD="$TMP/desktop-custom-reloaded" \
    bash "$MIGRATOR"

grep -Fqx $'xfce4-panel\t/plugins/plugin-1\tlauncher' "$STATE_CUSTOM"
grep -Fqx $'xfce4-panel\t/plugins/plugin-1/items\tcustom-menu.desktop' "$STATE_CUSTOM"
grep -Fqx $'xsettings\t/Net/IconThemeName\tPapirus' "$STATE_CUSTOM"
grep -Fqx 'Exec=/usr/bin/nm-applet --indicator' "$HOME_CUSTOM/.config/autostart/nm-applet.desktop"
[[ ! -e "$HOME_CUSTOM/.config/autostart/nm-applet.desktop.bak" ]]
grep -Fqx '1.0.37' "$HOME_CUSTOM/.local/state/brasil-linux/xfce-status-tray-icons-1.0.37"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/icon-size\t20' "$STATE_CUSTOM"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/size-max\t20' "$STATE_CUSTOM"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/symbolic-icons\ttrue' "$STATE_CUSTOM"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tblueman\tarray' "$STATE_CUSTOM"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tprinter-applet\tarray' "$STATE_CUSTOM"
if grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\trede' "$STATE_CUSTOM" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tminiaplicativo gerenciador de redes' "$STATE_CUSTOM"; then
    echo "Perfil personalizado manteve entradas legadas do NetworkManager." >&2
    exit 1
fi
[[ -e "$HOME_CUSTOM/.local/state/brasil-linux/nm-applet-modern-only-1.0.45" ]]
grep -Fqx $'thunar\t/last-view\tThunarIconView' "$STATE_CUSTOM"
grep -Fqx $'thunar\t/last-location-bar\tThunarLocationButtons' "$STATE_CUSTOM"
grep -Fqx "xfce4-desktop	/backdrop/screen0/monitor0/image-path	$CUSTOM_WALLPAPER" "$STATE_CUSTOM"
grep -Fqx "xfce4-desktop	/backdrop/screen0/monitor0/workspace0/last-image	$CUSTOM_WALLPAPER" "$STATE_CUSTOM"
grep -Fqx $'xfce4-desktop\t/desktop-icons/style\t1' "$STATE_CUSTOM"
grep -Fqx $'xfce4-desktop\t/desktop-icons/file-icons/show-home\tfalse' "$STATE_CUSTOM"
grep -Fqx $'xfce4-desktop\t/desktop-icons/icon-size\t64' "$STATE_CUSTOM"
grep -Fqx 'menu-width=620' "$HOME_CUSTOM/.config/xfce4/panel/whiskermenu-1.rc"
grep -Fqx 'menu-height=600' "$HOME_CUSTOM/.config/xfce4/panel/whiskermenu-1.rc"
grep -Fqx 'recent-items-max=25' "$HOME_CUSTOM/.config/xfce4/panel/whiskermenu-1.rc"
[[ -e "$TMP/panel-custom-restarted" ]]

# An account that already completed the old desktop migration still receives
# the independent NetworkManager StatusNotifier override.
HOME_MIGRATED="$TMP/home-migrated"
mkdir -p "$HOME_MIGRATED/.config" "$HOME_MIGRATED/.local/state/brasil-linux"
printf '%s\n' '1.0.25' >"$HOME_MIGRATED/.local/state/brasil-linux/xfce-branding-1.0.25"
STATE_MIGRATED="$TMP/xfconf-migrated"
cat >"$STATE_MIGRATED" <<'STATE'
xfce4-panel	/plugins/plugin-4	systray
xfce4-panel	/plugins/plugin-4/icon-size	24
xfce4-panel	/plugins/plugin-4/known-legacy-items	network	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	networkmanager applet	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	rede	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	miniaplicativo gerenciador de redes	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	Wi-Fi network connection “Office” active: 75%	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	blueman	array
xfce4-panel	/plugins/plugin-4/hidden-legacy-items	network	array
xfce4-panel	/plugins/plugin-4/hidden-legacy-items	miniaplicativo gerenciador de redes	array
STATE
LC_ALL=pt_BR.UTF-8 PATH="$STUBS:$PATH" HOME="$HOME_MIGRATED" \
    XDG_CONFIG_HOME="$HOME_MIGRATED/.config" XDG_STATE_HOME="$HOME_MIGRATED/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_MIGRATED" \
    BRASIL_TEST_PANEL_RESTART="$TMP/panel-migrated-restarted" \
    bash "$MIGRATOR"
grep -Fqx '1.0.25' "$HOME_MIGRATED/.local/state/brasil-linux/xfce-branding-1.0.25"
grep -Fqx '1.0.45' "$HOME_MIGRATED/.local/state/brasil-linux/nm-applet-modern-only-1.0.45"
grep -Fqx 'Exec=/usr/bin/nm-applet --indicator' "$HOME_MIGRATED/.config/autostart/nm-applet.desktop"
grep -Fqx '1.0.37' "$HOME_MIGRATED/.local/state/brasil-linux/xfce-status-tray-icons-1.0.37"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/icon-size\t0' "$STATE_MIGRATED"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/size-max\t24' "$STATE_MIGRATED"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/symbolic-icons\tfalse' "$STATE_MIGRATED"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tblueman\tarray' "$STATE_MIGRATED"
if grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tnetwork' "$STATE_MIGRATED" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\trede' "$STATE_MIGRATED" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tminiaplicativo gerenciador de redes' "$STATE_MIGRATED" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\tnetwork' "$STATE_MIGRATED" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\trede' "$STATE_MIGRATED" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\tminiaplicativo gerenciador de redes' "$STATE_MIGRATED"; then
    echo "Perfil previamente migrado manteve entradas legacy do NetworkManager." >&2
    exit 1
fi
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tblueman\tarray' "$STATE_MIGRATED"
[[ -e "$HOME_MIGRATED/.local/state/brasil-linux/nm-applet-modern-only-1.0.45" ]]
[[ -e "$TMP/panel-migrated-restarted" ]]

# Even when Debian's system autostart has the legacy Exec, BRASIL enforces
# the modern per-user override and deletes every NetworkManager legacy tray label.
HOME_SYSTEM="$TMP/home-system"
mkdir -p "$HOME_SYSTEM/.config/autostart" "$HOME_SYSTEM/.local/state/brasil-linux"
printf '%s\n' '1.0.25' >"$HOME_SYSTEM/.local/state/brasil-linux/xfce-branding-1.0.25"
printf '%s\n' '1.0.36' >"$HOME_SYSTEM/.local/state/brasil-linux/nm-applet-status-notifier-1.0.36"
printf '%s\n' '1.0.43' >"$HOME_SYSTEM/.local/state/brasil-linux/nm-applet-legacy-tray-cleanup-1.0.43"
STATE_SYSTEM="$TMP/xfconf-system"
cat >"$STATE_SYSTEM" <<'STATE'
xfce4-panel	/plugins/plugin-4	systray
xfce4-panel	/plugins/plugin-4/known-legacy-items	rede	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	miniaplicativo gerenciador de redes	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	blueman	array
xfce4-panel	/plugins/plugin-4/hidden-legacy-items	network	array
xfce4-panel	/plugins/plugin-4/hidden-legacy-items	printer-applet	array
STATE
LC_ALL=pt_BR.UTF-8 PATH="$STUBS:$PATH" HOME="$HOME_SYSTEM" \
    XDG_CONFIG_HOME="$HOME_SYSTEM/.config" XDG_STATE_HOME="$HOME_SYSTEM/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_SYSTEM" \
    bash "$MIGRATOR"
grep -Fqx 'Exec=/usr/bin/nm-applet --indicator' "$HOME_SYSTEM/.config/autostart/nm-applet.desktop"
if grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\trede' "$STATE_SYSTEM" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tminiaplicativo gerenciador de redes' "$STATE_SYSTEM" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\tnetwork' "$STATE_SYSTEM"; then
    echo "Autostart Debian legacy não foi substituído completamente." >&2
    exit 1
fi
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tblueman\tarray' "$STATE_SYSTEM"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\tprinter-applet\tarray' "$STATE_SYSTEM"
[[ ! -e "$HOME_SYSTEM/.local/state/brasil-linux/nm-applet-legacy-tray-cleanup-1.0.43" ]]
[[ ! -e "$HOME_SYSTEM/.local/state/brasil-linux/nm-applet-status-notifier-1.0.36" ]]
[[ -e "$HOME_SYSTEM/.local/state/brasil-linux/nm-applet-modern-only-1.0.45" ]]

# An existing dark BRASIL profile migrates to prefer-dark if the modern
# color scheme is still untouched.
HOME_DARK="$TMP/home-dark"
mkdir -p "$HOME_DARK/.config"
STATE_DARK="$TMP/xfconf-dark"
printf '%s\t%s\t%s\n' xsettings /Net/ThemeName BRASIL-Classico-Escuro >"$STATE_DARK"
printf '%s\n' "'default'" >"$TMP/dark-color-scheme"
PATH="$STUBS:$PATH" HOME="$HOME_DARK" \
    XDG_CONFIG_HOME="$HOME_DARK/.config" XDG_STATE_HOME="$HOME_DARK/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_DARK" \
    BRASIL_TEST_GSETTINGS_SCHEME="$TMP/dark-color-scheme" \
    BRASIL_TEST_THEME_SELECTOR_LOG="$TMP/dark-theme-selector.log" \
    BRASIL_THEME_SELECTOR="$STUBS/brasil-theme-selector" \
    BRASIL_TEST_PANEL_RESTART="$TMP/dark-panel-restarted" \
    BRASIL_TEST_XFDESKTOP_RELOAD="$TMP/dark-desktop-reloaded" \
    bash "$MIGRATOR"
grep -Fqx -- "--theme dark" "$TMP/dark-theme-selector.log"
grep -Fqx $'xsettings\t/Net/IconThemeName\tBRASIL' "$STATE_DARK"
grep -Fqx '1.0.25' "$HOME_DARK/.local/state/brasil-linux/xfce-branding-1.0.25"

# An explicit modern color preference is independent of the current BRASIL
# theme and must not be overwritten.
HOME_EXPLICIT="$TMP/home-explicit"
mkdir -p "$HOME_EXPLICIT/.config"
STATE_EXPLICIT="$TMP/xfconf-explicit"
printf '%s\t%s\t%s\n' xsettings /Net/ThemeName BRASIL-Classico-Escuro >"$STATE_EXPLICIT"
printf '%s\n' "'prefer-light'" >"$TMP/explicit-color-scheme"
PATH="$STUBS:$PATH" HOME="$HOME_EXPLICIT" \
    XDG_CONFIG_HOME="$HOME_EXPLICIT/.config" XDG_STATE_HOME="$HOME_EXPLICIT/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_EXPLICIT" \
    BRASIL_TEST_GSETTINGS_SCHEME="$TMP/explicit-color-scheme" \
    BRASIL_TEST_THEME_SELECTOR_LOG="$TMP/explicit-theme-selector.log" \
    BRASIL_THEME_SELECTOR="$STUBS/brasil-theme-selector" \
    BRASIL_TEST_PANEL_RESTART="$TMP/explicit-panel-restarted" \
    BRASIL_TEST_XFDESKTOP_RELOAD="$TMP/explicit-desktop-reloaded" \
    bash "$MIGRATOR"
[[ ! -e "$TMP/explicit-theme-selector.log" ]]

# A non-BRASIL GTK theme is not changed by this one-time profile migration.
HOME_OTHER="$TMP/home-other"
mkdir -p "$HOME_OTHER/.config"
STATE_OTHER="$TMP/xfconf-other"
printf '%s\t%s\t%s\n' xsettings /Net/ThemeName Adwaita-dark >"$STATE_OTHER"
PATH="$STUBS:$PATH" HOME="$HOME_OTHER" \
    XDG_CONFIG_HOME="$HOME_OTHER/.config" XDG_STATE_HOME="$HOME_OTHER/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_OTHER" \
    BRASIL_TEST_GSETTINGS_SCHEME="$TMP/default-color-scheme" \
    BRASIL_TEST_THEME_SELECTOR_LOG="$TMP/other-theme-selector.log" \
    BRASIL_THEME_SELECTOR="$STUBS/brasil-theme-selector" \
    BRASIL_TEST_PANEL_RESTART="$TMP/other-panel-restarted" \
    BRASIL_TEST_XFDESKTOP_RELOAD="$TMP/other-desktop-reloaded" \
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

# First-login autostart may race xfce4-panel restoring its plugin tree.
# Simulate the systray plugin appearing only after the migration has started.
HOME_PANEL_RACE="$TMP/home-panel-race"
mkdir -p "$HOME_PANEL_RACE/.config"
STATE_PANEL_RACE="$TMP/xfconf-panel-race"
printf 'xfce4-panel\t/plugins/plugin-4\tsystray\nxfce4-panel\t/plugins/plugin-4/known-legacy-items\trede\tarray\nxfce4-panel\t/plugins/plugin-4/known-legacy-items\tblueman\tarray\n' >"$STATE_PANEL_RACE"
PATH="$STUBS:$PATH" HOME="$HOME_PANEL_RACE" \
    XDG_CONFIG_HOME="$HOME_PANEL_RACE/.config" XDG_STATE_HOME="$HOME_PANEL_RACE/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_PANEL_RACE" \
    BRASIL_TEST_XFCONF_LIST_DELAY_FILE="$TMP/panel-list-count" \
    BRASIL_TEST_XFCONF_LIST_DELAY=3 \
    BRASIL_TEST_XFCE_PANEL_RUNNING=1 BRASIL_XFCE_PANEL_WAIT_ATTEMPTS=20 \
    bash "$MIGRATOR"
if grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\trede' "$STATE_PANEL_RACE"; then
    echo "A migração perdeu a janela de inicialização do plugin systray." >&2
    exit 1
fi
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tblueman\tarray' "$STATE_PANEL_RACE"

echo "Migração BRASIL Clássico 1.0.25: troca o Whisker pelo menu próprio e preserva plugins personalizados."
xfce4-desktop\t/backdrop/screen0/monitoreDP/image-style\t5' "$STATE_WALLPAPER"
grep -Fqx 
[[ -e "$TMP/wallpaper-desktop-reloaded" ]]

# An untouched 1.0.9 profile whose compatibility backdrop still points to
# Debian's default receives the BRASIL wallpaper and the classic desktop icons.
HOME_DEFAULT="$TMP/home-default"
mkdir -p "$HOME_DEFAULT/.config/xfce4/panel" "$HOME_DEFAULT/.config/gtk-3.0" "$HOME_DEFAULT/.config/gtk-4.0"
cat >"$HOME_DEFAULT/.config/gtk-3.0/settings.ini" <<'INI'
[Settings]
gtk-icon-theme-name=breeze
gtk-font-name=Sans 10
INI
cat >"$HOME_DEFAULT/.config/gtk-4.0/settings.ini" <<'INI'
[Settings]
gtk-icon-theme-name=breeze
INI
cat >"$HOME_DEFAULT/.config/xfce4/panel/whiskermenu-1.rc" <<'RC'
menu-width=640
menu-height=620
recent-items-max=10
RC
STATE_DEFAULT="$TMP/xfconf-default"
printf '%s\n' "'default'" >"$TMP/default-color-scheme"
cat >"$STATE_DEFAULT" <<STATE
xfce4-panel	/plugins/plugin-2/show-labels	true
xfce4-panel	/plugins/plugin-1	whiskermenu
xfce4-panel	/plugins/plugin-4	systray
xfce4-panel	/plugins/plugin-4/icon-size	24
xfce4-panel	/plugins/plugin-4/single-row	true
xfce4-panel	/plugins/plugin-4/square-icons	true
xfce4-panel	/plugins/plugin-4/known-legacy-items	network	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	networkmanager applet	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	rede	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	miniaplicativo gerenciador de redes	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	Wi-Fi network connection “Office” active: 75%	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	wired network connection “Ethernet” active: 100%	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	blueman	array
xfce4-panel	/plugins/plugin-4/hidden-legacy-items	printer-applet
xfce4-panel	/plugins/plugin-4/hidden-legacy-items	network	array
xfce4-panel	/plugins/plugin-4/hidden-legacy-items	miniaplicativo gerenciador de redes	array
xfce4-panel	/plugins/plugin-4/hidden-legacy-items	wired network connection “Ethernet” active: 100%	array
xfce4-panel	/plugins/plugin-4/known-items	nm-applet
xsettings	/Net/ThemeName	BRASIL-Classico
xsettings	/Net/IconThemeName	breeze
xfce4-desktop	/backdrop/screen0/monitor0/image-path	$DEBIAN_DEFAULT
xfce4-desktop	/backdrop/screen0/monitor0/last-image	$DEBIAN_DEFAULT
xfce4-desktop	/backdrop/screen0/monitor0/last-single-image	$DEBIAN_DEFAULT
xfce4-desktop	/backdrop/screen0/monitor0/workspace0/last-image	$BRASIL_WALLPAPER
xfce4-desktop	/backdrop/screen0/monitor0/workspace0/image-style	5
xfce4-desktop	/backdrop/screen0/monitor1/image-path	$DEBIAN_DEFAULT
xfce4-desktop	/backdrop/screen0/monitor1/last-image	$DEBIAN_DEFAULT
xfce4-desktop	/backdrop/screen0/monitor1/last-single-image	$DEBIAN_DEFAULT
STATE
NM_PROC_LEGACY="$TMP/proc-legacy"
mkdir -p "$NM_PROC_LEGACY/4242"
printf '%s\0' '/usr/bin/nm-applet' >"$NM_PROC_LEGACY/4242/cmdline"
LC_ALL=pt_BR.UTF-8 PATH="$STUBS:$PATH" HOME="$HOME_DEFAULT" \
    XDG_CONFIG_HOME="$HOME_DEFAULT/.config" XDG_STATE_HOME="$HOME_DEFAULT/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_DEFAULT" \
    BRASIL_TEST_GSETTINGS_SCHEME="$TMP/default-color-scheme" \
    BRASIL_TEST_THEME_SELECTOR_LOG="$TMP/theme-selector.log" \
    BRASIL_THEME_SELECTOR="$STUBS/brasil-theme-selector" \
    BRASIL_TEST_PANEL_RESTART="$TMP/panel-restarted" \
    BRASIL_TEST_XFDESKTOP_RELOAD="$TMP/desktop-reloaded" \
    BRASIL_TEST_XFCONF_TRACE_FILE="$TMP/xfconf-query.trace" \
    BRASIL_NM_PROC_ROOT="$NM_PROC_LEGACY" \
    BRASIL_TEST_NM_PROCESS_ACTION_LOG="$TMP/nm-applet-process.log" \
    bash -x "$MIGRATOR" 2>"$TMP/default-migration.trace"

grep -Fqx 'false' <(awk -F '\t' '$1=="xfce4-panel" && $2=="/plugins/plugin-2/show-labels" {print $3}' "$STATE_DEFAULT")
grep -Fqx $'xfce4-panel\t/plugins/plugin-1\tlauncher' "$STATE_DEFAULT"
grep -Fqx $'xfce4-panel\t/plugins/plugin-1/items\t/usr/share/applications/brasil-start-menu.desktop\tarray' "$STATE_DEFAULT"
grep -Fqx $'xsettings\t/Net/IconThemeName\tBRASIL' "$STATE_DEFAULT"
grep -Fqx 'gtk-icon-theme-name=BRASIL' "$HOME_DEFAULT/.config/gtk-3.0/settings.ini"
grep -Fqx 'gtk-icon-theme-name=BRASIL' "$HOME_DEFAULT/.config/gtk-4.0/settings.ini"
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
grep -Fqx 'menu-width=580' "$HOME_DEFAULT/.config/xfce4/panel/whiskermenu-1.rc"
grep -Fqx 'menu-height=520' "$HOME_DEFAULT/.config/xfce4/panel/whiskermenu-1.rc"
grep -Fqx 'recent-items-max=10' "$HOME_DEFAULT/.config/xfce4/panel/whiskermenu-1.rc"
[[ -e "$TMP/panel-restarted" && -e "$TMP/desktop-reloaded" ]]
grep -Fqx -- "--theme light" "$TMP/theme-selector.log"
grep -Fqx '1.0.25' "$HOME_DEFAULT/.local/state/brasil-linux/xfce-branding-1.0.25"
grep -Fqx '1.0.45' "$HOME_DEFAULT/.local/state/brasil-linux/nm-applet-modern-only-1.0.45"
grep -Fqx 'Exec=/usr/bin/nm-applet --indicator' "$HOME_DEFAULT/.config/autostart/nm-applet.desktop"
grep -Fqx 'stop 4242' "$TMP/nm-applet-process.log"
grep -Fqx 'start /usr/bin/nm-applet --indicator' "$TMP/nm-applet-process.log"
[[ ! -e "$NM_PROC_LEGACY/4242/cmdline" ]]

# A running modern AppIndicator instance is preserved while any legacy duplicate is stopped.
NM_PROC_BOTH="$TMP/proc-both"
mkdir -p "$NM_PROC_BOTH/4243" "$NM_PROC_BOTH/4244"
printf '%s\0' '/usr/bin/nm-applet' >"$NM_PROC_BOTH/4243/cmdline"
printf '%s\0%s\0' '/usr/bin/nm-applet' '--indicator' >"$NM_PROC_BOTH/4244/cmdline"
LC_ALL=pt_BR.UTF-8 PATH="$STUBS:$PATH" HOME="$HOME_DEFAULT" \
    XDG_CONFIG_HOME="$HOME_DEFAULT/.config" XDG_STATE_HOME="$HOME_DEFAULT/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_DEFAULT" \
    BRASIL_TEST_GSETTINGS_SCHEME="$TMP/default-color-scheme" \
    BRASIL_TEST_THEME_SELECTOR_LOG="$TMP/theme-selector.log" \
    BRASIL_THEME_SELECTOR="$STUBS/brasil-theme-selector" \
    BRASIL_TEST_PANEL_RESTART="$TMP/panel-restarted" \
    BRASIL_TEST_XFDESKTOP_RELOAD="$TMP/desktop-reloaded" \
    BRASIL_NM_PROC_ROOT="$NM_PROC_BOTH" \
    BRASIL_TEST_NM_PROCESS_ACTION_LOG="$TMP/nm-applet-process-both.log" \
    bash "$MIGRATOR"
grep -Fqx 'stop 4243' "$TMP/nm-applet-process-both.log"
if grep -Fq 'start /usr/bin/nm-applet --indicator' "$TMP/nm-applet-process-both.log"; then
    echo "A migração duplicou um indicador moderno que já estava ativo." >&2
    exit 1
fi
[[ -e "$NM_PROC_BOTH/4244/cmdline" ]]
grep -Fqx '1.0.37' "$HOME_DEFAULT/.local/state/brasil-linux/xfce-status-tray-icons-1.0.37"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/icon-size\t0' "$STATE_DEFAULT"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/size-max\t24' "$STATE_DEFAULT"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/symbolic-icons\tfalse' "$STATE_DEFAULT"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tblueman\tarray' "$STATE_DEFAULT"
if grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tnetwork' "$STATE_DEFAULT" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tnetworkmanager applet' "$STATE_DEFAULT" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tWi-Fi network connection' "$STATE_DEFAULT" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\twired network connection' "$STATE_DEFAULT" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\trede' "$STATE_DEFAULT" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tminiaplicativo gerenciador de redes' "$STATE_DEFAULT"; then
    echo "Entradas legadas do NetworkManager permaneceram visíveis na bandeja." >&2
    exit 1
fi
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\tprinter-applet\tarray' "$STATE_DEFAULT"
if grep -Fq $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\tnetwork' "$STATE_DEFAULT" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\trede' "$STATE_DEFAULT" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\tminiaplicativo gerenciador de redes' "$STATE_DEFAULT" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\twired network connection' "$STATE_DEFAULT"; then
    echo "Entradas legadas do NetworkManager permaneceram na lista oculta." >&2
    exit 1
fi
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/known-items\tnm-applet' "$STATE_DEFAULT"
grep -Fqx '1.0.45' "$HOME_DEFAULT/.local/state/brasil-linux/nm-applet-modern-only-1.0.45"
[[ ! -e "$HOME_DEFAULT/.local/state/brasil-linux/nm-applet-legacy-tray-cleanup-1.0.43" ]]
grep -Fqx $'thunar\t/last-view\tThunarDetailsView' "$STATE_DEFAULT"
grep -Fqx $'thunar\t/last-side-pane\tThunarShortcutsPane' "$STATE_DEFAULT"
grep -Fqx $'thunar\t/last-location-bar\tThunarLocationButtons' "$STATE_DEFAULT"
grep -Fqx $'thunar\t/last-details-view-visible-columns\tTHUNAR_COLUMN_NAME,THUNAR_COLUMN_SIZE,THUNAR_COLUMN_TYPE,THUNAR_COLUMN_DATE_MODIFIED' "$STATE_DEFAULT"
grep -Fqx $'thunar\t/last-show-hidden\tfalse' "$STATE_DEFAULT"
grep -Fqx $'thunar\t/last-statusbar-visible\ttrue' "$STATE_DEFAULT"
grep -Fqx $'thunar\t/misc-single-click\tfalse' "$STATE_DEFAULT"
grep -Fqx $'thunar\t/misc-confirm-move-to-trash\ttrue' "$STATE_DEFAULT"

# Custom wallpaper, icon layout, menu sizing and a hidden Home icon remain
# untouched. Missing secondary icon toggles may still receive safe defaults.
HOME_CUSTOM="$TMP/home-custom"
mkdir -p "$HOME_CUSTOM/.config/xfce4/panel" "$HOME_CUSTOM/.config/autostart"
cat >"$HOME_CUSTOM/.config/autostart/nm-applet.desktop" <<'DESKTOP'
[Desktop Entry]
Type=Application
Name=User Network Applet
Exec=/usr/bin/nm-applet --user-custom-option
DESKTOP
cat >"$HOME_CUSTOM/.config/autostart/nm-applet.desktop.bak" <<'DESKTOP'
[Desktop Entry]
Exec=/usr/bin/nm-applet
DESKTOP
cat >"$HOME_CUSTOM/.config/xfce4/panel/whiskermenu-1.rc" <<'RC'
menu-width=620
menu-height=600
recent-items-max=25
RC
CUSTOM_WALLPAPER="$HOME_CUSTOM/Pictures/personal.jpg"
STATE_CUSTOM="$TMP/xfconf-custom"
cat >"$STATE_CUSTOM" <<STATE
xfce4-panel	/plugins/plugin-2/show-labels	false
xsettings	/Net/ThemeName	BRASIL-Classico
xsettings	/Net/IconThemeName	Papirus
thunar	/last-view	ThunarIconView
xfce4-desktop	/backdrop/screen0/monitor0/image-path	$CUSTOM_WALLPAPER
xfce4-desktop	/backdrop/screen0/monitor0/last-image	$CUSTOM_WALLPAPER
xfce4-desktop	/backdrop/screen0/monitor0/last-single-image	$CUSTOM_WALLPAPER
xfce4-desktop	/backdrop/screen0/monitor0/workspace0/last-image	$CUSTOM_WALLPAPER
xfce4-desktop	/desktop-icons/style	1
xfce4-desktop	/desktop-icons/file-icons/show-home	false
xfce4-desktop	/desktop-icons/icon-size	64
xfce4-panel	/plugins/plugin-1	launcher
xfce4-panel	/plugins/plugin-1/items	custom-menu.desktop
xfce4-panel	/plugins/plugin-4	systray
xfce4-panel	/plugins/plugin-4/icon-size	20
xfce4-panel	/plugins/plugin-4/size-max	20
xfce4-panel	/plugins/plugin-4/symbolic-icons	true
xfce4-panel	/plugins/plugin-4/single-row	true
xfce4-panel	/plugins/plugin-4/square-icons	true
xfce4-panel	/plugins/plugin-4/known-legacy-items	blueman	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	printer-applet	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	rede	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	miniaplicativo gerenciador de redes	array
STATE
PATH="$STUBS:$PATH" HOME="$HOME_CUSTOM" \
    XDG_CONFIG_HOME="$HOME_CUSTOM/.config" XDG_STATE_HOME="$HOME_CUSTOM/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_CUSTOM" \
    BRASIL_TEST_PANEL_RESTART="$TMP/panel-custom-restarted" \
    BRASIL_TEST_XFDESKTOP_RELOAD="$TMP/desktop-custom-reloaded" \
    bash "$MIGRATOR"

grep -Fqx $'xfce4-panel\t/plugins/plugin-1\tlauncher' "$STATE_CUSTOM"
grep -Fqx $'xfce4-panel\t/plugins/plugin-1/items\tcustom-menu.desktop' "$STATE_CUSTOM"
grep -Fqx $'xsettings\t/Net/IconThemeName\tPapirus' "$STATE_CUSTOM"
grep -Fqx 'Exec=/usr/bin/nm-applet --indicator' "$HOME_CUSTOM/.config/autostart/nm-applet.desktop"
[[ ! -e "$HOME_CUSTOM/.config/autostart/nm-applet.desktop.bak" ]]
grep -Fqx '1.0.37' "$HOME_CUSTOM/.local/state/brasil-linux/xfce-status-tray-icons-1.0.37"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/icon-size\t20' "$STATE_CUSTOM"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/size-max\t20' "$STATE_CUSTOM"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/symbolic-icons\ttrue' "$STATE_CUSTOM"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tblueman\tarray' "$STATE_CUSTOM"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tprinter-applet\tarray' "$STATE_CUSTOM"
if grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\trede' "$STATE_CUSTOM" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tminiaplicativo gerenciador de redes' "$STATE_CUSTOM"; then
    echo "Perfil personalizado manteve entradas legadas do NetworkManager." >&2
    exit 1
fi
[[ -e "$HOME_CUSTOM/.local/state/brasil-linux/nm-applet-modern-only-1.0.45" ]]
grep -Fqx $'thunar\t/last-view\tThunarIconView' "$STATE_CUSTOM"
grep -Fqx $'thunar\t/last-location-bar\tThunarLocationButtons' "$STATE_CUSTOM"
grep -Fqx "xfce4-desktop	/backdrop/screen0/monitor0/image-path	$CUSTOM_WALLPAPER" "$STATE_CUSTOM"
grep -Fqx "xfce4-desktop	/backdrop/screen0/monitor0/workspace0/last-image	$CUSTOM_WALLPAPER" "$STATE_CUSTOM"
grep -Fqx $'xfce4-desktop\t/desktop-icons/style\t1' "$STATE_CUSTOM"
grep -Fqx $'xfce4-desktop\t/desktop-icons/file-icons/show-home\tfalse' "$STATE_CUSTOM"
grep -Fqx $'xfce4-desktop\t/desktop-icons/icon-size\t64' "$STATE_CUSTOM"
grep -Fqx 'menu-width=620' "$HOME_CUSTOM/.config/xfce4/panel/whiskermenu-1.rc"
grep -Fqx 'menu-height=600' "$HOME_CUSTOM/.config/xfce4/panel/whiskermenu-1.rc"
grep -Fqx 'recent-items-max=25' "$HOME_CUSTOM/.config/xfce4/panel/whiskermenu-1.rc"
[[ -e "$TMP/panel-custom-restarted" ]]

# An account that already completed the old desktop migration still receives
# the independent NetworkManager StatusNotifier override.
HOME_MIGRATED="$TMP/home-migrated"
mkdir -p "$HOME_MIGRATED/.config" "$HOME_MIGRATED/.local/state/brasil-linux"
printf '%s\n' '1.0.25' >"$HOME_MIGRATED/.local/state/brasil-linux/xfce-branding-1.0.25"
STATE_MIGRATED="$TMP/xfconf-migrated"
cat >"$STATE_MIGRATED" <<'STATE'
xfce4-panel	/plugins/plugin-4	systray
xfce4-panel	/plugins/plugin-4/icon-size	24
xfce4-panel	/plugins/plugin-4/known-legacy-items	network	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	networkmanager applet	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	rede	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	miniaplicativo gerenciador de redes	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	Wi-Fi network connection “Office” active: 75%	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	blueman	array
xfce4-panel	/plugins/plugin-4/hidden-legacy-items	network	array
xfce4-panel	/plugins/plugin-4/hidden-legacy-items	miniaplicativo gerenciador de redes	array
STATE
LC_ALL=pt_BR.UTF-8 PATH="$STUBS:$PATH" HOME="$HOME_MIGRATED" \
    XDG_CONFIG_HOME="$HOME_MIGRATED/.config" XDG_STATE_HOME="$HOME_MIGRATED/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_MIGRATED" \
    BRASIL_TEST_PANEL_RESTART="$TMP/panel-migrated-restarted" \
    bash "$MIGRATOR"
grep -Fqx '1.0.25' "$HOME_MIGRATED/.local/state/brasil-linux/xfce-branding-1.0.25"
grep -Fqx '1.0.45' "$HOME_MIGRATED/.local/state/brasil-linux/nm-applet-modern-only-1.0.45"
grep -Fqx 'Exec=/usr/bin/nm-applet --indicator' "$HOME_MIGRATED/.config/autostart/nm-applet.desktop"
grep -Fqx '1.0.37' "$HOME_MIGRATED/.local/state/brasil-linux/xfce-status-tray-icons-1.0.37"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/icon-size\t0' "$STATE_MIGRATED"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/size-max\t24' "$STATE_MIGRATED"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/symbolic-icons\tfalse' "$STATE_MIGRATED"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tblueman\tarray' "$STATE_MIGRATED"
if grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tnetwork' "$STATE_MIGRATED" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\trede' "$STATE_MIGRATED" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tminiaplicativo gerenciador de redes' "$STATE_MIGRATED" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\tnetwork' "$STATE_MIGRATED" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\trede' "$STATE_MIGRATED" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\tminiaplicativo gerenciador de redes' "$STATE_MIGRATED"; then
    echo "Perfil previamente migrado manteve entradas legacy do NetworkManager." >&2
    exit 1
fi
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tblueman\tarray' "$STATE_MIGRATED"
[[ -e "$HOME_MIGRATED/.local/state/brasil-linux/nm-applet-modern-only-1.0.45" ]]
[[ -e "$TMP/panel-migrated-restarted" ]]

# Even when Debian's system autostart has the legacy Exec, BRASIL enforces
# the modern per-user override and deletes every NetworkManager legacy tray label.
HOME_SYSTEM="$TMP/home-system"
mkdir -p "$HOME_SYSTEM/.config/autostart" "$HOME_SYSTEM/.local/state/brasil-linux"
printf '%s\n' '1.0.25' >"$HOME_SYSTEM/.local/state/brasil-linux/xfce-branding-1.0.25"
printf '%s\n' '1.0.36' >"$HOME_SYSTEM/.local/state/brasil-linux/nm-applet-status-notifier-1.0.36"
printf '%s\n' '1.0.43' >"$HOME_SYSTEM/.local/state/brasil-linux/nm-applet-legacy-tray-cleanup-1.0.43"
STATE_SYSTEM="$TMP/xfconf-system"
cat >"$STATE_SYSTEM" <<'STATE'
xfce4-panel	/plugins/plugin-4	systray
xfce4-panel	/plugins/plugin-4/known-legacy-items	rede	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	miniaplicativo gerenciador de redes	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	blueman	array
xfce4-panel	/plugins/plugin-4/hidden-legacy-items	network	array
xfce4-panel	/plugins/plugin-4/hidden-legacy-items	printer-applet	array
STATE
LC_ALL=pt_BR.UTF-8 PATH="$STUBS:$PATH" HOME="$HOME_SYSTEM" \
    XDG_CONFIG_HOME="$HOME_SYSTEM/.config" XDG_STATE_HOME="$HOME_SYSTEM/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_SYSTEM" \
    bash "$MIGRATOR"
grep -Fqx 'Exec=/usr/bin/nm-applet --indicator' "$HOME_SYSTEM/.config/autostart/nm-applet.desktop"
if grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\trede' "$STATE_SYSTEM" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tminiaplicativo gerenciador de redes' "$STATE_SYSTEM" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\tnetwork' "$STATE_SYSTEM"; then
    echo "Autostart Debian legacy não foi substituído completamente." >&2
    exit 1
fi
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tblueman\tarray' "$STATE_SYSTEM"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\tprinter-applet\tarray' "$STATE_SYSTEM"
[[ ! -e "$HOME_SYSTEM/.local/state/brasil-linux/nm-applet-legacy-tray-cleanup-1.0.43" ]]
[[ ! -e "$HOME_SYSTEM/.local/state/brasil-linux/nm-applet-status-notifier-1.0.36" ]]
[[ -e "$HOME_SYSTEM/.local/state/brasil-linux/nm-applet-modern-only-1.0.45" ]]

# An existing dark BRASIL profile migrates to prefer-dark if the modern
# color scheme is still untouched.
HOME_DARK="$TMP/home-dark"
mkdir -p "$HOME_DARK/.config"
STATE_DARK="$TMP/xfconf-dark"
printf '%s\t%s\t%s\n' xsettings /Net/ThemeName BRASIL-Classico-Escuro >"$STATE_DARK"
printf '%s\n' "'default'" >"$TMP/dark-color-scheme"
PATH="$STUBS:$PATH" HOME="$HOME_DARK" \
    XDG_CONFIG_HOME="$HOME_DARK/.config" XDG_STATE_HOME="$HOME_DARK/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_DARK" \
    BRASIL_TEST_GSETTINGS_SCHEME="$TMP/dark-color-scheme" \
    BRASIL_TEST_THEME_SELECTOR_LOG="$TMP/dark-theme-selector.log" \
    BRASIL_THEME_SELECTOR="$STUBS/brasil-theme-selector" \
    BRASIL_TEST_PANEL_RESTART="$TMP/dark-panel-restarted" \
    BRASIL_TEST_XFDESKTOP_RELOAD="$TMP/dark-desktop-reloaded" \
    bash "$MIGRATOR"
grep -Fqx -- "--theme dark" "$TMP/dark-theme-selector.log"
grep -Fqx $'xsettings\t/Net/IconThemeName\tBRASIL' "$STATE_DARK"
grep -Fqx '1.0.25' "$HOME_DARK/.local/state/brasil-linux/xfce-branding-1.0.25"

# An explicit modern color preference is independent of the current BRASIL
# theme and must not be overwritten.
HOME_EXPLICIT="$TMP/home-explicit"
mkdir -p "$HOME_EXPLICIT/.config"
STATE_EXPLICIT="$TMP/xfconf-explicit"
printf '%s\t%s\t%s\n' xsettings /Net/ThemeName BRASIL-Classico-Escuro >"$STATE_EXPLICIT"
printf '%s\n' "'prefer-light'" >"$TMP/explicit-color-scheme"
PATH="$STUBS:$PATH" HOME="$HOME_EXPLICIT" \
    XDG_CONFIG_HOME="$HOME_EXPLICIT/.config" XDG_STATE_HOME="$HOME_EXPLICIT/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_EXPLICIT" \
    BRASIL_TEST_GSETTINGS_SCHEME="$TMP/explicit-color-scheme" \
    BRASIL_TEST_THEME_SELECTOR_LOG="$TMP/explicit-theme-selector.log" \
    BRASIL_THEME_SELECTOR="$STUBS/brasil-theme-selector" \
    BRASIL_TEST_PANEL_RESTART="$TMP/explicit-panel-restarted" \
    BRASIL_TEST_XFDESKTOP_RELOAD="$TMP/explicit-desktop-reloaded" \
    bash "$MIGRATOR"
[[ ! -e "$TMP/explicit-theme-selector.log" ]]

# A non-BRASIL GTK theme is not changed by this one-time profile migration.
HOME_OTHER="$TMP/home-other"
mkdir -p "$HOME_OTHER/.config"
STATE_OTHER="$TMP/xfconf-other"
printf '%s\t%s\t%s\n' xsettings /Net/ThemeName Adwaita-dark >"$STATE_OTHER"
PATH="$STUBS:$PATH" HOME="$HOME_OTHER" \
    XDG_CONFIG_HOME="$HOME_OTHER/.config" XDG_STATE_HOME="$HOME_OTHER/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_OTHER" \
    BRASIL_TEST_GSETTINGS_SCHEME="$TMP/default-color-scheme" \
    BRASIL_TEST_THEME_SELECTOR_LOG="$TMP/other-theme-selector.log" \
    BRASIL_THEME_SELECTOR="$STUBS/brasil-theme-selector" \
    BRASIL_TEST_PANEL_RESTART="$TMP/other-panel-restarted" \
    BRASIL_TEST_XFDESKTOP_RELOAD="$TMP/other-desktop-reloaded" \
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

# First-login autostart may race xfce4-panel restoring its plugin tree.
# Simulate the systray plugin appearing only after the migration has started.
HOME_PANEL_RACE="$TMP/home-panel-race"
mkdir -p "$HOME_PANEL_RACE/.config"
STATE_PANEL_RACE="$TMP/xfconf-panel-race"
printf 'xfce4-panel\t/plugins/plugin-4\tsystray\nxfce4-panel\t/plugins/plugin-4/known-legacy-items\trede\tarray\nxfce4-panel\t/plugins/plugin-4/known-legacy-items\tblueman\tarray\n' >"$STATE_PANEL_RACE"
PATH="$STUBS:$PATH" HOME="$HOME_PANEL_RACE" \
    XDG_CONFIG_HOME="$HOME_PANEL_RACE/.config" XDG_STATE_HOME="$HOME_PANEL_RACE/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_PANEL_RACE" \
    BRASIL_TEST_XFCONF_LIST_DELAY_FILE="$TMP/panel-list-count" \
    BRASIL_TEST_XFCONF_LIST_DELAY=3 \
    BRASIL_TEST_XFCE_PANEL_RUNNING=1 BRASIL_XFCE_PANEL_WAIT_ATTEMPTS=20 \
    bash "$MIGRATOR"
if grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\trede' "$STATE_PANEL_RACE"; then
    echo "A migração perdeu a janela de inicialização do plugin systray." >&2
    exit 1
fi
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tblueman\tarray' "$STATE_PANEL_RACE"

echo "Migração BRASIL Clássico 1.0.25: troca o Whisker pelo menu próprio e preserva plugins personalizados."
xfce4-desktop\t/backdrop/screen0/monitoreDP/image-show\ttrue' "$STATE_WALLPAPER"
[[ -e "$HOME_WALLPAPER/.local/state/brasil-linux/wallpaper-1.0.1" ]]
[[ -e "$TMP/wallpaper-desktop-reloaded" ]]

# An untouched 1.0.9 profile whose compatibility backdrop still points to
# Debian's default receives the BRASIL wallpaper and the classic desktop icons.
HOME_DEFAULT="$TMP/home-default"
mkdir -p "$HOME_DEFAULT/.config/xfce4/panel" "$HOME_DEFAULT/.config/gtk-3.0" "$HOME_DEFAULT/.config/gtk-4.0"
cat >"$HOME_DEFAULT/.config/gtk-3.0/settings.ini" <<'INI'
[Settings]
gtk-icon-theme-name=breeze
gtk-font-name=Sans 10
INI
cat >"$HOME_DEFAULT/.config/gtk-4.0/settings.ini" <<'INI'
[Settings]
gtk-icon-theme-name=breeze
INI
cat >"$HOME_DEFAULT/.config/xfce4/panel/whiskermenu-1.rc" <<'RC'
menu-width=640
menu-height=620
recent-items-max=10
RC
STATE_DEFAULT="$TMP/xfconf-default"
printf '%s\n' "'default'" >"$TMP/default-color-scheme"
cat >"$STATE_DEFAULT" <<STATE
xfce4-panel	/plugins/plugin-2/show-labels	true
xfce4-panel	/plugins/plugin-1	whiskermenu
xfce4-panel	/plugins/plugin-4	systray
xfce4-panel	/plugins/plugin-4/icon-size	24
xfce4-panel	/plugins/plugin-4/single-row	true
xfce4-panel	/plugins/plugin-4/square-icons	true
xfce4-panel	/plugins/plugin-4/known-legacy-items	network	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	networkmanager applet	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	rede	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	miniaplicativo gerenciador de redes	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	Wi-Fi network connection “Office” active: 75%	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	wired network connection “Ethernet” active: 100%	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	blueman	array
xfce4-panel	/plugins/plugin-4/hidden-legacy-items	printer-applet
xfce4-panel	/plugins/plugin-4/hidden-legacy-items	network	array
xfce4-panel	/plugins/plugin-4/hidden-legacy-items	miniaplicativo gerenciador de redes	array
xfce4-panel	/plugins/plugin-4/hidden-legacy-items	wired network connection “Ethernet” active: 100%	array
xfce4-panel	/plugins/plugin-4/known-items	nm-applet
xsettings	/Net/ThemeName	BRASIL-Classico
xsettings	/Net/IconThemeName	breeze
xfce4-desktop	/backdrop/screen0/monitor0/image-path	$DEBIAN_DEFAULT
xfce4-desktop	/backdrop/screen0/monitor0/last-image	$DEBIAN_DEFAULT
xfce4-desktop	/backdrop/screen0/monitor0/last-single-image	$DEBIAN_DEFAULT
xfce4-desktop	/backdrop/screen0/monitor0/workspace0/last-image	$BRASIL_WALLPAPER
xfce4-desktop	/backdrop/screen0/monitor0/workspace0/image-style	5
xfce4-desktop	/backdrop/screen0/monitor1/image-path	$DEBIAN_DEFAULT
xfce4-desktop	/backdrop/screen0/monitor1/last-image	$DEBIAN_DEFAULT
xfce4-desktop	/backdrop/screen0/monitor1/last-single-image	$DEBIAN_DEFAULT
STATE
NM_PROC_LEGACY="$TMP/proc-legacy"
mkdir -p "$NM_PROC_LEGACY/4242"
printf '%s\0' '/usr/bin/nm-applet' >"$NM_PROC_LEGACY/4242/cmdline"
LC_ALL=pt_BR.UTF-8 PATH="$STUBS:$PATH" HOME="$HOME_DEFAULT" \
    XDG_CONFIG_HOME="$HOME_DEFAULT/.config" XDG_STATE_HOME="$HOME_DEFAULT/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_DEFAULT" \
    BRASIL_TEST_GSETTINGS_SCHEME="$TMP/default-color-scheme" \
    BRASIL_TEST_THEME_SELECTOR_LOG="$TMP/theme-selector.log" \
    BRASIL_THEME_SELECTOR="$STUBS/brasil-theme-selector" \
    BRASIL_TEST_PANEL_RESTART="$TMP/panel-restarted" \
    BRASIL_TEST_XFDESKTOP_RELOAD="$TMP/desktop-reloaded" \
    BRASIL_TEST_XFCONF_TRACE_FILE="$TMP/xfconf-query.trace" \
    BRASIL_NM_PROC_ROOT="$NM_PROC_LEGACY" \
    BRASIL_TEST_NM_PROCESS_ACTION_LOG="$TMP/nm-applet-process.log" \
    bash -x "$MIGRATOR" 2>"$TMP/default-migration.trace"

grep -Fqx 'false' <(awk -F '\t' '$1=="xfce4-panel" && $2=="/plugins/plugin-2/show-labels" {print $3}' "$STATE_DEFAULT")
grep -Fqx $'xfce4-panel\t/plugins/plugin-1\tlauncher' "$STATE_DEFAULT"
grep -Fqx $'xfce4-panel\t/plugins/plugin-1/items\t/usr/share/applications/brasil-start-menu.desktop\tarray' "$STATE_DEFAULT"
grep -Fqx $'xsettings\t/Net/IconThemeName\tBRASIL' "$STATE_DEFAULT"
grep -Fqx 'gtk-icon-theme-name=BRASIL' "$HOME_DEFAULT/.config/gtk-3.0/settings.ini"
grep -Fqx 'gtk-icon-theme-name=BRASIL' "$HOME_DEFAULT/.config/gtk-4.0/settings.ini"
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
grep -Fqx 'menu-width=580' "$HOME_DEFAULT/.config/xfce4/panel/whiskermenu-1.rc"
grep -Fqx 'menu-height=520' "$HOME_DEFAULT/.config/xfce4/panel/whiskermenu-1.rc"
grep -Fqx 'recent-items-max=10' "$HOME_DEFAULT/.config/xfce4/panel/whiskermenu-1.rc"
[[ -e "$TMP/panel-restarted" && -e "$TMP/desktop-reloaded" ]]
grep -Fqx -- "--theme light" "$TMP/theme-selector.log"
grep -Fqx '1.0.25' "$HOME_DEFAULT/.local/state/brasil-linux/xfce-branding-1.0.25"
grep -Fqx '1.0.45' "$HOME_DEFAULT/.local/state/brasil-linux/nm-applet-modern-only-1.0.45"
grep -Fqx 'Exec=/usr/bin/nm-applet --indicator' "$HOME_DEFAULT/.config/autostart/nm-applet.desktop"
grep -Fqx 'stop 4242' "$TMP/nm-applet-process.log"
grep -Fqx 'start /usr/bin/nm-applet --indicator' "$TMP/nm-applet-process.log"
[[ ! -e "$NM_PROC_LEGACY/4242/cmdline" ]]

# A running modern AppIndicator instance is preserved while any legacy duplicate is stopped.
NM_PROC_BOTH="$TMP/proc-both"
mkdir -p "$NM_PROC_BOTH/4243" "$NM_PROC_BOTH/4244"
printf '%s\0' '/usr/bin/nm-applet' >"$NM_PROC_BOTH/4243/cmdline"
printf '%s\0%s\0' '/usr/bin/nm-applet' '--indicator' >"$NM_PROC_BOTH/4244/cmdline"
LC_ALL=pt_BR.UTF-8 PATH="$STUBS:$PATH" HOME="$HOME_DEFAULT" \
    XDG_CONFIG_HOME="$HOME_DEFAULT/.config" XDG_STATE_HOME="$HOME_DEFAULT/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_DEFAULT" \
    BRASIL_TEST_GSETTINGS_SCHEME="$TMP/default-color-scheme" \
    BRASIL_TEST_THEME_SELECTOR_LOG="$TMP/theme-selector.log" \
    BRASIL_THEME_SELECTOR="$STUBS/brasil-theme-selector" \
    BRASIL_TEST_PANEL_RESTART="$TMP/panel-restarted" \
    BRASIL_TEST_XFDESKTOP_RELOAD="$TMP/desktop-reloaded" \
    BRASIL_NM_PROC_ROOT="$NM_PROC_BOTH" \
    BRASIL_TEST_NM_PROCESS_ACTION_LOG="$TMP/nm-applet-process-both.log" \
    bash "$MIGRATOR"
grep -Fqx 'stop 4243' "$TMP/nm-applet-process-both.log"
if grep -Fq 'start /usr/bin/nm-applet --indicator' "$TMP/nm-applet-process-both.log"; then
    echo "A migração duplicou um indicador moderno que já estava ativo." >&2
    exit 1
fi
[[ -e "$NM_PROC_BOTH/4244/cmdline" ]]
grep -Fqx '1.0.37' "$HOME_DEFAULT/.local/state/brasil-linux/xfce-status-tray-icons-1.0.37"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/icon-size\t0' "$STATE_DEFAULT"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/size-max\t24' "$STATE_DEFAULT"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/symbolic-icons\tfalse' "$STATE_DEFAULT"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tblueman\tarray' "$STATE_DEFAULT"
if grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tnetwork' "$STATE_DEFAULT" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tnetworkmanager applet' "$STATE_DEFAULT" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tWi-Fi network connection' "$STATE_DEFAULT" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\twired network connection' "$STATE_DEFAULT" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\trede' "$STATE_DEFAULT" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tminiaplicativo gerenciador de redes' "$STATE_DEFAULT"; then
    echo "Entradas legadas do NetworkManager permaneceram visíveis na bandeja." >&2
    exit 1
fi
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\tprinter-applet\tarray' "$STATE_DEFAULT"
if grep -Fq $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\tnetwork' "$STATE_DEFAULT" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\trede' "$STATE_DEFAULT" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\tminiaplicativo gerenciador de redes' "$STATE_DEFAULT" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\twired network connection' "$STATE_DEFAULT"; then
    echo "Entradas legadas do NetworkManager permaneceram na lista oculta." >&2
    exit 1
fi
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/known-items\tnm-applet' "$STATE_DEFAULT"
grep -Fqx '1.0.45' "$HOME_DEFAULT/.local/state/brasil-linux/nm-applet-modern-only-1.0.45"
[[ ! -e "$HOME_DEFAULT/.local/state/brasil-linux/nm-applet-legacy-tray-cleanup-1.0.43" ]]
grep -Fqx $'thunar\t/last-view\tThunarDetailsView' "$STATE_DEFAULT"
grep -Fqx $'thunar\t/last-side-pane\tThunarShortcutsPane' "$STATE_DEFAULT"
grep -Fqx $'thunar\t/last-location-bar\tThunarLocationButtons' "$STATE_DEFAULT"
grep -Fqx $'thunar\t/last-details-view-visible-columns\tTHUNAR_COLUMN_NAME,THUNAR_COLUMN_SIZE,THUNAR_COLUMN_TYPE,THUNAR_COLUMN_DATE_MODIFIED' "$STATE_DEFAULT"
grep -Fqx $'thunar\t/last-show-hidden\tfalse' "$STATE_DEFAULT"
grep -Fqx $'thunar\t/last-statusbar-visible\ttrue' "$STATE_DEFAULT"
grep -Fqx $'thunar\t/misc-single-click\tfalse' "$STATE_DEFAULT"
grep -Fqx $'thunar\t/misc-confirm-move-to-trash\ttrue' "$STATE_DEFAULT"

# Custom wallpaper, icon layout, menu sizing and a hidden Home icon remain
# untouched. Missing secondary icon toggles may still receive safe defaults.
HOME_CUSTOM="$TMP/home-custom"
mkdir -p "$HOME_CUSTOM/.config/xfce4/panel" "$HOME_CUSTOM/.config/autostart"
cat >"$HOME_CUSTOM/.config/autostart/nm-applet.desktop" <<'DESKTOP'
[Desktop Entry]
Type=Application
Name=User Network Applet
Exec=/usr/bin/nm-applet --user-custom-option
DESKTOP
cat >"$HOME_CUSTOM/.config/autostart/nm-applet.desktop.bak" <<'DESKTOP'
[Desktop Entry]
Exec=/usr/bin/nm-applet
DESKTOP
cat >"$HOME_CUSTOM/.config/xfce4/panel/whiskermenu-1.rc" <<'RC'
menu-width=620
menu-height=600
recent-items-max=25
RC
CUSTOM_WALLPAPER="$HOME_CUSTOM/Pictures/personal.jpg"
STATE_CUSTOM="$TMP/xfconf-custom"
cat >"$STATE_CUSTOM" <<STATE
xfce4-panel	/plugins/plugin-2/show-labels	false
xsettings	/Net/ThemeName	BRASIL-Classico
xsettings	/Net/IconThemeName	Papirus
thunar	/last-view	ThunarIconView
xfce4-desktop	/backdrop/screen0/monitor0/image-path	$CUSTOM_WALLPAPER
xfce4-desktop	/backdrop/screen0/monitor0/last-image	$CUSTOM_WALLPAPER
xfce4-desktop	/backdrop/screen0/monitor0/last-single-image	$CUSTOM_WALLPAPER
xfce4-desktop	/backdrop/screen0/monitor0/workspace0/last-image	$CUSTOM_WALLPAPER
xfce4-desktop	/desktop-icons/style	1
xfce4-desktop	/desktop-icons/file-icons/show-home	false
xfce4-desktop	/desktop-icons/icon-size	64
xfce4-panel	/plugins/plugin-1	launcher
xfce4-panel	/plugins/plugin-1/items	custom-menu.desktop
xfce4-panel	/plugins/plugin-4	systray
xfce4-panel	/plugins/plugin-4/icon-size	20
xfce4-panel	/plugins/plugin-4/size-max	20
xfce4-panel	/plugins/plugin-4/symbolic-icons	true
xfce4-panel	/plugins/plugin-4/single-row	true
xfce4-panel	/plugins/plugin-4/square-icons	true
xfce4-panel	/plugins/plugin-4/known-legacy-items	blueman	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	printer-applet	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	rede	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	miniaplicativo gerenciador de redes	array
STATE
PATH="$STUBS:$PATH" HOME="$HOME_CUSTOM" \
    XDG_CONFIG_HOME="$HOME_CUSTOM/.config" XDG_STATE_HOME="$HOME_CUSTOM/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_CUSTOM" \
    BRASIL_TEST_PANEL_RESTART="$TMP/panel-custom-restarted" \
    BRASIL_TEST_XFDESKTOP_RELOAD="$TMP/desktop-custom-reloaded" \
    bash "$MIGRATOR"

grep -Fqx $'xfce4-panel\t/plugins/plugin-1\tlauncher' "$STATE_CUSTOM"
grep -Fqx $'xfce4-panel\t/plugins/plugin-1/items\tcustom-menu.desktop' "$STATE_CUSTOM"
grep -Fqx $'xsettings\t/Net/IconThemeName\tPapirus' "$STATE_CUSTOM"
grep -Fqx 'Exec=/usr/bin/nm-applet --indicator' "$HOME_CUSTOM/.config/autostart/nm-applet.desktop"
[[ ! -e "$HOME_CUSTOM/.config/autostart/nm-applet.desktop.bak" ]]
grep -Fqx '1.0.37' "$HOME_CUSTOM/.local/state/brasil-linux/xfce-status-tray-icons-1.0.37"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/icon-size\t20' "$STATE_CUSTOM"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/size-max\t20' "$STATE_CUSTOM"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/symbolic-icons\ttrue' "$STATE_CUSTOM"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tblueman\tarray' "$STATE_CUSTOM"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tprinter-applet\tarray' "$STATE_CUSTOM"
if grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\trede' "$STATE_CUSTOM" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tminiaplicativo gerenciador de redes' "$STATE_CUSTOM"; then
    echo "Perfil personalizado manteve entradas legadas do NetworkManager." >&2
    exit 1
fi
[[ -e "$HOME_CUSTOM/.local/state/brasil-linux/nm-applet-modern-only-1.0.45" ]]
grep -Fqx $'thunar\t/last-view\tThunarIconView' "$STATE_CUSTOM"
grep -Fqx $'thunar\t/last-location-bar\tThunarLocationButtons' "$STATE_CUSTOM"
grep -Fqx "xfce4-desktop	/backdrop/screen0/monitor0/image-path	$CUSTOM_WALLPAPER" "$STATE_CUSTOM"
grep -Fqx "xfce4-desktop	/backdrop/screen0/monitor0/workspace0/last-image	$CUSTOM_WALLPAPER" "$STATE_CUSTOM"
grep -Fqx $'xfce4-desktop\t/desktop-icons/style\t1' "$STATE_CUSTOM"
grep -Fqx $'xfce4-desktop\t/desktop-icons/file-icons/show-home\tfalse' "$STATE_CUSTOM"
grep -Fqx $'xfce4-desktop\t/desktop-icons/icon-size\t64' "$STATE_CUSTOM"
grep -Fqx 'menu-width=620' "$HOME_CUSTOM/.config/xfce4/panel/whiskermenu-1.rc"
grep -Fqx 'menu-height=600' "$HOME_CUSTOM/.config/xfce4/panel/whiskermenu-1.rc"
grep -Fqx 'recent-items-max=25' "$HOME_CUSTOM/.config/xfce4/panel/whiskermenu-1.rc"
[[ -e "$TMP/panel-custom-restarted" ]]

# An account that already completed the old desktop migration still receives
# the independent NetworkManager StatusNotifier override.
HOME_MIGRATED="$TMP/home-migrated"
mkdir -p "$HOME_MIGRATED/.config" "$HOME_MIGRATED/.local/state/brasil-linux"
printf '%s\n' '1.0.25' >"$HOME_MIGRATED/.local/state/brasil-linux/xfce-branding-1.0.25"
STATE_MIGRATED="$TMP/xfconf-migrated"
cat >"$STATE_MIGRATED" <<'STATE'
xfce4-panel	/plugins/plugin-4	systray
xfce4-panel	/plugins/plugin-4/icon-size	24
xfce4-panel	/plugins/plugin-4/known-legacy-items	network	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	networkmanager applet	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	rede	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	miniaplicativo gerenciador de redes	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	Wi-Fi network connection “Office” active: 75%	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	blueman	array
xfce4-panel	/plugins/plugin-4/hidden-legacy-items	network	array
xfce4-panel	/plugins/plugin-4/hidden-legacy-items	miniaplicativo gerenciador de redes	array
STATE
LC_ALL=pt_BR.UTF-8 PATH="$STUBS:$PATH" HOME="$HOME_MIGRATED" \
    XDG_CONFIG_HOME="$HOME_MIGRATED/.config" XDG_STATE_HOME="$HOME_MIGRATED/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_MIGRATED" \
    BRASIL_TEST_PANEL_RESTART="$TMP/panel-migrated-restarted" \
    bash "$MIGRATOR"
grep -Fqx '1.0.25' "$HOME_MIGRATED/.local/state/brasil-linux/xfce-branding-1.0.25"
grep -Fqx '1.0.45' "$HOME_MIGRATED/.local/state/brasil-linux/nm-applet-modern-only-1.0.45"
grep -Fqx 'Exec=/usr/bin/nm-applet --indicator' "$HOME_MIGRATED/.config/autostart/nm-applet.desktop"
grep -Fqx '1.0.37' "$HOME_MIGRATED/.local/state/brasil-linux/xfce-status-tray-icons-1.0.37"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/icon-size\t0' "$STATE_MIGRATED"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/size-max\t24' "$STATE_MIGRATED"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/symbolic-icons\tfalse' "$STATE_MIGRATED"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tblueman\tarray' "$STATE_MIGRATED"
if grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tnetwork' "$STATE_MIGRATED" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\trede' "$STATE_MIGRATED" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tminiaplicativo gerenciador de redes' "$STATE_MIGRATED" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\tnetwork' "$STATE_MIGRATED" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\trede' "$STATE_MIGRATED" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\tminiaplicativo gerenciador de redes' "$STATE_MIGRATED"; then
    echo "Perfil previamente migrado manteve entradas legacy do NetworkManager." >&2
    exit 1
fi
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tblueman\tarray' "$STATE_MIGRATED"
[[ -e "$HOME_MIGRATED/.local/state/brasil-linux/nm-applet-modern-only-1.0.45" ]]
[[ -e "$TMP/panel-migrated-restarted" ]]

# Even when Debian's system autostart has the legacy Exec, BRASIL enforces
# the modern per-user override and deletes every NetworkManager legacy tray label.
HOME_SYSTEM="$TMP/home-system"
mkdir -p "$HOME_SYSTEM/.config/autostart" "$HOME_SYSTEM/.local/state/brasil-linux"
printf '%s\n' '1.0.25' >"$HOME_SYSTEM/.local/state/brasil-linux/xfce-branding-1.0.25"
printf '%s\n' '1.0.36' >"$HOME_SYSTEM/.local/state/brasil-linux/nm-applet-status-notifier-1.0.36"
printf '%s\n' '1.0.43' >"$HOME_SYSTEM/.local/state/brasil-linux/nm-applet-legacy-tray-cleanup-1.0.43"
STATE_SYSTEM="$TMP/xfconf-system"
cat >"$STATE_SYSTEM" <<'STATE'
xfce4-panel	/plugins/plugin-4	systray
xfce4-panel	/plugins/plugin-4/known-legacy-items	rede	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	miniaplicativo gerenciador de redes	array
xfce4-panel	/plugins/plugin-4/known-legacy-items	blueman	array
xfce4-panel	/plugins/plugin-4/hidden-legacy-items	network	array
xfce4-panel	/plugins/plugin-4/hidden-legacy-items	printer-applet	array
STATE
LC_ALL=pt_BR.UTF-8 PATH="$STUBS:$PATH" HOME="$HOME_SYSTEM" \
    XDG_CONFIG_HOME="$HOME_SYSTEM/.config" XDG_STATE_HOME="$HOME_SYSTEM/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_SYSTEM" \
    bash "$MIGRATOR"
grep -Fqx 'Exec=/usr/bin/nm-applet --indicator' "$HOME_SYSTEM/.config/autostart/nm-applet.desktop"
if grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\trede' "$STATE_SYSTEM" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tminiaplicativo gerenciador de redes' "$STATE_SYSTEM" ||
    grep -Fq $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\tnetwork' "$STATE_SYSTEM"; then
    echo "Autostart Debian legacy não foi substituído completamente." >&2
    exit 1
fi
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tblueman\tarray' "$STATE_SYSTEM"
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/hidden-legacy-items\tprinter-applet\tarray' "$STATE_SYSTEM"
[[ ! -e "$HOME_SYSTEM/.local/state/brasil-linux/nm-applet-legacy-tray-cleanup-1.0.43" ]]
[[ ! -e "$HOME_SYSTEM/.local/state/brasil-linux/nm-applet-status-notifier-1.0.36" ]]
[[ -e "$HOME_SYSTEM/.local/state/brasil-linux/nm-applet-modern-only-1.0.45" ]]

# An existing dark BRASIL profile migrates to prefer-dark if the modern
# color scheme is still untouched.
HOME_DARK="$TMP/home-dark"
mkdir -p "$HOME_DARK/.config"
STATE_DARK="$TMP/xfconf-dark"
printf '%s\t%s\t%s\n' xsettings /Net/ThemeName BRASIL-Classico-Escuro >"$STATE_DARK"
printf '%s\n' "'default'" >"$TMP/dark-color-scheme"
PATH="$STUBS:$PATH" HOME="$HOME_DARK" \
    XDG_CONFIG_HOME="$HOME_DARK/.config" XDG_STATE_HOME="$HOME_DARK/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_DARK" \
    BRASIL_TEST_GSETTINGS_SCHEME="$TMP/dark-color-scheme" \
    BRASIL_TEST_THEME_SELECTOR_LOG="$TMP/dark-theme-selector.log" \
    BRASIL_THEME_SELECTOR="$STUBS/brasil-theme-selector" \
    BRASIL_TEST_PANEL_RESTART="$TMP/dark-panel-restarted" \
    BRASIL_TEST_XFDESKTOP_RELOAD="$TMP/dark-desktop-reloaded" \
    bash "$MIGRATOR"
grep -Fqx -- "--theme dark" "$TMP/dark-theme-selector.log"
grep -Fqx $'xsettings\t/Net/IconThemeName\tBRASIL' "$STATE_DARK"
grep -Fqx '1.0.25' "$HOME_DARK/.local/state/brasil-linux/xfce-branding-1.0.25"

# An explicit modern color preference is independent of the current BRASIL
# theme and must not be overwritten.
HOME_EXPLICIT="$TMP/home-explicit"
mkdir -p "$HOME_EXPLICIT/.config"
STATE_EXPLICIT="$TMP/xfconf-explicit"
printf '%s\t%s\t%s\n' xsettings /Net/ThemeName BRASIL-Classico-Escuro >"$STATE_EXPLICIT"
printf '%s\n' "'prefer-light'" >"$TMP/explicit-color-scheme"
PATH="$STUBS:$PATH" HOME="$HOME_EXPLICIT" \
    XDG_CONFIG_HOME="$HOME_EXPLICIT/.config" XDG_STATE_HOME="$HOME_EXPLICIT/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_EXPLICIT" \
    BRASIL_TEST_GSETTINGS_SCHEME="$TMP/explicit-color-scheme" \
    BRASIL_TEST_THEME_SELECTOR_LOG="$TMP/explicit-theme-selector.log" \
    BRASIL_THEME_SELECTOR="$STUBS/brasil-theme-selector" \
    BRASIL_TEST_PANEL_RESTART="$TMP/explicit-panel-restarted" \
    BRASIL_TEST_XFDESKTOP_RELOAD="$TMP/explicit-desktop-reloaded" \
    bash "$MIGRATOR"
[[ ! -e "$TMP/explicit-theme-selector.log" ]]

# A non-BRASIL GTK theme is not changed by this one-time profile migration.
HOME_OTHER="$TMP/home-other"
mkdir -p "$HOME_OTHER/.config"
STATE_OTHER="$TMP/xfconf-other"
printf '%s\t%s\t%s\n' xsettings /Net/ThemeName Adwaita-dark >"$STATE_OTHER"
PATH="$STUBS:$PATH" HOME="$HOME_OTHER" \
    XDG_CONFIG_HOME="$HOME_OTHER/.config" XDG_STATE_HOME="$HOME_OTHER/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_OTHER" \
    BRASIL_TEST_GSETTINGS_SCHEME="$TMP/default-color-scheme" \
    BRASIL_TEST_THEME_SELECTOR_LOG="$TMP/other-theme-selector.log" \
    BRASIL_THEME_SELECTOR="$STUBS/brasil-theme-selector" \
    BRASIL_TEST_PANEL_RESTART="$TMP/other-panel-restarted" \
    BRASIL_TEST_XFDESKTOP_RELOAD="$TMP/other-desktop-reloaded" \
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

# First-login autostart may race xfce4-panel restoring its plugin tree.
# Simulate the systray plugin appearing only after the migration has started.
HOME_PANEL_RACE="$TMP/home-panel-race"
mkdir -p "$HOME_PANEL_RACE/.config"
STATE_PANEL_RACE="$TMP/xfconf-panel-race"
printf 'xfce4-panel\t/plugins/plugin-4\tsystray\nxfce4-panel\t/plugins/plugin-4/known-legacy-items\trede\tarray\nxfce4-panel\t/plugins/plugin-4/known-legacy-items\tblueman\tarray\n' >"$STATE_PANEL_RACE"
PATH="$STUBS:$PATH" HOME="$HOME_PANEL_RACE" \
    XDG_CONFIG_HOME="$HOME_PANEL_RACE/.config" XDG_STATE_HOME="$HOME_PANEL_RACE/.local/state" \
    BRASIL_TEST_XFCONF_STATE="$STATE_PANEL_RACE" \
    BRASIL_TEST_XFCONF_LIST_DELAY_FILE="$TMP/panel-list-count" \
    BRASIL_TEST_XFCONF_LIST_DELAY=3 \
    BRASIL_TEST_XFCE_PANEL_RUNNING=1 BRASIL_XFCE_PANEL_WAIT_ATTEMPTS=20 \
    bash "$MIGRATOR"
if grep -Fq $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\trede' "$STATE_PANEL_RACE"; then
    echo "A migração perdeu a janela de inicialização do plugin systray." >&2
    exit 1
fi
grep -Fqx $'xfce4-panel\t/plugins/plugin-4/known-legacy-items\tblueman\tarray' "$STATE_PANEL_RACE"

echo "Migração BRASIL Clássico 1.0.25: troca o Whisker pelo menu próprio e preserva plugins personalizados."
