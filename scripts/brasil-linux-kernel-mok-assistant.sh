#!/usr/bin/env bash
set -Eeuo pipefail
umask 077
export LC_ALL=C

CERT="/usr/share/keyrings/brasil-linux-kernel-mok.der"
ROOT_HELPER="/usr/libexec/brasil-linux-kernel-mok"
STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"
STATE_DIR="$STATE_HOME/brasil-linux"
ENROLL_OFFERED="$STATE_DIR/kernel-mok-enrollment-offered"
ACTIVATION_DISMISSED="$STATE_DIR/kernel-mok-activation-dismissed"
AUTOSTART=false

mok_key_is_enrolled() {
    local result
    result="$(mokutil --test-key "$CERT" 2>&1)" || return 1
    grep -Fq 'is already enrolled' <<<"$result"
}

if [[ "${1:-}" == "--autostart" ]]; then
    AUTOSTART=true
elif [[ "$#" -gt 0 ]]; then
    exit 2
fi

TITLE="BRASIL Linux — Secure Boot"

if command -v kdialog >/dev/null 2>&1; then
    DIALOG_BACKEND=kdialog
elif command -v zenity >/dev/null 2>&1; then
    DIALOG_BACKEND=zenity
else
    exit 0
fi

format_message() {
    printf '%b' "$1"
}

show_error() {
    case "$DIALOG_BACKEND" in
    kdialog) kdialog --error "$1" --title "$TITLE" || true ;;
    zenity) zenity --error --text="$(format_message "$1")" --title="$TITLE" >/dev/null 2>&1 || true ;;
    esac
}

show_info() {
    case "$DIALOG_BACKEND" in
    kdialog) kdialog --msgbox "$1" --title "$TITLE" || true ;;
    zenity) zenity --info --text="$(format_message "$1")" --title="$TITLE" >/dev/null 2>&1 || true ;;
    esac
}

ask_yes_no() {
    local message="$1"
    local yes_label="$2"
    local no_label="$3"
    local title="$4"

    case "$DIALOG_BACKEND" in
    kdialog)
        kdialog --yesno "$message" --yes-label "$yes_label" --no-label "$no_label" --title "$title"
        ;;
    zenity)
        zenity --question --text="$(format_message "$message")" \
            --ok-label="$yes_label" --cancel-label="$no_label" --title="$title" >/dev/null 2>&1
        ;;
    esac
}

ask_password() {
    case "$DIALOG_BACKEND" in
    kdialog) kdialog --password "$1" --title "$2" ;;
    zenity) zenity --password --text="$(format_message "$1")" --title="$2" ;;
    esac
}

if [[ ! -s "$CERT" || -L "$CERT" ]]; then
    if [[ "$AUTOSTART" == false ]]; then
        show_error "O certificado público do kernel BRASIL Linux não está instalado. Reinstale o pacote brasil-linux-kernel-mok."
    fi
    exit 1
fi

# The package is also present in the Live system. Only request enrollment
# after Calamares has installed the OS onto the computer.
if grep -qw 'boot=live' /proc/cmdline 2>/dev/null; then
    if [[ "$AUTOSTART" == false ]]; then
        show_info "O cadastro do kernel 6.18 será oferecido depois que você instalar o BRASIL Linux no computador e iniciar o sistema instalado."
    fi
    exit 0
fi

if ! command -v mokutil >/dev/null 2>&1 || ! command -v openssl >/dev/null 2>&1 ||
    ! command -v pkexec >/dev/null 2>&1; then
    if [[ "$AUTOSTART" == false ]]; then
        show_error "Faltam componentes do Debian necessários para configurar o Secure Boot. Verifique as atualizações do sistema."
    fi
    exit 1
fi

SB_STATE="$(mokutil --sb-state 2>&1 || true)"
if ! grep -Fq "SecureBoot enabled" <<<"$SB_STATE"; then
    if [[ "$AUTOSTART" == false ]]; then
        show_info "O Secure Boot não está ativo ou o firmware não disponibilizou seu estado. O BRASIL Linux não vai alterar essa configuração. Nenhuma chave foi cadastrada e o kernel Debian continuará como padrão."
    fi
    exit 0
fi

