#!/usr/bin/env bash
set -Eeuo pipefail
umask 022
export PATH="/usr/sbin:/usr/bin:/sbin:/bin"
export LC_ALL=C

BOOT_DIR="${BRASIL_GRUB_BOOT_DIR:-/boot}"
GRUB_DEFAULT="${BRASIL_GRUB_DEFAULT_FILE:-/etc/default/grub}"
MOK_CERT="${BRASIL_GRUB_MOK_CERT:-/usr/share/keyrings/brasil-linux-kernel-mok.der}"
MOKUTIL="${BRASIL_GRUB_MOKUTIL:-/usr/bin/mokutil}"
UPDATE_GRUB="${BRASIL_GRUB_UPDATE_COMMAND:-/usr/sbin/update-grub}"
GRUB_CONFIG_CHANGED=false

fail() {
    printf 'BRASIL Linux GRUB: %s\n' "$*" >&2
    exit 1
}

find_latest_kernel_image() {
    local boot_dir="$1"
    local pattern="$2"
    local image release

    [[ -d "$boot_dir" ]] || return 0

    find "$boot_dir" -maxdepth 1 -type f -name "$pattern" -print |
        LC_ALL=C sort -V |
        while IFS= read -r image; do
            release="${image##*/vmlinuz-}"
            [[ -s "$boot_dir/initrd.img-$release" ]] || continue
            printf '%s\n' "$image"
        done |
        tail -n 1
}

mok_key_is_enrolled_for_secure_boot() {
    local secure_boot_state enrolled_state

    [[ -x "$MOKUTIL" && -s "$MOK_CERT" && -f "$MOK_CERT" && ! -L "$MOK_CERT" ]] || return 1

    secure_boot_state="$("$MOKUTIL" --sb-state 2>&1)" || return 1
    grep -Fq 'SecureBoot enabled' <<<"$secure_boot_state" || return 1

    enrolled_state="$("$MOKUTIL" --test-key "$MOK_CERT" 2>&1 || true)"
    grep -Fq 'is already enrolled' <<<"$enrolled_state"
}

select_default_kernel_image() {
    local image=""

    # The upstream BRASIL kernel is booted by default only after firmware
    # Secure Boot is enabled and the project's signing key is enrolled.
    if mok_key_is_enrolled_for_secure_boot; then
        image="$(find_latest_kernel_image "$BOOT_DIR" 'vmlinuz-6.18.*-brasil')"
    fi

    # Before MOK enrollment, keep the newest Debian-signed amd64 kernel first.
    if [[ -z "$image" ]]; then
        image="$(find_latest_kernel_image "$BOOT_DIR" 'vmlinuz-*-amd64')"
    fi

    [[ -n "$image" ]] || return 1
    printf '%s\n' "$image"
}

write_grub_top_level() {
    local expected_image="$1"
    local current_image temporary_file

    current_image="$(
        sed -n 's/^[[:space:]]*GRUB_TOP_LEVEL="\([^"]*\)"[[:space:]]*$/\1/p' "$GRUB_DEFAULT" |
            tail -n 1
    )"
    if [[ "$current_image" == "$expected_image" ]]; then
        GRUB_CONFIG_CHANGED=false
        return 0
    fi

    temporary_file="$(mktemp "${GRUB_DEFAULT}.brasil.XXXXXX")"
    if ! sed '/^[[:space:]]*GRUB_TOP_LEVEL[[:space:]]*=/d' "$GRUB_DEFAULT" >"$temporary_file"; then
        rm -f -- "$temporary_file"
        fail "Não foi possível preparar a configuração do GRUB."
    fi
    printf '\n# BRASIL Linux selects the newest kernel allowed by the active Secure Boot policy.\nGRUB_TOP_LEVEL="%s"\n' \
        "$expected_image" >>"$temporary_file"
    chmod --reference="$GRUB_DEFAULT" "$temporary_file"
    if [[ "$EUID" -eq 0 ]]; then
        chown --reference="$GRUB_DEFAULT" "$temporary_file"
    fi
    mv -f -- "$temporary_file" "$GRUB_DEFAULT"
    GRUB_CONFIG_CHANGED=true
}

refresh_grub_configuration() {
    local action="$1"
    local selected_image backup_file=""

    [[ -f "$GRUB_DEFAULT" && ! -L "$GRUB_DEFAULT" ]] || {
        printf '%s\n' "Configuração GRUB ausente; nenhuma alteração necessária." >&2
        return 0
    }

    if ! selected_image="$(select_default_kernel_image)"; then
        printf '%s\n' "Nenhum kernel com initramfs correspondente foi encontrado; a configuração atual foi preservada." >&2
        return 0
    fi

    if [[ "$action" == "--refresh" ]]; then
        backup_file="$(mktemp "${GRUB_DEFAULT}.brasil-backup.XXXXXX")"
        cp -a -- "$GRUB_DEFAULT" "$backup_file"
    fi

    write_grub_top_level "$selected_image"
    printf 'Kernel preferido do GRUB: %s\n' "$selected_image" >&2

    if [[ "$action" == "--refresh" && "$GRUB_CONFIG_CHANGED" == true ]]; then
        if [[ ! -x "$UPDATE_GRUB" ]]; then
            cp -a -- "$backup_file" "$GRUB_DEFAULT"
            rm -f -- "$backup_file"
            fail "O comando update-grub não está disponível; a configuração anterior foi restaurada."
        fi

        if ! "$UPDATE_GRUB"; then
            cp -a -- "$backup_file" "$GRUB_DEFAULT"
            rm -f -- "$backup_file"
            "$UPDATE_GRUB" >/dev/null 2>&1 || true
            fail "Não foi possível regenerar o GRUB; a configuração anterior foi restaurada."
        fi
    fi

    [[ -z "$backup_file" ]] || rm -f -- "$backup_file"
}

main() {
    local action="${1:-}"
    [[ "$#" -eq 1 ]] || fail "Uso: $0 --select|--refresh"
    if [[ "$EUID" -ne 0 && ( -z "${BRASIL_GRUB_BOOT_DIR:-}" || -z "${BRASIL_GRUB_DEFAULT_FILE:-}" ) ]]; then
        fail "Esta operação precisa de privilégios administrativos."
    fi

    case "$action" in
    --select | --refresh) refresh_grub_configuration "$action" ;;
    *) fail "Ação desconhecida: $action" ;;
    esac
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    main "$@"
fi
