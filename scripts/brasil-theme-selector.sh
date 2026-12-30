#!/usr/bin/env bash
set -Eeuo pipefail

LIGHT_THEME="BRASIL-Classico"
DARK_THEME="BRASIL-Classico-Escuro"

show_error() {
    local message="$1"
    if command -v zenity >/dev/null 2>&1 && [[ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]]; then
        zenity --error --title="Aparência BRASIL Linux" --text="$message" >/dev/null 2>&1 || true
    else
        printf 'Erro: %s\n' "$message" >&2
    fi
}

apply_theme() {
    local theme="$1"
    local label="$2"

    command -v xfconf-query >/dev/null 2>&1 || {
        show_error "Não foi possível localizar o serviço de configurações do XFCE."
        return 1
    }

    if ! xfconf-query --channel xsettings --property /Net/ThemeName \
        --create --type string --set "$theme"; then
        show_error "Não foi possível aplicar o estilo de aplicativos. Verifique se a sessão XFCE está ativa."
        return 1
    fi

    if ! xfconf-query --channel xfwm4 --property /general/theme \
        --create --type string --set "$theme"; then
        show_error "O estilo dos aplicativos foi alterado, mas não foi possível aplicar as bordas das janelas."
        return 1
    fi

    if command -v notify-send >/dev/null 2>&1; then
        notify-send --icon=preferences-desktop-theme "Aparência BRASIL Linux" "Tema $label ativado."
    fi
}

case "${1:-}" in
    --theme)
        [[ "$#" -eq 2 ]] || {
            echo "Uso: $0 --theme light|dark" >&2
            exit 2
        }
        case "$2" in
            light) apply_theme "$LIGHT_THEME" "claro" ;;
            dark) apply_theme "$DARK_THEME" "escuro" ;;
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

        choice="$(zenity --list --radiolist \
            --title="Aparência BRASIL Linux" \
            --text="Escolha o estilo visual do desktop:" \
            --column="Ativar" --column="Tema" \
            TRUE "BRASIL Clássico (Claro)" \
            FALSE "BRASIL Clássico Escuro" \
            --width=440 --height=260)" || exit 0

        case "$choice" in
            "BRASIL Clássico (Claro)") apply_theme "$LIGHT_THEME" "claro" ;;
            "BRASIL Clássico Escuro") apply_theme "$DARK_THEME" "escuro" ;;
            *) exit 0 ;;
        esac
        ;;
    *)
        echo "Uso: $0 [--theme light|dark]" >&2
        exit 2
        ;;
esac
