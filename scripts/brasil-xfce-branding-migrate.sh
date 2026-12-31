#!/usr/bin/env bash
set -Eeuo pipefail

# Apply safe BRASIL Clássico defaults while keeping the NetworkManager
# StatusNotifier migration independent from the legacy desktop migration.

if [[ -z "${HOME:-}" || ! -d "$HOME" ]]; then
    exit 0
fi

CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"
STATE_DIR="$STATE_HOME/brasil-linux"
STATE_FILE="$STATE_DIR/xfce-branding-1.0.25"
NM_STATE_FILE="$STATE_DIR/nm-applet-modern-only-1.0.45"
SYSTRAY_STATE_FILE="$STATE_DIR/xfce-status-tray-icons-1.0.37"
NM_AUTOSTART_TEMPLATE="${BRASIL_NM_AUTOSTART_TEMPLATE:-/etc/skel/.config/autostart/nm-applet.desktop}"
NM_AUTOSTART_FILE="$CONFIG_HOME/autostart/nm-applet.desktop"
NM_AUTOSTART_BACKUP_FILE="$NM_AUTOSTART_FILE.bak"
command -v xfconf-query >/dev/null 2>&1 || exit 0

# BRASIL has one supported NetworkManager tray mode: AppIndicator/StatusNotifier.
# Replace any previous per-user GtkStatusIcon/custom command with the shipped
# modern entry; the Debian-owned system autostart remains untouched and shadowed.
ensure_modern_networkmanager_autostart() {
    local temporary

    [[ -s "$NM_AUTOSTART_TEMPLATE" && ! -L "$NM_AUTOSTART_TEMPLATE" ]] || {
        echo "ERRO: modelo moderno do NetworkManager ausente ou inválido: $NM_AUTOSTART_TEMPLATE" >&2
        return 1
    }
    grep -Eq '^[[:space:]]*Exec[[:space:]]*=.*nm-applet.*--indicator([[:space:]]|$)' "$NM_AUTOSTART_TEMPLATE" || {
        echo "ERRO: o modelo do NetworkManager não inicia StatusNotifier com --indicator." >&2
        return 1
    }

    if [[ -f "$NM_AUTOSTART_FILE" && ! -L "$NM_AUTOSTART_FILE" ]] &&
        cmp -s "$NM_AUTOSTART_TEMPLATE" "$NM_AUTOSTART_FILE"; then
        :
    else
        mkdir -p "$(dirname "$NM_AUTOSTART_FILE")"
        temporary="$(mktemp "$NM_AUTOSTART_FILE".XXXXXX)"
        if ! install -m 0644 "$NM_AUTOSTART_TEMPLATE" "$temporary"; then
            rm -f -- "$temporary"
            return 1
        fi
        mv -f -- "$temporary" "$NM_AUTOSTART_FILE"
    fi

    # Remove only the obsolete NetworkManager desktop-entry backup, never
    # touching unrelated autostart files or symlinks.
    if [[ -f "$NM_AUTOSTART_BACKUP_FILE" && ! -L "$NM_AUTOSTART_BACKUP_FILE" ]] &&
        grep -Eq '^[[:space:]]*Exec[[:space:]]*=.*nm-applet' "$NM_AUTOSTART_BACKUP_FILE"; then
        rm -f -- "$NM_AUTOSTART_BACKUP_FILE"
    fi
}

# Updating an XDG autostart file does not change a process that XFCE already
# started from Debian's system entry earlier in this login. Detect that exact
# stale process and replace it with the only supported AppIndicator command.
restart_legacy_networkmanager_applet() {
    local process_root="${BRASIL_NM_PROC_ROOT:-/proc}"
    local cmdline_file pid argument has_indicator attempt legacy_remaining
    local modern_running=0
    local -a arguments legacy_pids
    legacy_pids=()

    [[ -d "$process_root" ]] || return 0

    for cmdline_file in "$process_root"/[0-9]*/cmdline; do
        [[ -r "$cmdline_file" ]] || continue
        arguments=()
        mapfile -d '' -t arguments <"$cmdline_file" 2>/dev/null || true
        (("${#arguments[@]}" > 0)) || continue
        [[ "${arguments[0]##*/}" == "nm-applet" ]] || continue

        has_indicator=0
        for argument in "${arguments[@]:1}"; do
            if [[ "$argument" == "--indicator" ]]; then
                has_indicator=1
                break
            fi
        done

        pid="${cmdline_file#"$process_root"/}"
        pid="${pid%/cmdline}"
        [[ "$pid" =~ ^[0-9]+$ ]] || continue
        if [[ "$has_indicator" == "1" ]]; then
            modern_running=1
        else
            legacy_pids+=("$pid")
        fi
    done

    (("${#legacy_pids[@]}" > 0)) || return 0

    for pid in "${legacy_pids[@]}"; do
        if [[ -n "${BRASIL_TEST_NM_PROCESS_ACTION_LOG:-}" ]]; then
            printf 'stop %s\n' "$pid" >>"$BRASIL_TEST_NM_PROCESS_ACTION_LOG"
            rm -f -- "$process_root/$pid/cmdline"
        else
            kill -TERM "$pid" 2>/dev/null || true
        fi
    done

    # Give the old GtkStatusIcon process time to release its tray registration.
    if [[ "$process_root" == "/proc" ]]; then
        for attempt in {1..30}; do
            legacy_remaining=0
            for pid in "${legacy_pids[@]}"; do
                [[ -r "/proc/$pid/cmdline" ]] && legacy_remaining=1
            done
            ((legacy_remaining == 0)) && break
            sleep 0.1
        done
    fi

    legacy_remaining=0
    for pid in "${legacy_pids[@]}"; do
        [[ -r "$process_root/$pid/cmdline" ]] && legacy_remaining=1
    done
    if [[ "$legacy_remaining" == "1" ]]; then
        echo "AVISO: o processo legado do NetworkManager não encerrou; o indicador moderno não será duplicado." >&2
        return 0
    fi

    if [[ "$modern_running" != "1" ]]; then
        if [[ -n "${BRASIL_TEST_NM_PROCESS_ACTION_LOG:-}" ]]; then
            printf 'start /usr/bin/nm-applet --indicator\n' >>"$BRASIL_TEST_NM_PROCESS_ACTION_LOG"
        elif [[ -x /usr/bin/nm-applet ]]; then
            nohup /usr/bin/nm-applet --indicator >/dev/null 2>&1 </dev/null &
        fi
    fi
}

