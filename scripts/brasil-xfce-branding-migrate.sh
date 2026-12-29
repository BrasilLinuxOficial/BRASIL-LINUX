#!/usr/bin/env bash
set -Eeuo pipefail

# Apply only the presentation defaults introduced by BRASIL Clássico 1.0.9.
# Existing settings are changed only when they still equal the old package
# defaults; unrelated and user-customized values are left untouched.

if [[ -z "${HOME:-}" || ! -d "$HOME" ]]; then
    exit 0
fi

CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"
STATE_DIR="$STATE_HOME/brasil-linux"
STATE_FILE="$STATE_DIR/xfce-branding-1.0.9"
[[ ! -e "$STATE_FILE" ]] || exit 0

command -v xfconf-query >/dev/null 2>&1 || exit 0

changed=0
old_show_labels="$(xfconf-query -c xfce4-panel -p /plugins/plugin-2/show-labels 2>/dev/null || true)"
if [[ "$old_show_labels" == "false" ]]; then
    xfconf-query -c xfce4-panel -p /plugins/plugin-2/show-labels -s true >/dev/null
    changed=1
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
    changed=1
}

WHISKER_RC="$CONFIG_HOME/xfce4/panel/whiskermenu-1.rc"
update_rc_default "$WHISKER_RC" menu-width 640 700
update_rc_default "$WHISKER_RC" menu-height 620 560

if [[ "$changed" -eq 1 ]] && command -v xfce4-panel >/dev/null 2>&1; then
    # Reload once, after the current session has received the new defaults.
    xfce4-panel -r >/dev/null 2>&1 || true
fi

umask 077
mkdir -p "$STATE_DIR"
temporary_marker="$(mktemp "$STATE_DIR/.xfce-branding.XXXXXX")"
printf '%s\n' '1.0.9' >"$temporary_marker"
mv -f "$temporary_marker" "$STATE_FILE"
