#!/usr/bin/env bash
set -Eeuo pipefail

readonly WINDOW_TITLE="Compatibilidade com programas do Windows"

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

if ! command -v wine >/dev/null 2>&1; then
    show_error "O Wine não está instalado. Atualize o BRASIL Linux para instalar o suporte a programas do Windows."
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