is_networkmanager_legacy_tray_item() {
    local label="${1,,}"
    case "$label" in
    nm-applet | network | rede | networkmanager | network-manager | \
        "networkmanager applet" | *"networkmanager applet"* | \
        *"miniaplicativo gerenciador de redes"* | *"gerenciador de redes"* | \
        *"network connection"* | *"wireless connection"* | \
        *"conexão de rede"* | *"conexao de rede"* | \
        *"conexão wi-fi"* | *"conexao wi-fi"*)
        return 0
        ;;
    esac
    return 1
}

read_xfconf_string_array() {
    local property="$1"
    local output line
    XFCONF_STRING_ARRAY=()
    output="$(LC_ALL=C xfconf-query --channel xfce4-panel --property "$property" 2>/dev/null)" || return 0

    if [[ "$output" == "Value is an array with "* ]]; then
        while IFS= read -r line; do
            [[ -n "$line" ]] && XFCONF_STRING_ARRAY+=("$line")
        done < <(printf '%s\n' "$output" | sed -n '3,$p')
    elif [[ -n "$output" ]]; then
        XFCONF_STRING_ARRAY=("$output")
    fi
}

write_xfconf_string_array() {
    local property="$1"
    shift
    local item
    local arguments=(--channel xfce4-panel --property "$property" --create)

    if (($# == 0)); then
        xfconf-query --channel xfce4-panel --property "$property" --reset >/dev/null 2>&1 || true
        return 0
    fi

    for item in "$@"; do
        arguments+=(--type string --set "$item")
    done
    if (($# == 1)); then
        arguments+=(--force-array)
    fi
    xfconf-query "${arguments[@]}" >/dev/null
}

# XDG autostart can start this migration before xfce4-panel has restored
# its Xfconf plugin tree. Wait briefly for the real systray plugin so legacy
# entries are not missed on first login; headless/non-panel runs remain fast.
wait_for_xfce_systray_plugin() {
    local attempts="${BRASIL_XFCE_PANEL_WAIT_ATTEMPTS:-50}"
    local attempt plugin_path plugin_type panel_properties

    [[ "$attempts" =~ ^[0-9]+$ ]] || attempts=50
    ((attempts > 0)) || return 1

    for ((attempt = 0; attempt < attempts; attempt++)); do
        if pgrep -x xfce4-panel >/dev/null 2>&1; then
            panel_properties="$(xfconf-query --channel xfce4-panel --list 2>/dev/null || true)"
            while IFS= read -r plugin_path; do
                [[ "$plugin_path" =~ ^/plugins/plugin-[0-9]+$ ]] || continue
                plugin_type="$(xfconf-query --channel xfce4-panel --property "$plugin_path" 2>/dev/null || true)"
                [[ "$plugin_type" == "systray" ]] && return 0
            done <<<"$panel_properties"
        fi
        sleep 0.1
    done
    return 1
}

cleanup_networkmanager_legacy_tray_items() {
    local plugin_path plugin_type item changed
    local panel_properties
    local -a known_legacy hidden_legacy remaining_legacy remaining_hidden

    panel_properties="$(xfconf-query --channel xfce4-panel --list 2>/dev/null || true)"
    while IFS= read -r plugin_path; do
        [[ "$plugin_path" =~ ^/plugins/plugin-[0-9]+$ ]] || continue
        plugin_type="$(xfconf-query --channel xfce4-panel --property "$plugin_path" 2>/dev/null || true)"
        [[ "$plugin_type" == "systray" ]] || continue

        read_xfconf_string_array "$plugin_path/known-legacy-items"
        known_legacy=("${XFCONF_STRING_ARRAY[@]}")
        read_xfconf_string_array "$plugin_path/hidden-legacy-items"
        hidden_legacy=("${XFCONF_STRING_ARRAY[@]}")
        remaining_legacy=()
        remaining_hidden=()
        changed=0

        for item in "${known_legacy[@]}"; do
            if is_networkmanager_legacy_tray_item "$item"; then
                changed=1
            else
                remaining_legacy+=("$item")
            fi
        done
        for item in "${hidden_legacy[@]}"; do
            if is_networkmanager_legacy_tray_item "$item"; then
                changed=1
            else
                remaining_hidden+=("$item")
            fi
        done

        if [[ "$changed" == "1" ]]; then
            write_xfconf_string_array "$plugin_path/known-legacy-items" "${remaining_legacy[@]}"
            write_xfconf_string_array "$plugin_path/hidden-legacy-items" "${remaining_hidden[@]}"
            systray_changed=1
        fi
    done <<<"$panel_properties"
}

# Enforce the modern applet for every profile, including accounts that
# previously selected Debian's GtkStatusIcon command or a custom Exec line.
ensure_modern_networkmanager_autostart
restart_legacy_networkmanager_applet

# Remove obsolete migration markers that described the legacy-preservation path.
mkdir -p "$STATE_DIR"
rm -f -- "$STATE_DIR/nm-applet-status-notifier-1.0.36"
for legacy_marker in "$STATE_DIR"/nm-applet-legacy-tray-cleanup-*; do
    [[ -f "$legacy_marker" && ! -L "$legacy_marker" ]] && rm -f -- "$legacy_marker"
done

systray_changed=0
wait_for_xfce_systray_plugin || true
cleanup_networkmanager_legacy_tray_items

if [[ ! -e "$NM_STATE_FILE" ]]; then
    umask 077
    nm_temporary_marker="$(mktemp "$STATE_DIR/.nm-applet-modern-only.XXXXXX")"
    printf '%s\n' '1.0.45' >"$nm_temporary_marker"
    mv -f "$nm_temporary_marker" "$NM_STATE_FILE"
fi

# Migrate old BRASIL Status Tray defaults independently of the historic
# desktop marker. Keep explicit user icon sizing and symbolic-icon choices.
if [[ ! -e "$SYSTRAY_STATE_FILE" ]]; then
    systray_plugin="/plugins/plugin-4"
    systray_type="$(xfconf-query --channel xfce4-panel --property "$systray_plugin" 2>/dev/null || true)"
    if [[ "$systray_type" == "systray" ]]; then
        systray_icon_size="$(xfconf-query --channel xfce4-panel --property "$systray_plugin/icon-size" 2>/dev/null || true)"
        if [[ -z "$systray_icon_size" || "$systray_icon_size" == "24" ]]; then
            xfconf-query --channel xfce4-panel --property "$systray_plugin/icon-size" \
                --create --type int --set 0 >/dev/null
            systray_changed=1
        fi

        systray_size_max="$(xfconf-query --channel xfce4-panel --property "$systray_plugin/size-max" 2>/dev/null || true)"
        if [[ -z "$systray_size_max" ]]; then
            xfconf-query --channel xfce4-panel --property "$systray_plugin/size-max" \
                --create --type uint --set 24 >/dev/null
            systray_changed=1
        fi

        systray_symbolic="$(xfconf-query --channel xfce4-panel --property "$systray_plugin/symbolic-icons" 2>/dev/null || true)"
        if [[ -z "$systray_symbolic" ]]; then
            xfconf-query --channel xfce4-panel --property "$systray_plugin/symbolic-icons" \
                --create --type bool --set false >/dev/null
            systray_changed=1
        fi

        umask 077
        mkdir -p "$STATE_DIR"
        systray_temporary_marker="$(mktemp "$STATE_DIR/.xfce-status-tray.XXXXXX")"
        printf '%s\n' '1.0.37' >"$systray_temporary_marker"
        mv -f "$systray_temporary_marker" "$SYSTRAY_STATE_FILE"
    fi
fi
if [[ "$systray_changed" == "1" ]] && command -v xfce4-panel >/dev/null 2>&1; then
    xfce4-panel -r >/dev/null 2>&1 || true
fi

# Wallpaper migration has its own marker: older installations already carry the
# legacy branding marker, which must not prevent a later wallpaper correction.
BRASIL_WALLPAPER="/usr/share/backgrounds/brasil-linux/brasil-wallpaper-claro.jpg"
DEBIAN_DEFAULT="/usr/share/images/desktop-base/default"
WALLPAPER_STATE_FILE="$STATE_DIR/wallpaper-1.0.1"
migrate_wallpaper() {
    local monitor_bases monitor_base current custom_wallpaper changed=0 property temporary_marker
    [[ ! -e "$WALLPAPER_STATE_FILE" ]] || return 0
    monitor_bases="$(
        xfconf-query --channel xfce4-desktop --list 2>/dev/null |
            sed -nE 's#^(/backdrop/screen[0-9]+/monitor[^/]+)/.*#\1#p' |
            sort -u
    )"

    # Xfce keys each backdrop by the connector name (for example monitoreDP),
    # not necessarily monitor0/monitor1. Include every currently active output
    # even when it has no Xfconf properties yet; otherwise first-login
    # migrations silently skip the real laptop display.
    if command -v xrandr >/dev/null 2>&1; then
        while IFS= read -r monitor_name; do
            [[ "$monitor_name" =~ ^[[:alnum:]_.-]+$ ]] || continue
            monitor_base="/backdrop/screen0/monitor$monitor_name"
            if ! grep -Fqx "$monitor_base" <<<"$monitor_bases"; then
                monitor_bases+=
    while IFS= read -r monitor_base; do
        [[ -n "$monitor_base" ]] || continue
        custom_wallpaper=false
        for property in "$monitor_base/workspace0/last-image" "$monitor_base/image-path" "$monitor_base/last-image" "$monitor_base/last-single-image"; do
            current="$(xfconf-query --channel xfce4-desktop --property "$property" 2>/dev/null || true)"
            if [[ -n "$current" && "$current" != "$DEBIAN_DEFAULT" && "$current" != "$BRASIL_WALLPAPER" ]]; then
                custom_wallpaper=true
                break
            fi
        done
        [[ "$custom_wallpaper" == "false" ]] || continue
        for property in image-path last-image last-single-image; do
            current="$(xfconf-query --channel xfce4-desktop --property "$monitor_base/$property" 2>/dev/null || true)"
            if [[ -z "$current" || "$current" == "$DEBIAN_DEFAULT" ]]; then
                xfconf-query --channel xfce4-desktop --property "$monitor_base/$property" --create --type string --set "$BRASIL_WALLPAPER" >/dev/null
                changed=1
            fi
        done
        for property in image-style image-show; do
            current="$(xfconf-query --channel xfce4-desktop --property "$monitor_base/$property" 2>/dev/null || true)"
            if [[ -z "$current" ]]; then
                if [[ "$property" == "image-style" ]]; then
                    xfconf-query --channel xfce4-desktop --property "$monitor_base/$property" --create --type int --set 5 >/dev/null
                else
                    xfconf-query --channel xfce4-desktop --property "$monitor_base/$property" --create --type bool --set true >/dev/null
                fi
                changed=1
            fi
        done
        current="$(xfconf-query --channel xfce4-desktop --property "$monitor_base/workspace0/last-image" 2>/dev/null || true)"
        if [[ -z "$current" || "$current" == "$DEBIAN_DEFAULT" ]]; then
            xfconf-query --channel xfce4-desktop --property "$monitor_base/workspace0/last-image" --create --type string --set "$BRASIL_WALLPAPER" >/dev/null
            changed=1
        fi
        current="$(xfconf-query --channel xfce4-desktop --property "$monitor_base/workspace0/image-style" 2>/dev/null || true)"
        if [[ -z "$current" ]]; then
            xfconf-query --channel xfce4-desktop --property "$monitor_base/workspace0/image-style" --create --type int --set 5 >/dev/null
            changed=1
        fi
        current="$(xfconf-query --channel xfce4-desktop --property "$monitor_base/workspace0/color-style" 2>/dev/null || true)"
        if [[ -z "$current" ]]; then
            xfconf-query --channel xfce4-desktop --property "$monitor_base/workspace0/color-style" --create --type int --set 0 >/dev/null
            changed=1
        fi
    done <<<"$monitor_bases"
    umask 077
    mkdir -p "$STATE_DIR"
    temporary_marker="$(mktemp "$STATE_DIR/.wallpaper.XXXXXX")"
    printf '%s\n' '1.0.1' >"$temporary_marker"
    mv -f "$temporary_marker" "$WALLPAPER_STATE_FILE"
    if [[ "$changed" == "1" ]] && command -v xfdesktop >/dev/null 2>&1; then
        xfdesktop --reload >/dev/null 2>&1 || true
    fi
}
migrate_wallpaper

# The original panel/theme/Thunar migration retains its historic marker.
[[ ! -e "$STATE_FILE" ]] || exit 0

BRASIL_WALLPAPER="/usr/share/backgrounds/brasil-linux/brasil-wallpaper-claro.jpg"
DEBIAN_DEFAULT="/usr/share/images/desktop-base/default"
BRASIL_ICON_THEME="BRASIL"
LEGACY_ICON_THEME="breeze"
changed_desktop=0
changed_panel=0

get_property() {
    local channel="$1"
    local property="$2"
    xfconf-query --channel "$channel" --property "$property" 2>/dev/null || true
}

set_property() {
    local channel="$1"
    local property="$2"
    local type="$3"
    local value="$4"
    xfconf-query --channel "$channel" --property "$property" \
        --create --type "$type" --set "$value" >/dev/null
}

sync_modern_color_scheme() {
    local current_theme
    local current_scheme
    local selector="${BRASIL_THEME_SELECTOR:-/usr/libexec/brasil-linux/brasil-theme-selector}"
    local selected_mode

    command -v gsettings >/dev/null 2>&1 || return 0
    gsettings list-schemas 2>/dev/null | grep -Fxq org.gnome.desktop.interface || return 0

    current_theme="$(get_property xsettings /Net/ThemeName)"
    case "$current_theme" in
    BRASIL-Classico-Escuro) selected_mode=dark ;;
    BRASIL-Classico) selected_mode=light ;;
    *) return 0 ;;
    esac

    current_scheme="$(gsettings get org.gnome.desktop.interface color-scheme 2>/dev/null || true)"
    # Only migrate an untouched schema default. An explicit system preference
    # may have been set independently and is intentionally left unchanged.
    case "$current_scheme" in
    "'default'" | default)
        [[ -x "$selector" ]] || return 0
        "$selector" --theme "$selected_mode" >/dev/null 2>&1
        ;;
    esac
}