if mok_key_is_enrolled; then
    LATEST_KERNEL_IMAGE="$(
        find /boot -maxdepth 1 -type f -name 'vmlinuz-6.18.*-brasil' -print |
            sort -V |
            while IFS= read -r image; do
                release="${image##*/vmlinuz-}"
                [[ -s "/boot/initrd.img-$release" ]] || continue
                printf '%s\n' "$image"
            done |
            tail -n 1
    )"
    if [[ -z "$LATEST_KERNEL_IMAGE" || ! -s "$LATEST_KERNEL_IMAGE" ]]; then
        if [[ "$AUTOSTART" == false ]]; then
            show_info "A chave do BRASIL Linux já está autorizada, mas nenhuma imagem do kernel 6.18 foi encontrada em /boot. Instale ou atualize o pacote linux-brasil-6.18 para continuar."
        fi
        exit 0
    fi

    LATEST_KERNEL_RELEASE="${LATEST_KERNEL_IMAGE##*/vmlinuz-}"
    CURRENT_TOP_LEVEL="$(sed -n 's/^[[:space:]]*GRUB_TOP_LEVEL="\([^"]*\)".*/\1/p' /etc/default/grub 2>/dev/null | tail -n 1)"
    if [[ "$CURRENT_TOP_LEVEL" == "$LATEST_KERNEL_IMAGE" ]]; then
        if [[ "$AUTOSTART" == false ]]; then
            show_info "A chave do BRASIL Linux já está autorizada e o kernel BRASIL Linux $LATEST_KERNEL_RELEASE está configurado como padrão. O kernel Debian permanece instalado como alternativa de recuperação."
        fi
        exit 0
    fi

    if [[ "$AUTOSTART" == true && -f "$ACTIVATION_DISMISSED" ]] &&
        [[ "$(cat "$ACTIVATION_DISMISSED")" == "$LATEST_KERNEL_IMAGE" ]]; then
        exit 0
    fi

    if ask_yes_no "A chave do BRASIL Linux já foi confirmada no firmware.\n\nA versão mais recente instalada, $LATEST_KERNEL_RELEASE, pode iniciar com o Secure Boot ativo. Deseja torná-la o padrão do GRUB?\n\nO kernel Debian assinado continuará instalado e disponível para recuperação." \
        "Usar kernel 6.18" "Manter configuração atual" "BRASIL Linux — Atualizar kernel padrão"; then
        if pkexec "$ROOT_HELPER" activate; then
            mkdir -p "$STATE_DIR"
            printf '%s\n' "$LATEST_KERNEL_IMAGE" >"$ACTIVATION_DISMISSED"
            show_info "Configuração concluída. O kernel BRASIL Linux $LATEST_KERNEL_RELEASE será o padrão na próxima inicialização. O kernel Debian continuará disponível no menu avançado do GRUB."
        else
            show_error "Não foi possível atualizar o GRUB. Nenhum kernel foi removido. O Debian continuará como opção de inicialização."
            exit 1
        fi
    elif [[ "$AUTOSTART" == true ]]; then
        mkdir -p "$STATE_DIR"
        printf '%s\n' "$LATEST_KERNEL_IMAGE" >"$ACTIVATION_DISMISSED"
    fi
    exit 0
fi
if [[ "$AUTOSTART" == true && -e "$ENROLL_OFFERED" ]]; then
    exit 0
fi

if ! ask_yes_no "O computador está protegido pelo Secure Boot e iniciou usando o kernel Debian assinado.\n\nPara autorizar o kernel BRASIL Linux 6.18, você precisa cadastrar uma chave pública do projeto. O processo é gratuito e exige uma confirmação na tela azul do MokManager durante a próxima reinicialização.\n\nO kernel Debian será mantido como alternativa. O Secure Boot não será desativado.\n\nDeseja preparar o cadastro agora?" \
    "Preparar cadastro" "Agora não" "BRASIL Linux — Configurar kernel 6.18"; then
    if [[ "$AUTOSTART" == true ]]; then
        mkdir -p "$STATE_DIR"
        : >"$ENROLL_OFFERED"
    fi
    exit 0
fi

PASSWORD="$(ask_password "Crie uma senha temporária de 8 a 16 dígitos, usando somente números de 0 a 9.\n\nNa tela azul do MokManager, os caracteres digitados não aparecem. Digite a senha inteira e pressione Enter." \
    "BRASIL Linux — Senha temporária")" || exit 0

if [[ ! "$PASSWORD" =~ ^[0-9]{8,16}$ ]]; then
    unset PASSWORD
    show_error "Use uma senha temporária de 8 a 16 dígitos, somente números de 0 a 9. No MokManager, a senha não aparece na tela enquanto você digita."
    exit 1
fi

SALT="$(openssl rand -hex 8)"
PASSWORD_HASH="$(printf '%s' "$PASSWORD" | openssl passwd -6 -salt "$SALT" -stdin)"
unset PASSWORD

if [[ ! "$PASSWORD_HASH" =~ ^\$6\$[A-Za-z0-9./]{1,16}\$[A-Za-z0-9./]{86}$ ]]; then
    unset PASSWORD_HASH SALT
    show_error "Não foi possível preparar a senha temporária com segurança."
    exit 1
fi

# Send only the derived hash through the authorization process' standard
# input. This avoids creating a user-owned file that a privileged helper
# would have to reopen later.
if ! printf '%s\n' "$PASSWORD_HASH" | pkexec "$ROOT_HELPER" enroll; then
    unset PASSWORD_HASH SALT
    show_error "O pedido de cadastro não foi concluído. Nenhuma alteração foi feita no Secure Boot. Você pode abrir este assistente novamente para tentar de novo."
    exit 1
fi
unset PASSWORD_HASH SALT

mkdir -p "$STATE_DIR"
: >"$ENROLL_OFFERED"
show_info "Pedido preparado com sucesso.\n\nAgora reinicie o computador. Na tela azul do MokManager:\n\n1. Escolha Enroll MOK.\n2. Escolha Continue.\n3. Confirme Yes.\n4. Digite a senha temporária numérica. O MokManager não mostra caracteres nem asteriscos enquanto você digita; informe a senha inteira e pressione Enter.\n5. Escolha Reboot.\n\nDepois que o sistema iniciar, o assistente verificará o cadastro. Só então oferecerá ativar o kernel BRASIL Linux 6.18 como padrão. O kernel Debian continuará disponível para recuperação."
