#!/usr/bin/env bash
set -Eeuo pipefail
umask 077
export PATH="/usr/sbin:/usr/bin:/sbin:/bin"
export LC_ALL=C

CERT="/usr/share/keyrings/brasil-linux-kernel-mok.der"
GRUB_DEFAULT="/etc/default/grub"

fail() {
    printf 'BRASIL Linux Secure Boot: %s\n' "$*" >&2
    exit 1
}

mok_key_is_enrolled() {
    local result
    result="$(mokutil --test-key "$CERT" 2>&1)" || return 1
    grep -Fq 'is already enrolled' <<<"$result"
}

[[ "$EUID" -eq 0 ]] || fail "Esta operação precisa de autorização administrativa."
[[ -s "$CERT" && -f "$CERT" && ! -L "$CERT" ]] || fail "Certificado público MOK ausente ou inválido."
openssl x509 -inform DER -in "$CERT" -noout >/dev/null 2>&1 || fail "O certificado público MOK não é um X.509 DER válido."

SB_STATE="$(mokutil --sb-state 2>&1)" || fail "Não foi possível consultar o Secure Boot no firmware."
grep -Fq "SecureBoot enabled" <<<"$SB_STATE" || fail "O Secure Boot não está ativo. Nenhuma configuração foi alterada."

case "${1:-}" in
enroll)
    [[ "$#" -eq 1 ]] || fail "Argumentos inválidos para o cadastro da chave."
    [[ "${PKEXEC_UID:-}" =~ ^[0-9]+$ ]] || fail "Não foi possível identificar o usuário que autorizou a operação."

    PASSWORD_HASH="$(cat)"
    [[ "$PASSWORD_HASH" =~ ^\$6\$[A-Za-z0-9./]{1,16}\$[A-Za-z0-9./]{86}$ ]] ||
        fail "O hash recebido não está no formato SHA-512 crypt esperado."

    if mok_key_is_enrolled; then
        fail "A chave do BRASIL Linux já está cadastrada."
    fi

    ROOT_HASH="$(mktemp /run/brasil-linux-mok-hash.XXXXXX)"
    cleanup() {
        rm -f -- "$ROOT_HASH"
        unset PASSWORD_HASH
    }
    trap cleanup EXIT
    printf '%s\n' "$PASSWORD_HASH" >"$ROOT_HASH"
    chmod 0600 "$ROOT_HASH"
    unset PASSWORD_HASH

    mokutil --import "$CERT" --hash-file "$ROOT_HASH"
    printf '%s\n' "Pedido MOK criado. A confirmação final será feita pelo usuário no MokManager."
    ;;

activate)
    [[ "$#" -eq 1 ]] || fail "Argumentos inválidos para ativar o kernel."
    mok_key_is_enrolled ||
        fail "O firmware ainda não confirmou a chave BRASIL Linux. O kernel Debian continuará como padrão."

    [[ -f "$GRUB_DEFAULT" && ! -L "$GRUB_DEFAULT" ]] ||
        fail "O arquivo /etc/default/grub não é um arquivo regular."

    KERNEL_IMAGE="$(find /boot -maxdepth 1 -type f -name 'vmlinuz-6.18.*-brasil' -print | sort -V | tail -n 1)"
    [[ -n "$KERNEL_IMAGE" && -s "$KERNEL_IMAGE" ]] ||
        fail "Nenhuma imagem BRASIL Linux 6.18 foi encontrada."
    KERNEL_RELEASE="${KERNEL_IMAGE##*/vmlinuz-}"
    [[ -s "/boot/initrd.img-$KERNEL_RELEASE" ]] ||
        fail "O initramfs correspondente ao kernel $KERNEL_RELEASE está ausente."

    EXPECTED_TOP_LEVEL="/boot/vmlinuz-$KERNEL_RELEASE"
    if grep -Fqx "GRUB_TOP_LEVEL=\"$EXPECTED_TOP_LEVEL\"" "$GRUB_DEFAULT"; then
        printf '%s\n' "O kernel BRASIL Linux 6.18 já está configurado como padrão."
        exit 0
    fi

    BACKUP="$(mktemp /etc/default/grub.brasil-mok.XXXXXX)"
    cp -a "$GRUB_DEFAULT" "$BACKUP"
    sed -i '/^[[:space:]]*GRUB_TOP_LEVEL=/d' "$GRUB_DEFAULT"
    printf '\n# Prefer the MOK-authorized BRASIL Linux kernel; Debian remains installed as fallback.\nGRUB_TOP_LEVEL="%s"\n' \
        "$EXPECTED_TOP_LEVEL" >>"$GRUB_DEFAULT"

    if ! update-grub; then
        cp -a "$BACKUP" "$GRUB_DEFAULT"
        rm -f "$BACKUP"
        update-grub >/dev/null 2>&1 || true
        fail "Não foi possível gerar o menu do GRUB. A configuração anterior foi restaurada."
    fi

    rm -f "$BACKUP"
    printf '%s\n' "Kernel BRASIL Linux $KERNEL_RELEASE selecionado como padrão. O kernel Debian foi mantido como fallback."
    ;;

*)
    fail "Ação desconhecida."
    ;;
esac