set_if_default_or_missing() {
    local channel="$1"
    local property="$2"
    local type="$3"
    local value="$4"
    local old_value

    old_value="$(get_property "$channel" "$property")"
    if [[ -z "$old_value" || "$old_value" == "$DEBIAN_DEFAULT" ]]; then
        set_property "$channel" "$property" "$type" "$value"
        changed_desktop=1
    fi
}

# Synchronize GTK4/Libadwaita and portal-aware applications for the
# currently selected BRASIL theme, but preserve explicit user preferences.
sync_modern_color_scheme

update_gtk_icon_theme_default() {
    local file="$1"
    local directory
    local temporary

    directory="$(dirname "$file")"
    [[ -d "$directory" && ! -L "$directory" ]] || return 0
    [[ -f "$file" && ! -L "$file" ]] || return 0
    grep -Fqx "gtk-icon-theme-name=$LEGACY_ICON_THEME" "$file" || return 0

    temporary="$(mktemp "$directory/.settings.ini.XXXXXX")"
    if ! awk -v old="$LEGACY_ICON_THEME" -v new="$BRASIL_ICON_THEME" '
        {
            if ($0 == "gtk-icon-theme-name=" old) {
                print "gtk-icon-theme-name=" new
                changed = 1
            } else {
                print
            }
        }
        END {
            if (!changed) exit 1
        }
    ' "$file" >"$temporary"; then
        rm -f -- "$temporary"
        return 0
    fi

    chmod --reference="$file" "$temporary"
    mv -f -- "$temporary" "$file"
}

