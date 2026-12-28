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

if [[ "${1:-}" == "--autostart" ]]; then
    AUTOSTART=true
elif [[ "$#" -gt 0 ]]; then
    exit 2
fi

show_error() {
    kdialog --error "$1" --title "BRASIL Linux — Secure Boot" || true
}

show_info() {
    kdialog --msgbox "$1" --title "BRASIL Linux — Secure Boot" || true
}

if ! command -v kdialog >/dev/null 2>&1; then
    exit 0
fi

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

if mokutil --test-key "$CERT" >/dev/null 2>&1; then
    CURRENT_TOP_LEVEL="$(sed -n 's/^[[:space:]]*GRUB_TOP_LEVEL="\([^"]*\)".*/\1/p' /etc/default/grub 2>/dev/null | tail -n 1)"
    if [[ "$CURRENT_TOP_LEVEL" == /boot/vmlinuz-6.18.*-brasil ]]; then
        if [[ "$AUTOSTART" == false ]]; then
            show_info "A chave do BRASIL Linux já está autorizada e o kernel 6.18 está configurado como padrão. O kernel Debian permanece instalado como alternativa de recuperação."
        fi
        exit 0
    fi

    if [[ "$AUTOSTART" == true && -e "$ACTIVATION_DISMISSED" ]]; then
        exit 0
    fi

    if kdialog --yesno "A chave do BRASIL Linux já foi confirmada no firmware.\n\nAgora o kernel 6.18 pode iniciar com o Secure Boot ativo. Deseja torná-lo o padrão do GRUB?\n\nO kernel Debian assinado continuará instalado e disponível para recuperação." \
        --yes-label "Usar kernel 6.18" --no-label "Manter Debian por enquanto" \
        --title "BRASIL Linux — Ativar kernel 6.18"; then
        if pkexec "$ROOT_HELPER" activate; then
            mkdir -p "$STATE_DIR"
            : >"$ACTIVATION_DISMISSED"
            show_info "Configuração concluída. O kernel BRASIL Linux 6.18 será o padrão na próxima inicialização. O kernel Debian continuará disponível no menu avançado do GRUB."
        else
            show_error "Não foi possível atualizar o GRUB. Nenhum kernel foi removido. O Debian continuará como opção de inicialização."
            exit 1
        fi
    elif [[ "$AUTOSTART" == true ]]; then
        mkdir -p "$STATE_DIR"
        : >"$ACTIVATION_DISMISSED"
    fi
    exit 0
fi

if [[ "$AUTOSTART" == true && -e "$ENROLL_OFFERED" ]]; then
    exit 0
fi

if ! kdialog --yesno "O computador está protegido pelo Secure Boot e iniciou usando o kernel Debian assinado.\n\nPara autorizar o kernel BRASIL Linux 6.18, você precisa cadastrar uma chave pública do projeto. O processo é gratuito e exige uma confirmação na tela azul do MokManager durante a próxima reinicialização.\n\nO kernel Debian será mantido como alternativa. O Secure Boot não será desativado.\n\nDeseja preparar o cadastro agora?" \
    --yes-label "Preparar cadastro" --no-label "Agora não" \
    --title "BRASIL Linux — Configurar kernel 6.18"; then
    if [[ "$AUTOSTART" == true ]]; then
        mkdir -p "$STATE_DIR"
        : >"$ENROLL_OFFERED"
    fi
    exit 0
fi

PASSWORD="$(kdialog --password "Crie uma senha temporária de 8 a 16 caracteres, usando somente letras e números.\n\nVocê precisará digitá-la uma única vez na tela azul do MokManager após reiniciar." \
    --title "BRASIL Linux — Senha temporária")" || exit 0

if [[ ! "$PASSWORD" =~ ^[A-Za-z0-9]{8,16}$ ]]; then
    unset PASSWORD
    show_error "Use de 8 a 16 caracteres, somente letras sem acento e números. Essa senha é temporária e será usada apenas para confirmar o cadastro no MokManager."
    exit 1
fi

RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
if [[ ! -d "$RUNTIME_DIR" || "$(stat -c '%u' "$RUNTIME_DIR")" != "$(id -u)" ]]; then
    unset PASSWORD
    show_error "Não foi possível acessar com segurança a pasta temporária desta sessão."
    exit 1
fi

HASH_FILE="$(mktemp "$RUNTIME_DIR/brasil-linux-mok.XXXXXX")"
cleanup() {
    rm -f -- "$HASH_FILE"
    unset PASSWORD PASSWORD_HASH SALT
}
trap cleanup EXIT

SALT="$(openssl rand -hex 8)"
PASSWORD_HASH="$(printf '%s' "$PASSWORD" | openssl passwd -6 -salt "$SALT" -stdin)"
unset PASSWORD

if [[ ! "$PASSWORD_HASH" =~ ^\$6\$[A-Za-z0-9./]{1,16}\$[A-Za-z0-9./]{86}$ ]]; then
    show_error "Não foi possível preparar a senha temporária com segurança."
    exit 1
fi

printf '%s\n' "$PASSWORD_HASH" >"$HASH_FILE"
chmod 0600 "$HASH_FILE"

if ! pkexec "$ROOT_HELPER" enroll "$HASH_FILE"; then
    show_error "O pedido de cadastro não foi concluído. Nenhuma alteração foi feita no Secure Boot. Você pode abrir este assistente novamente para tentar de novo."
    exit 1
fi

mkdir -p "$STATE_DIR"
: >"$ENROLL_OFFERED"
show_info "Pedido preparado com sucesso.\n\nAgora reinicie o computador. Na tela azul do MokManager:\n\n1. Escolha Enroll MOK.\n2. Escolha Continue.\n3. Confirme Yes.\n4. Digite a senha temporária que acabou de criar.\n5. Escolha Reboot.\n\nDepois que o sistema iniciar, o assistente verificará o cadastro. Só então oferecerá ativar o kernel BRASIL Linux 6.18 como padrão. O kernel Debian continuará disponível para recuperação."
