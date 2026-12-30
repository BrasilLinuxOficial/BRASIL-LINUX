#!/usr/bin/env bash
set -Eeuo pipefail

LIGHT_THEME="BRASIL-Classico"
DARK_THEME="BRASIL-Classico-Escuro"
GNOME_INTERFACE_SCHEMA="org.gnome.desktop.interface"

show_error() {
    local message="$1"
    if command -v zenity >/dev/null 2>&1 && [[ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]]; then
        zenity --error --title="Aparência BRASIL Linux" --text="$message" >/dev/null 2>&1 || true
    else
        printf 'Erro: %s\n' "$message" >&2
    fi
}

check_system_appearance_support() {
    command -v xfconf-query >/dev/null 2>&1 || {
        show_error "O serviço de configurações do XFCE não está disponível."
        return 1
    }
    command -v gsettings >/dev/null 2>&1 || {
        show_error "O suporte a preferências modernas de aparência não está instalado. Atualize o pacote brasil-xfce-branding."
        return 1
    }
    gsettings list-schemas 2>/dev/null | grep -Fxq "$GNOME_INTERFACE_SCHEMA" || {
        show_error "O esquema de aparência do desktop não está disponível."
        return 1
    }

    local key
    for key in gtk-theme color-scheme; do
        if [[ "$(gsettings writable "$GNOME_INTERFACE_SCHEMA" "$key" 2>/dev/null || true)" != true ]]; then
            show_error "A preferência de aparência '$key' não está disponível para esta sessão."
            return 1
        fi
    done
}

set_gsettings_string() {
    local key="$1"
    local value="$2"
    local expected="'$value'"
    local actual

    if ! gsettings set "$GNOME_INTERFACE_SCHEMA" "$key" "$expected"; then
        show_error "Não foi possível atualizar a preferência global '$key'."
        return 1
    fi

    actual="$(gsettings get "$GNOME_INTERFACE_SCHEMA" "$key" 2>/dev/null || true)"
    [[ "$actual" == "$expected" ]] || {
        show_error "A preferência global '$key' não confirmou o valor solicitado."
        return 1
    }
}

update_gtk_settings_file() {
    local gtk_version="$1"
    local theme="$2"
    local prefer_dark="$3"
    local include_theme="$4"
    local config_dir="${XDG_CONFIG_HOME:-$HOME/.config}/$gtk_version"
    local config_file="$config_dir/settings.ini"
    local source_file="/dev/null"
    local temporary

    [[ ! -L "$config_dir" ]] || {
        show_error "A pasta pessoal $gtk_version é um link simbólico; por segurança, não foi alterada."
        return 1
    }
    [[ ! -L "$config_file" ]] || {
        show_error "O arquivo pessoal $gtk_version/settings.ini é um link simbólico; por segurança, não foi alterado."
        return 1
    }
    if [[ -e "$config_file" && ! -f "$config_file" ]]; then
        show_error "O arquivo $gtk_version/settings.ini não é um arquivo regular."
        return 1
    fi

    if [[ ! -d "$config_dir" ]]; then
        install -d -m 0700 "$config_dir"
    fi
    [[ ! -f "$config_file" ]] || source_file="$config_file"
    temporary="$(mktemp "$config_dir/.settings.ini.XXXXXX")"

    if ! awk -v theme="$theme" -v prefer_dark="$prefer_dark" -v include_theme="$include_theme" '
        function write_missing() {
            if (include_theme == "true" && !theme_seen) {
                print "gtk-theme-name=" theme
                theme_seen = 1
            }
            if (!dark_seen) {
                print "gtk-application-prefer-dark-theme=" prefer_dark
                dark_seen = 1
            }
        }
        BEGIN {
            in_settings = 0
            found_settings = 0
            theme_seen = 0
            dark_seen = 0
        }
        index($0, "[Settings]") == 1 {
            if (in_settings) write_missing()
            in_settings = 1
            found_settings = 1
            print
            next
        }
        substr($0, 1, 1) == "[" {
            if (in_settings) {
                write_missing()
                in_settings = 0
            }
            print
            next
        }
        {
            if (in_settings && include_theme == "true" && $0 ~ /^[[:space:]]*gtk-theme-name[[:space:]]*=/) {
                if (!theme_seen) print "gtk-theme-name=" theme
                theme_seen = 1
                next
            }
            if (in_settings && $0 ~ /^[[:space:]]*gtk-application-prefer-dark-theme[[:space:]]*=/) {
                if (!dark_seen) print "gtk-application-prefer-dark-theme=" prefer_dark
                dark_seen = 1
                next
            }
            print
        }
        END {
            if (in_settings) write_missing()
            else if (!found_settings) {
                print "[Settings]"
                write_missing()
            }
        }
    ' "$source_file" >"$temporary"; then
        rm -f -- "$temporary"
        show_error "Não foi possível atualizar as preferências de $gtk_version."
        return 1
    fi

    if [[ -f "$config_file" ]]; then
        chmod --reference="$config_file" "$temporary"
    else
        chmod 0600 "$temporary"
    fi
    mv -f -- "$temporary" "$config_file"
}