sync_icon_theme() {
    local current_theme
    local current_icon_theme

    current_theme="$(get_property xsettings /Net/ThemeName)"
    case "$current_theme" in
    BRASIL-Classico | BRASIL-Classico-Escuro) ;;
    *) return 0 ;;
    esac

    current_icon_theme="$(get_property xsettings /Net/IconThemeName)"
    # Only replace the former BRASIL factory default (Breeze). A different
    # icon theme is an explicit user choice and must remain untouched.
    case "$current_icon_theme" in
    "" | "$LEGACY_ICON_THEME")
        set_property xsettings /Net/IconThemeName string "$BRASIL_ICON_THEME"
        changed_desktop=1
        update_gtk_icon_theme_default "$CONFIG_HOME/gtk-3.0/settings.ini"
        update_gtk_icon_theme_default "$CONFIG_HOME/gtk-4.0/settings.ini"
        ;;
    *)
        return 0
        ;;
    esac

}

# Apply the overlay to existing BRASIL profiles without replacing custom themes.
sync_icon_theme

# Seed only missing Thunar preferences. Existing user settings are preserved.
while IFS='|' read -r type property value; do
    [[ -n "$type" ]] || continue
    if [[ -z "$(get_property thunar "$property")" ]]; then
        set_property thunar "$property" "$type" "$value"
    fi
