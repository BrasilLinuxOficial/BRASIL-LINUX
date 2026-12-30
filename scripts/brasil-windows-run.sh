#!/usr/bin/env bash
set -Eeuo pipefail

readonly WINDOW_TITLE="Compatibilidade com programas do Windows"
readonly INSTALL_HELPER="/usr/libexec/brasil-linux/install-wine-support"

show_error() {
    local message="$1"
    zenity --error --title="$WINDOW_TITLE" --width=480 --text="$message" >/dev/null 2>&1 || true
}

if [[ "$#" -ne 1 ]]; then
    show_error "Selecione um único arquivo .exe ou .msi para executar."
    exit 2
fi

if ! command -v zenity >/dev/null 2>&1; then
    printf '%s\n' "O componente gráfico Zenity não está disponível." >&2
    exit 127
fi

if ! file_path="$(realpath -e -- "$1" 2>/dev/null)" || [[ ! -f "$file_path" || ! -r "$file_path" ]]; then
    show_error "O arquivo selecionado não existe ou não pode ser lido."
    exit 1
fi

case "${file_path,,}" in
*.exe)
    wine_command=(wine "$file_path")
    ;;
*.msi)
    wine_command=(wine msiexec /i "$file_path")
    ;;
*)
    show_error "Formato não reconhecido. Selecione um arquivo .exe ou .msi."
    exit 2
    ;;
esac

if ! command -v wine >/dev/null 2>&1; then
    if ! zenity --question \
        --title="$WINDOW_TITLE" \
        --width=540 \
        --ok-label="Instalar compatibilidade" \
        --cancel-label="Agora não" \
        --text="Para abrir programas do Windows, o BRASIL Linux precisa instalar o Wine pelos repositórios oficiais do Debian. Esse componente ocupa bastante espaço no disco e exige autorização de administrador. Deseja instalar agora?"; then
        exit 0
    fi

    if ! command -v pkexec >/dev/null 2>&1 || [[ ! -x "$INSTALL_HELPER" ]]; then
        show_error "A instalação gráfica do suporte ao Windows não está disponível nesta sessão. Verifique se o agente de autorização do sistema está ativo."
        exit 127
    fi

    cache_root="${XDG_CACHE_HOME:-$HOME/.cache}/brasil-linux/windows-compat"
    umask 077
    mkdir -p -- "$cache_root"
    install_log="$(mktemp --tmpdir="$cache_root" 'wine-install.XXXXXX.log')"

    install_wine_support() {
        printf '%s\n' "# Solicitando autorização e instalando os pacotes oficiais do Debian..."
        if pkexec "$INSTALL_HELPER" >>"$install_log" 2>&1; then
            printf '%s\n' "# Compatibilidade instalada."
            printf '%s\n' "100"
        else
            status=$?
            printf '%s\n' "# A instalação não foi concluída."
            printf '%s\n' "100"
            return "$status"
        fi
    }

    if install_wine_support |
        zenity --progress \
            --title="Instalando compatibilidade com Windows" \
            --text="A instalação pode levar alguns minutos e requer autorização de administrador." \
            --pulsate \
            --no-cancel \
            --auto-close \
            --percentage=0 >/dev/null 2>&1; then
        rm -f -- "$install_log"
    else
        status=$?
        show_error "Não foi possível instalar o Wine. Confira os detalhes técnicos na próxima janela."
        if [[ -s "$install_log" ]]; then
            zenity --text-info \
                --title="Detalhes da instalação do Wine" \
                --filename="$install_log" \
                --width=760 \
                --height=480 >/dev/null 2>&1 || true
        fi
        exit "$status"
    fi

    if ! command -v wine >/dev/null 2>&1; then
        show_error "O instalador terminou, mas o comando Wine não foi encontrado. Atualize as listas do APT e tente novamente."
        exit 127
    fi
fi

if ! zenity --question \
    --title="$WINDOW_TITLE" \
    --width=520 \
    --ok-label="Executar" \
    --cancel-label="Cancelar" \
    --text="O BRASIL Linux tentará abrir este programa usando o Wine.\n\nExecute somente arquivos de fontes em que você confia. Um programa Windows executado pelo Wine pode acessar seus arquivos pessoais; o Wine não é uma caixa de isolamento (sandbox).\n\nDeseja continuar?"; then
    exit 0
fi

cache_root="${XDG_CACHE_HOME:-$HOME/.cache}/brasil-linux/windows-compat"
umask 077
mkdir -p -- "$cache_root"
log_file="$(mktemp --tmpdir="$cache_root" 'wine-run.XXXXXX.log')"

if WINEDEBUG=-all "${wine_command[@]}" >"$log_file" 2>&1; then
    rm -f -- "$log_file"
    exit 0
else
    status=$?
    show_error "O programa não conseguiu iniciar. Isso pode ocorrer por incompatibilidade ou por componentes ausentes. Os detalhes técnicos serão exibidos em seguida."
    if [[ -s "$log_file" ]]; then
        zenity --text-info \
            --title="Detalhes da execução do programa Windows" \
            --filename="$log_file" \
            --width=760 \
            --height=480 >/dev/null 2>&1 || true
    fi
    exit "$status"
fi