update_gtk_preferences() {
    local theme="$1"
    local prefer_dark="$2"

    # GTK 3 uses the selected BRASIL CSS theme. GTK 4 receives the dark
    # preference as a fallback; Libadwaita follows the system color-scheme
    # exposed through the XDG Settings portal.
    update_gtk_settings_file gtk-3.0 "$theme" "$prefer_dark" true
    update_gtk_settings_file gtk-4.0 "$theme" "$prefer_dark" false
}

apply_theme() {
    local theme="$1"
    local label="$2"
    local prefer_dark="$3"
    local color_scheme="prefer-light"

    check_system_appearance_support || return 1

    if [[ "$prefer_dark" == true ]]; then
        color_scheme="prefer-dark"
    fi

    update_gtk_preferences "$theme" "$prefer_dark" || return 1

    if ! xfconf-query --channel xsettings --property /Net/ThemeName \
        --create --type string --set "$theme"; then
        show_error "Não foi possível aplicar o estilo de aplicativos GTK."
        return 1
    fi

    if ! xfconf-query --channel xfwm4 --property /general/theme \
        --create --type string --set "$theme"; then
        show_error "O estilo dos aplicativos mudou, mas não foi possível aplicar as bordas das janelas."
        return 1
    fi

    # Keep GSettings in sync with Xfconf. GTK4/Libadwaita, Electron and other
    # portal-aware applications read the system color preference here rather
    # than listening directly to XFCE's XSettings channel.
    set_gsettings_string gtk-theme "$theme" || return 1
    set_gsettings_string color-scheme "$color_scheme" || return 1

    if command -v notify-send >/dev/null 2>&1; then
        notify-send --icon=preferences-desktop-theme "Aparência BRASIL Linux" \
            "Tema $label ativado para GTK e aplicativos compatíveis com o modo de cor do sistema."
    fi
}

case "${1:-}" in
--theme)
    [[ "$#" -eq 2 ]] || {
        echo "Uso: $0 --theme light|dark" >&2
        exit 2
    }
    case "$2" in
    light) apply_theme "$LIGHT_THEME" "claro" false ;;
    dark) apply_theme "$DARK_THEME" "escuro" true ;;
    *)
        echo "Tema inválido: $2. Use light ou dark." >&2
        exit 2
        ;;
    esac
    ;;
"")
    command -v zenity >/dev/null 2>&1 || {
        echo "O seletor gráfico requer o Zenity." >&2
        exit 1
    }
    [[ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]] || {
        echo "O seletor precisa ser executado dentro de uma sessão gráfica XFCE." >&2
        exit 1
    }

    current_theme="$(xfconf-query --channel xsettings --property /Net/ThemeName 2>/dev/null || true)"
    light_selected=TRUE
    dark_selected=FALSE
    if [[ "$current_theme" == "$DARK_THEME" ]]; then
        light_selected=FALSE
        dark_selected=TRUE
    fi

    choice="$(zenity --list --radiolist \
        --title="Aparência BRASIL Linux" \
        --text="Escolha o estilo visual do desktop:" \
        --column="Ativar" --column="Tema" \
        "$light_selected" "BRASIL Clássico (Claro)" \
        "$dark_selected" "BRASIL Clássico Escuro" \
        --print-column=2 --width=440 --height=260)" || exit 0

    case "$choice" in
    "BRASIL Clássico (Claro)") apply_theme "$LIGHT_THEME" "claro" false ;;
    "BRASIL Clássico Escuro") apply_theme "$DARK_THEME" "escuro" true ;;
    *) exit 0 ;;
    esac
    ;;
*)
    echo "Uso: $0 [--theme light|dark]" >&2
    exit 2
    ;;
esac