done <<'THUNAR_PROPERTIES'
string|/last-view|ThunarDetailsView
string|/last-side-pane|ThunarShortcutsPane
string|/last-location-bar|ThunarLocationButtons
string|/last-details-view-column-order|THUNAR_COLUMN_NAME,THUNAR_COLUMN_SIZE,THUNAR_COLUMN_TYPE,THUNAR_COLUMN_DATE_MODIFIED
string|/last-details-view-visible-columns|THUNAR_COLUMN_NAME,THUNAR_COLUMN_SIZE,THUNAR_COLUMN_TYPE,THUNAR_COLUMN_DATE_MODIFIED
bool|/last-details-view-fixed-columns|false
bool|/last-menubar-visible|true
bool|/last-show-hidden|false
bool|/last-statusbar-visible|true
string|/last-sort-column|THUNAR_COLUMN_NAME
string|/last-sort-order|GTK_SORT_ASCENDING
int|/last-window-width|1024
int|/last-window-height|700
bool|/last-window-maximized|true
int|/last-separator-position|210
bool|/misc-single-click|false
bool|/misc-folders-first|true
bool|/misc-confirm-move-to-trash|true
THUNAR_PROPERTIES

# Migrate the previous factory default to the grouped icon-only tasklist.
old_show_labels="$(get_property xfce4-panel /plugins/plugin-2/show-labels)"
if [[ "$old_show_labels" == "true" ]]; then
    set_property xfce4-panel /plugins/plugin-2/show-labels bool false
    changed_panel=1
fi

# Replace the old Whisker start button only when it is still the factory
# plugin. Existing launcher/custom plugins are left untouched.
old_start_plugin="$(get_property xfce4-panel /plugins/plugin-1)"
if [[ "$old_start_plugin" == "whiskermenu" ]]; then
    set_property xfce4-panel /plugins/plugin-1 string launcher
    xfconf-query --channel xfce4-panel --property /plugins/plugin-1/items \
        --create --type string --set "/usr/share/applications/brasil-start-menu.desktop" --force-array >/dev/null
    changed_panel=1
fi

update_rc_default() {
    local file="$1"
    local key="$2"
    local old_value="$3"
    local new_value="$4"
    local temporary

    [[ -f "$file" && ! -L "$file" ]] || return 0
    grep -Fqx "$key=$old_value" "$file" || return 0

    temporary="$(mktemp "${file}.XXXXXX")"
    if ! awk -v key="$key" -v old="$old_value" -v new="$new_value" '
        {
            prefix = key "="
            if (index($0, prefix) == 1 && substr($0, length(prefix) + 1) == old) {
                print prefix new
                replaced = 1
            } else {
                print
            }
        }
        END {
            if (!replaced) {
                exit 1
            }
        }
    ' "$file" >"$temporary"; then
        rm -f "$temporary"
        return 0
    fi

    chmod --reference="$file" "$temporary"
    mv -f "$temporary" "$file"
    changed_panel=1
}

WHISKER_RC="$CONFIG_HOME/xfce4/panel/whiskermenu-1.rc"
# Carry factory defaults forward through both known package generations.
update_rc_default "$WHISKER_RC" menu-width 640 700
update_rc_default "$WHISKER_RC" menu-width 700 580
update_rc_default "$WHISKER_RC" menu-height 620 560
update_rc_default "$WHISKER_RC" menu-height 560 520

# Discover every monitor already known by Xfconf. Update only untouched
# Debian defaults; any custom image on a monitor/workspace blocks migration
# for that monitor.
monitor_bases="$(
    xfconf-query --channel xfce4-desktop --list 2>/dev/null |
        sed -nE 's#^(/backdrop/screen[0-9]+/monitor[^/]+)/.*#\1#p' |
        sort -u
)"
while IFS= read -r monitor_base; do
    [[ -n "$monitor_base" ]] || continue

    workspace_image="$(get_property xfce4-desktop "$monitor_base/workspace0/last-image")"
    legacy_image_path="$(get_property xfce4-desktop "$monitor_base/image-path")"
    legacy_last_image="$(get_property xfce4-desktop "$monitor_base/last-image")"
    legacy_single_image="$(get_property xfce4-desktop "$monitor_base/last-single-image")"

    custom_wallpaper=false
    for current in "$workspace_image" "$legacy_image_path" "$legacy_last_image" "$legacy_single_image"; do
        if [[ -n "$current" && "$current" != "$DEBIAN_DEFAULT" && "$current" != "$BRASIL_WALLPAPER" ]]; then
            custom_wallpaper=true
            break
        fi
    done
    [[ "$custom_wallpaper" == "false" ]] || continue

    set_if_default_or_missing xfce4-desktop "$monitor_base/image-path" string "$BRASIL_WALLPAPER"
    set_if_default_or_missing xfce4-desktop "$monitor_base/last-image" string "$BRASIL_WALLPAPER"
    set_if_default_or_missing xfce4-desktop "$monitor_base/last-single-image" string "$BRASIL_WALLPAPER"
    set_if_default_or_missing xfce4-desktop "$monitor_base/image-style" int 5
    set_if_default_or_missing xfce4-desktop "$monitor_base/image-show" bool true
    set_if_default_or_missing xfce4-desktop "$monitor_base/workspace0/last-image" string "$BRASIL_WALLPAPER"
    set_if_default_or_missing xfce4-desktop "$monitor_base/workspace0/image-style" int 5
    set_if_default_or_missing xfce4-desktop "$monitor_base/workspace0/color-style" int 0
done <<<"$monitor_bases"

# Set only absent icon preferences. Explicit false/alternate values are
# deliberate user choices and remain untouched.
while IFS='|' read -r type property value; do
    [[ -n "$type" ]] || continue
    if [[ -z "$(get_property xfce4-desktop "$property")" ]]; then
        set_property xfce4-desktop "$property" "$type" "$value"
        changed_desktop=1
    fi
done <<'PROPERTIES'
int|/desktop-icons/style|2
bool|/desktop-icons/file-icons/show-home|true
bool|/desktop-icons/file-icons/show-filesystem|true
bool|/desktop-icons/file-icons/show-removable|true
bool|/desktop-icons/file-icons/show-trash|true
uint|/desktop-icons/icon-size|48
bool|/desktop-icons/use-custom-font-size|true
double|/desktop-icons/font-size|9.0
double|/desktop-icons/tooltip-size|64.0
PROPERTIES

if [[ "$changed_panel" == "1" ]] && command -v xfce4-panel >/dev/null 2>&1; then
    xfce4-panel -r >/dev/null 2>&1 || true
fi
if [[ "$changed_desktop" == "1" ]] && command -v xfdesktop >/dev/null 2>&1; then
    xfdesktop --reload >/dev/null 2>&1 || true
fi

umask 077
mkdir -p "$STATE_DIR"
temporary_marker="$(mktemp "$STATE_DIR/.xfce-branding.XXXXXX")"
printf '%s\n' '1.0.25' >"$temporary_marker"
mv -f "$temporary_marker" "$STATE_FILE"
\n'"$monitor_base"
            fi
        done < <(xrandr --listmonitors 2>/dev/null | awk 'NR > 1 { print $NF }')
    fi
    [[ -n "$monitor_bases" ]] || return 0
    while IFS= read -r monitor_base; do
        [[ -n "$monitor_base" ]] || continue
        custom_wallpaper=false
        for property in "$monitor_base/workspace0/last-image" "$monitor_base/image-path" "$monitor_base/last-image" "$monitor_base/last-single-image"; do
            current="$(xfconf-query --channel xfce4-desktop --property "$property" 2>/dev/null || true)"
            if [[ -n "$current" && "$current" != "$DEBIAN_DEFAULT" && "$current" != "$BRASIL_WALLPAPER" ]]; then
                custom_wallpaper=true
                break
            fi
        done
        [[ "$custom_wallpaper" == "false" ]] || continue
        for property in image-path last-image last-single-image; do
            current="$(xfconf-query --channel xfce4-desktop --property "$monitor_base/$property" 2>/dev/null || true)"
            if [[ -z "$current" || "$current" == "$DEBIAN_DEFAULT" ]]; then
                xfconf-query --channel xfce4-desktop --property "$monitor_base/$property" --create --type string --set "$BRASIL_WALLPAPER" >/dev/null
                changed=1
            fi
        done
        for property in image-style image-show; do
            current="$(xfconf-query --channel xfce4-desktop --property "$monitor_base/$property" 2>/dev/null || true)"
            if [[ -z "$current" ]]; then
                if [[ "$property" == "image-style" ]]; then
                    xfconf-query --channel xfce4-desktop --property "$monitor_base/$property" --create --type int --set 5 >/dev/null
                else
                    xfconf-query --channel xfce4-desktop --property "$monitor_base/$property" --create --type bool --set true >/dev/null
                fi
                changed=1
            fi
        done
        current="$(xfconf-query --channel xfce4-desktop --property "$monitor_base/workspace0/last-image" 2>/dev/null || true)"
        if [[ -z "$current" || "$current" == "$DEBIAN_DEFAULT" ]]; then
            xfconf-query --channel xfce4-desktop --property "$monitor_base/workspace0/last-image" --create --type string --set "$BRASIL_WALLPAPER" >/dev/null
            changed=1
        fi
        current="$(xfconf-query --channel xfce4-desktop --property "$monitor_base/workspace0/image-style" 2>/dev/null || true)"
        if [[ -z "$current" ]]; then
            xfconf-query --channel xfce4-desktop --property "$monitor_base/workspace0/image-style" --create --type int --set 5 >/dev/null
            changed=1
        fi
        current="$(xfconf-query --channel xfce4-desktop --property "$monitor_base/workspace0/color-style" 2>/dev/null || true)"
        if [[ -z "$current" ]]; then
            xfconf-query --channel xfce4-desktop --property "$monitor_base/workspace0/color-style" --create --type int --set 0 >/dev/null
            changed=1
        fi
    done <<<"$monitor_bases"
    umask 077
    mkdir -p "$STATE_DIR"
    temporary_marker="$(mktemp "$STATE_DIR/.wallpaper.XXXXXX")"
    printf '%s\n' '1.0.1' >"$temporary_marker"
    mv -f "$temporary_marker" "$WALLPAPER_STATE_FILE"
    if [[ "$changed" == "1" ]] && command -v xfdesktop >/dev/null 2>&1; then
        xfdesktop --reload >/dev/null 2>&1 || true
    fi
}
migrate_wallpaper

# The original panel/theme/Thunar migration retains its historic marker.
[[ ! -e "$STATE_FILE" ]] || exit 0

BRASIL_WALLPAPER="/usr/share/backgrounds/brasil-linux/brasil-wallpaper-claro.jpg"
DEBIAN_DEFAULT="/usr/share/images/desktop-base/default"
BRASIL_ICON_THEME="BRASIL"
LEGACY_ICON_THEME="breeze"
changed_desktop=0
changed_panel=0

get_property() {
    local channel="$1"
    local property="$2"
    xfconf-query --channel "$channel" --property "$property" 2>/dev/null || true
}

set_property() {
    local channel="$1"
    local property="$2"
    local type="$3"
    local value="$4"
    xfconf-query --channel "$channel" --property "$property" \
        --create --type "$type" --set "$value" >/dev/null
}

sync_modern_color_scheme() {
    local current_theme
    local current_scheme
    local selector="${BRASIL_THEME_SELECTOR:-/usr/libexec/brasil-linux/brasil-theme-selector}"
    local selected_mode

    command -v gsettings >/dev/null 2>&1 || return 0
    gsettings list-schemas 2>/dev/null | grep -Fxq org.gnome.desktop.interface || return 0

    current_theme="$(get_property xsettings /Net/ThemeName)"
    case "$current_theme" in
    BRASIL-Classico-Escuro) selected_mode=dark ;;
    BRASIL-Classico) selected_mode=light ;;
    *) return 0 ;;
    esac

    current_scheme="$(gsettings get org.gnome.desktop.interface color-scheme 2>/dev/null || true)"
    # Only migrate an untouched schema default. An explicit system preference
    # may have been set independently and is intentionally left unchanged.
    case "$current_scheme" in
    "'default'" | default)
        [[ -x "$selector" ]] || return 0
        "$selector" --theme "$selected_mode" >/dev/null 2>&1
        ;;
    esac
}

set_if_default_or_missing() {
    local channel="$1"
    local property="$2"
    local type="$3"
    local value="$4"
    local old_value

    old_value="$(get_property "$channel" "$property")"
    if [[ -z "$old_value" || "$old_value" == "$DEBIAN_DEFAULT" ]]; then
        set_property "$channel" "$property" "$type" "$value"
        changed_desktop=1
    fi
}

# Synchronize GTK4/Libadwaita and portal-aware applications for the
# currently selected BRASIL theme, but preserve explicit user preferences.
sync_modern_color_scheme

update_gtk_icon_theme_default() {
    local file="$1"
    local directory
    local temporary

    directory="$(dirname "$file")"
    [[ -d "$directory" && ! -L "$directory" ]] || return 0
    [[ -f "$file" && ! -L "$file" ]] || return 0
    grep -Fqx "gtk-icon-theme-name=$LEGACY_ICON_THEME" "$file" || return 0

    temporary="$(mktemp "$directory/.settings.ini.XXXXXX")"
    if ! awk -v old="$LEGACY_ICON_THEME" -v new="$BRASIL_ICON_THEME" '
        {
            if ($0 == "gtk-icon-theme-name=" old) {
                print "gtk-icon-theme-name=" new
                changed = 1
            } else {
                print
            }
        }
        END {
            if (!changed) exit 1
        }
    ' "$file" >"$temporary"; then
        rm -f -- "$temporary"
        return 0
    fi

    chmod --reference="$file" "$temporary"
    mv -f -- "$temporary" "$file"
}

sync_icon_theme() {
    local current_theme
    local current_icon_theme

    current_theme="$(get_property xsettings /Net/ThemeName)"
    case "$current_theme" in
    BRASIL-Classico | BRASIL-Classico-Escuro) ;;
    *) return 0 ;;
    esac

    current_icon_theme="$(get_property xsettings /Net/IconThemeName)"
    # Only replace the former BRASIL factory default (Breeze). A different
    # icon theme is an explicit user choice and must remain untouched.
    case "$current_icon_theme" in
    "" | "$LEGACY_ICON_THEME")
        set_property xsettings /Net/IconThemeName string "$BRASIL_ICON_THEME"
        changed_desktop=1
        update_gtk_icon_theme_default "$CONFIG_HOME/gtk-3.0/settings.ini"
        update_gtk_icon_theme_default "$CONFIG_HOME/gtk-4.0/settings.ini"
        ;;
    *)
        return 0
        ;;
    esac

}

# Apply the overlay to existing BRASIL profiles without replacing custom themes.
sync_icon_theme

# Seed only missing Thunar preferences. Existing user settings are preserved.
while IFS='|' read -r type property value; do
    [[ -n "$type" ]] || continue
    if [[ -z "$(get_property thunar "$property")" ]]; then
        set_property thunar "$property" "$type" "$value"
    fi
done <<'THUNAR_PROPERTIES'
string|/last-view|ThunarDetailsView
string|/last-side-pane|ThunarShortcutsPane
string|/last-location-bar|ThunarLocationButtons
string|/last-details-view-column-order|THUNAR_COLUMN_NAME,THUNAR_COLUMN_SIZE,THUNAR_COLUMN_TYPE,THUNAR_COLUMN_DATE_MODIFIED
string|/last-details-view-visible-columns|THUNAR_COLUMN_NAME,THUNAR_COLUMN_SIZE,THUNAR_COLUMN_TYPE,THUNAR_COLUMN_DATE_MODIFIED
bool|/last-details-view-fixed-columns|false
bool|/last-menubar-visible|true
bool|/last-show-hidden|false
bool|/last-statusbar-visible|true
string|/last-sort-column|THUNAR_COLUMN_NAME
string|/last-sort-order|GTK_SORT_ASCENDING
int|/last-window-width|1024
int|/last-window-height|700
bool|/last-window-maximized|true
int|/last-separator-position|210
bool|/misc-single-click|false
bool|/misc-folders-first|true
bool|/misc-confirm-move-to-trash|true
THUNAR_PROPERTIES

# Migrate the previous factory default to the grouped icon-only tasklist.
old_show_labels="$(get_property xfce4-panel /plugins/plugin-2/show-labels)"
if [[ "$old_show_labels" == "true" ]]; then
    set_property xfce4-panel /plugins/plugin-2/show-labels bool false
    changed_panel=1
fi

# Replace the old Whisker start button only when it is still the factory
# plugin. Existing launcher/custom plugins are left untouched.
old_start_plugin="$(get_property xfce4-panel /plugins/plugin-1)"
if [[ "$old_start_plugin" == "whiskermenu" ]]; then
    set_property xfce4-panel /plugins/plugin-1 string launcher
    xfconf-query --channel xfce4-panel --property /plugins/plugin-1/items \
        --create --type string --set "/usr/share/applications/brasil-start-menu.desktop" --force-array >/dev/null
    changed_panel=1
fi

update_rc_default() {
    local file="$1"
    local key="$2"
    local old_value="$3"
    local new_value="$4"
    local temporary

    [[ -f "$file" && ! -L "$file" ]] || return 0
    grep -Fqx "$key=$old_value" "$file" || return 0

    temporary="$(mktemp "${file}.XXXXXX")"
    if ! awk -v key="$key" -v old="$old_value" -v new="$new_value" '
        {
            prefix = key "="
            if (index($0, prefix) == 1 && substr($0, length(prefix) + 1) == old) {
                print prefix new
                replaced = 1
            } else {
                print
            }
        }
        END {
            if (!replaced) {
                exit 1
            }
        }
    ' "$file" >"$temporary"; then
        rm -f "$temporary"
        return 0
    fi

    chmod --reference="$file" "$temporary"
    mv -f "$temporary" "$file"
    changed_panel=1
}

WHISKER_RC="$CONFIG_HOME/xfce4/panel/whiskermenu-1.rc"
# Carry factory defaults forward through both known package generations.
update_rc_default "$WHISKER_RC" menu-width 640 700
update_rc_default "$WHISKER_RC" menu-width 700 580
update_rc_default "$WHISKER_RC" menu-height 620 560
update_rc_default "$WHISKER_RC" menu-height 560 520

# Discover every monitor already known by Xfconf. Update only untouched
# Debian defaults; any custom image on a monitor/workspace blocks migration
# for that monitor.
monitor_bases="$(
    xfconf-query --channel xfce4-desktop --list 2>/dev/null |
        sed -nE 's#^(/backdrop/screen[0-9]+/monitor[^/]+)/.*#\1#p' |
        sort -u
)"
while IFS= read -r monitor_base; do
    [[ -n "$monitor_base" ]] || continue

    workspace_image="$(get_property xfce4-desktop "$monitor_base/workspace0/last-image")"
    legacy_image_path="$(get_property xfce4-desktop "$monitor_base/image-path")"
    legacy_last_image="$(get_property xfce4-desktop "$monitor_base/last-image")"
    legacy_single_image="$(get_property xfce4-desktop "$monitor_base/last-single-image")"

    custom_wallpaper=false
    for current in "$workspace_image" "$legacy_image_path" "$legacy_last_image" "$legacy_single_image"; do
        if [[ -n "$current" && "$current" != "$DEBIAN_DEFAULT" && "$current" != "$BRASIL_WALLPAPER" ]]; then
            custom_wallpaper=true
            break
        fi
    done
    [[ "$custom_wallpaper" == "false" ]] || continue

    set_if_default_or_missing xfce4-desktop "$monitor_base/image-path" string "$BRASIL_WALLPAPER"
    set_if_default_or_missing xfce4-desktop "$monitor_base/last-image" string "$BRASIL_WALLPAPER"
    set_if_default_or_missing xfce4-desktop "$monitor_base/last-single-image" string "$BRASIL_WALLPAPER"
    set_if_default_or_missing xfce4-desktop "$monitor_base/image-style" int 5
    set_if_default_or_missing xfce4-desktop "$monitor_base/image-show" bool true
    set_if_default_or_missing xfce4-desktop "$monitor_base/workspace0/last-image" string "$BRASIL_WALLPAPER"
    set_if_default_or_missing xfce4-desktop "$monitor_base/workspace0/image-style" int 5
    set_if_default_or_missing xfce4-desktop "$monitor_base/workspace0/color-style" int 0
done <<<"$monitor_bases"

# Set only absent icon preferences. Explicit false/alternate values are
# deliberate user choices and remain untouched.
while IFS='|' read -r type property value; do
    [[ -n "$type" ]] || continue
    if [[ -z "$(get_property xfce4-desktop "$property")" ]]; then
        set_property xfce4-desktop "$property" "$type" "$value"
        changed_desktop=1
    fi
done <<'PROPERTIES'
int|/desktop-icons/style|2
bool|/desktop-icons/file-icons/show-home|true
bool|/desktop-icons/file-icons/show-filesystem|true
bool|/desktop-icons/file-icons/show-removable|true
bool|/desktop-icons/file-icons/show-trash|true
uint|/desktop-icons/icon-size|48
bool|/desktop-icons/use-custom-font-size|true
double|/desktop-icons/font-size|9.0
double|/desktop-icons/tooltip-size|64.0
PROPERTIES

if [[ "$changed_panel" == "1" ]] && command -v xfce4-panel >/dev/null 2>&1; then
    xfce4-panel -r >/dev/null 2>&1 || true
fi
if [[ "$changed_desktop" == "1" ]] && command -v xfdesktop >/dev/null 2>&1; then
    xfdesktop --reload >/dev/null 2>&1 || true
fi

umask 077
mkdir -p "$STATE_DIR"
temporary_marker="$(mktemp "$STATE_DIR/.xfce-branding.XXXXXX")"
printf '%s\n' '1.0.25' >"$temporary_marker"
mv -f "$temporary_marker" "$STATE_FILE"
