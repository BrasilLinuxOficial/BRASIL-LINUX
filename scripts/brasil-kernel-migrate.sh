#!/usr/bin/env bash
set -Eeuo pipefail
umask 022
export PATH="/usr/sbin:/usr/bin:/sbin:/bin"
export LC_ALL=C

TEST_MODE="${BRASIL_KERNEL_MIGRATION_TEST_MODE:-0}"
if [[ "$TEST_MODE" == "1" ]]; then
    ROOT_PREFIX="${BRASIL_KERNEL_MIGRATION_ROOT:-/}"
    RUNNING_RELEASE="${BRASIL_KERNEL_MIGRATION_RUNNING_RELEASE:-$(uname -r)}"
    DPKG_QUERY="${BRASIL_KERNEL_MIGRATION_DPKG_QUERY:-dpkg-query}"
    UPDATE_GRUB="${BRASIL_KERNEL_MIGRATION_UPDATE_GRUB:-update-grub}"
    APT_GET="${BRASIL_KERNEL_MIGRATION_APT_GET:-apt-get}"
    SYSTEMCTL="${BRASIL_KERNEL_MIGRATION_SYSTEMCTL:-systemctl}"
    MOKUTIL="${BRASIL_KERNEL_MIGRATION_MOKUTIL:-mokutil}"
else
    ROOT_PREFIX="/"
    RUNNING_RELEASE="$(uname -r)"
    DPKG_QUERY="/usr/bin/dpkg-query"
    UPDATE_GRUB="/usr/sbin/update-grub"
    APT_GET="/usr/bin/apt-get"
    SYSTEMCTL="/usr/bin/systemctl"
    MOKUTIL="/usr/bin/mokutil"
fi

root_path() {
    local relative="${1#/}"
    if [[ "$ROOT_PREFIX" == "/" ]]; then
        printf '/%s\n' "$relative"
    else
        printf '%s/%s\n' "${ROOT_PREFIX%/}" "$relative"
    fi
}

fail() {
    printf 'BRASIL Linux kernel migration: %s\n' "$*" >&2
    exit 1
}

STATE_DIR="$(root_path /var/lib/brasil-linux/kernel-transition)"
PENDING_FILE="$STATE_DIR/pending-reboot"
COMPLETED_FILE="$STATE_DIR/completed"
MOK_CERT="$STATE_DIR/brasil-linux-kernel-mok.der"
GRUB_DEFAULT="$(root_path /etc/default/grub)"
GRUB_CONFIG="$(root_path /boot/grub/grub.cfg)"
BOOT_DIR="$(root_path /boot)"
MODULES_DIR="$(root_path /lib/modules)"
OLD_INITRAMFS_HOOK="$(root_path /etc/initramfs/post-update.d/brasil-grub-default)"
OLD_MOK_CERT="$(root_path /usr/share/keyrings/brasil-linux-kernel-mok.der)"
CLEANUP_UNIT="$(root_path /usr/lib/systemd/system/brasil-kernel-transition-cleanup.service)"
CLEANUP_WANTS="$(root_path /etc/systemd/system/multi-user.target.wants/brasil-kernel-transition-cleanup.service)"

require_privileges() {
    if [[ "$EUID" -ne 0 && ( "$TEST_MODE" != "1" || "$ROOT_PREFIX" == "/" ) ]]; then
        fail "execute como root."
    fi
}

package_status() {
    "$DPKG_QUERY" -W -f='${Status}' "$1" 2>/dev/null || true
}

package_is_installed() {
    [[ "$(package_status "$1")" == "install ok installed" ]]
}

legacy_packages() {
    "$DPKG_QUERY" -W -f='${Package}\t${db:Status-Abbrev}\n' 2>/dev/null |
        awk -F '\t' '
            $2 ~ /^ii/ &&
            (
                $1 == "linux-brasil-6.18" ||
                $1 == "brasil-linux-kernel-mok" ||
                $1 ~ /^linux-image-.*-brasil$/ ||
                $1 ~ /^linux-headers-.*-brasil$/
            ) {
                print $1
            }
        ' |
        LC_ALL=C sort -u
}

find_debian_kernel_release() {
    local image release owner_line owner
    local -a images=()

    [[ -d "$BOOT_DIR" ]] || return 1
    mapfile -t images < <(
        find "$BOOT_DIR" -maxdepth 1 -type f -name 'vmlinuz-*-amd64' -print |
            LC_ALL=C sort -Vr
    )

    for image in "${images[@]}"; do
        release="${image##*/vmlinuz-}"
        [[ -s "$BOOT_DIR/initrd.img-$release" ]] || continue
        [[ -d "$MODULES_DIR/$release" ]] || continue

        owner_line="$("$DPKG_QUERY" -S "$image" 2>/dev/null | head -n 1 || true)"
        [[ "$owner_line" == *": "* ]] || continue
        owner="${owner_line%%:*}"
        [[ "$owner" =~ ^linux-image-.*-amd64$ ]] || continue
        package_is_installed "$owner" || continue

        printf '%s\n' "$release"
        return 0
    done

    return 1
}

write_grub_default() {
    local release="$1"
    local temporary_file backup_file expected_top

    [[ -f "$GRUB_DEFAULT" && ! -L "$GRUB_DEFAULT" ]] ||
        fail "/etc/default/grub não é um arquivo regular; nenhuma alteração foi feita."

    expected_top="/boot/vmlinuz-$release"
    install -d -m 0755 "$STATE_DIR"

    if [[ ! -s "$STATE_DIR/default.grub.before-migration" ]]; then
        cp -a -- "$GRUB_DEFAULT" "$STATE_DIR/default.grub.before-migration"
    fi

    temporary_file="$(mktemp "$(dirname "$GRUB_DEFAULT")/.grub.brasil.XXXXXX")"
    backup_file="$(mktemp "$(dirname "$GRUB_DEFAULT")/.grub.brasil-backup.XXXXXX")"
    cp -a -- "$GRUB_DEFAULT" "$backup_file"

    if ! sed '/^[[:space:]]*GRUB_TOP_LEVEL[[:space:]]*=/d' "$GRUB_DEFAULT" >"$temporary_file"; then
        rm -f -- "$temporary_file" "$backup_file"
        fail "não foi possível preparar /etc/default/grub."
    fi

    printf '\n# BRASIL Linux migration: use the official Debian amd64 kernel.\nGRUB_TOP_LEVEL="%s"\n' \
        "$expected_top" >>"$temporary_file"
    chmod --reference="$GRUB_DEFAULT" "$temporary_file"
    if [[ "$TEST_MODE" != "1" ]]; then
        chown --reference="$GRUB_DEFAULT" "$temporary_file"
    fi
    mv -f -- "$temporary_file" "$GRUB_DEFAULT"

    if ! "$UPDATE_GRUB"; then
        cp -a -- "$backup_file" "$GRUB_DEFAULT"
        rm -f -- "$backup_file"
        "$UPDATE_GRUB" >/dev/null 2>&1 || true
        fail "update-grub falhou; a configuração anterior foi restaurada."
    fi

    if ! grep -Fq "vmlinuz-$release" "$GRUB_CONFIG"; then
        cp -a -- "$backup_file" "$GRUB_DEFAULT"
        rm -f -- "$backup_file"
        "$UPDATE_GRUB" >/dev/null 2>&1 || true
        fail "a entrada Debian não apareceu em grub.cfg; a configuração anterior foi restaurada."
    fi

    rm -f -- "$backup_file"
}

disable_legacy_grub_hook() {
    local owner_line owner

    [[ -e "$OLD_INITRAMFS_HOOK" || -L "$OLD_INITRAMFS_HOOK" ]] || return 0
    [[ -f "$OLD_INITRAMFS_HOOK" && ! -L "$OLD_INITRAMFS_HOOK" ]] ||
        fail "o hook antigo do GRUB existe, mas não é um arquivo regular."

    owner_line="$("$DPKG_QUERY" -S "$OLD_INITRAMFS_HOOK" 2>/dev/null | head -n 1 || true)"
    [[ "$owner_line" == *": "* ]] ||
        fail "não foi possível confirmar o proprietário do hook antigo do GRUB."
    owner="${owner_line%%:*}"
    [[ "$owner" == "brasil-linux-kernel-mok" ]] ||
        fail "o hook antigo pertence a $owner, não ao pacote MOK do BRASIL."

    grep -Fq '/usr/libexec/brasil-linux-kernel-grub-default' "$OLD_INITRAMFS_HOOK" ||
        fail "o hook antigo não corresponde ao arquivo conhecido do BRASIL Linux."

    rm -f -- "$OLD_INITRAMFS_HOOK"
}

enable_cleanup_service() {
    [[ -s "$CLEANUP_UNIT" ]] ||
        fail "a unidade de limpeza pós-reinicialização não está instalada."

    install -d -m 0755 "$(dirname "$CLEANUP_WANTS")"
    ln -sfn /usr/lib/systemd/system/brasil-kernel-transition-cleanup.service "$CLEANUP_WANTS"
    if [[ -x "$SYSTEMCTL" ]]; then
        "$SYSTEMCTL" daemon-reload >/dev/null 2>&1 || true
    fi
}

stage_migration() {
    local release
    local -a legacy=()

    [[ "$ROOT_PREFIX" == "/" || "$TEST_MODE" == "1" ]] ||
        fail "a preparação automática só pode ser executada no sistema instalado."
    require_privileges
    [[ -x "$UPDATE_GRUB" ]] || fail "update-grub não está disponível."
    package_is_installed linux-image-amd64 ||
        fail "o metapacote oficial linux-image-amd64 não está instalado."

    if [[ -s "$COMPLETED_FILE" ]]; then
        echo "A migração do kernel BRASIL já foi concluída."
        return 0
    fi

    mapfile -t legacy < <(legacy_packages)
    if [[ "${#legacy[@]}" -eq 0 ]]; then
        echo "Nenhum kernel próprio BRASIL/MOK instalado; nenhuma migração necessária."
        return 0
    fi

    release="$(find_debian_kernel_release)" ||
        fail "não há kernel Debian amd64 com imagem, initramfs, módulos e pacote proprietário instalados."

    disable_legacy_grub_hook

    if [[ -e "$OLD_MOK_CERT" || -L "$OLD_MOK_CERT" ]]; then
        [[ -f "$OLD_MOK_CERT" && ! -L "$OLD_MOK_CERT" && -s "$OLD_MOK_CERT" ]] ||
            fail "o certificado público MOK antigo não é um arquivo regular; a migração foi interrompida."
        install -d -m 0755 "$STATE_DIR"
        if [[ -e "$MOK_CERT" || -L "$MOK_CERT" ]]; then
            [[ -f "$MOK_CERT" && ! -L "$MOK_CERT" && -s "$MOK_CERT" ]] ||
                fail "a cópia preservada do certificado MOK não é um arquivo regular."
            cmp -s "$OLD_MOK_CERT" "$MOK_CERT" ||
                fail "a cópia preservada não corresponde ao certificado MOK instalado."
        else
            install -m 0644 "$OLD_MOK_CERT" "$MOK_CERT"
        fi
    fi

    write_grub_default "$release"
    printf '%s\n' "$release" >"$PENDING_FILE"
    chmod 0644 "$PENDING_FILE"
    enable_cleanup_service

    printf '\nMigração preparada com segurança.\n'
    printf '  Kernel Debian selecionado: %s\n' "$release"
    printf '  Kernel BRASIL antigo: mantido como recuperação até o próximo boot.\n'
    printf 'Reinicie o computador. A limpeza só ocorrerá depois que este kernel Debian estiver realmente em execução.\n'
}

cleanup_after_debian_boot() {
    local expected_release current_owner owner_line
    local -a legacy=()

    [[ "$ROOT_PREFIX" == "/" || "$TEST_MODE" == "1" ]] ||
        fail "a limpeza só pode ser executada no sistema instalado."
    require_privileges
    [[ -s "$PENDING_FILE" ]] || {
        echo "Não há migração pendente."
        return 0
    }

    expected_release="$(cat "$PENDING_FILE")"
    [[ "$expected_release" =~ ^[A-Za-z0-9.+~_-]+$ ]] ||
        fail "o identificador do kernel pendente é inválido."

    if [[ "$RUNNING_RELEASE" != "$expected_release" ]]; then
        echo "Kernel em execução: $RUNNING_RELEASE; aguardando o kernel Debian $expected_release. Nenhum pacote foi removido."
        return 0
    fi

    package_is_installed linux-image-amd64 ||
        fail "o metapacote linux-image-amd64 não está instalado."
    [[ -s "$BOOT_DIR/vmlinuz-$expected_release" ]] ||
        fail "a imagem do kernel Debian em execução não está no disco."
    [[ -s "$BOOT_DIR/initrd.img-$expected_release" ]] ||
        fail "o initramfs do kernel Debian em execução não está no disco."
    [[ -d "$MODULES_DIR/$expected_release" ]] ||
        fail "os módulos do kernel Debian em execução não estão no disco."

    owner_line="$("$DPKG_QUERY" -S "$BOOT_DIR/vmlinuz-$expected_release" 2>/dev/null | head -n 1 || true)"
    [[ "$owner_line" == *": "* ]] || fail "não foi possível confirmar o pacote proprietário do kernel em execução."
    current_owner="${owner_line%%:*}"
    [[ "$current_owner" =~ ^linux-image-.*-amd64$ ]] ||
        fail "o kernel em execução não pertence a um pacote de imagem Debian amd64."
    package_is_installed "$current_owner" ||
        fail "o pacote proprietário do kernel em execução não está instalado."

    grep -Fqx "GRUB_TOP_LEVEL=\"/boot/vmlinuz-$expected_release\"" "$GRUB_DEFAULT" ||
        fail "GRUB_TOP_LEVEL não aponta para o kernel Debian confirmado."
    "$UPDATE_GRUB" ||
        fail "não foi possível atualizar o GRUB antes da remoção do kernel antigo."
    grep -Fq "vmlinuz-$expected_release" "$GRUB_CONFIG" ||
        fail "grub.cfg não contém o kernel Debian confirmado."

    mapfile -t legacy < <(legacy_packages)
    if [[ "${#legacy[@]}" -gt 0 ]]; then
        [[ -x "$APT_GET" ]] || fail "apt-get não está disponível para remover os pacotes antigos."
        printf 'Removendo somente os pacotes antigos do kernel BRASIL: %s\n' "${legacy[*]}"
        "$APT_GET" -y --no-auto-remove --no-download purge "${legacy[@]}"
    fi

    mapfile -t legacy < <(legacy_packages)
    [[ "${#legacy[@]}" -eq 0 ]] ||
        fail "alguns pacotes antigos continuam instalados: ${legacy[*]}"

    package_is_installed linux-image-amd64 ||
        fail "o metapacote Debian deixou de estar instalado após a limpeza."
    [[ -d "$MODULES_DIR/$expected_release" && -s "$BOOT_DIR/vmlinuz-$expected_release" ]] ||
        fail "a limpeza alterou os arquivos do kernel Debian em execução."

    "$UPDATE_GRUB" ||
        fail "não foi possível regenerar o GRUB após remover os pacotes antigos."
    grep -Fq "vmlinuz-$expected_release" "$GRUB_CONFIG" ||
        fail "a entrada do kernel Debian não permaneceu no GRUB após a limpeza."

    printf 'Concluído em %s; kernel em execução: %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$expected_release" >"$COMPLETED_FILE"
    chmod 0644 "$COMPLETED_FILE"
    rm -f -- "$PENDING_FILE" "$CLEANUP_WANTS"
    if [[ -x "$SYSTEMCTL" ]]; then
        "$SYSTEMCTL" daemon-reload >/dev/null 2>&1 || true
    fi

    echo "Kernel BRASIL 6.18, headers e componentes locais MOK removidos."
    if [[ -s "$MOK_CERT" ]]; then
        echo "O certificado público BRASIL foi preservado em $MOK_CERT para eventual remoção explícita da inscrição no firmware."
        echo "Para solicitar a remoção do certificado MOK, execute: sudo brasil-kernel-migrate --remove-mok-key"
    fi
}

request_mok_removal() {
    [[ "$ROOT_PREFIX" == "/" || "$TEST_MODE" == "1" ]] ||
        fail "a solicitação MOK só pode ser feita no sistema instalado."
    require_privileges
    [[ -s "$COMPLETED_FILE" ]] ||
        fail "conclua primeiro a migração e reinicie pelo kernel oficial Debian."
    [[ -s "$MOK_CERT" && ! -L "$MOK_CERT" ]] ||
        fail "a cópia pública do certificado MOK BRASIL não está disponível."
    [[ -x "$MOKUTIL" ]] ||
        fail "mokutil não está instalado."

    echo "Será solicitada a exclusão somente do certificado MOK do kernel BRASIL."
    echo "O mokutil pedirá uma senha temporária e o firmware exigirá confirmação no MokManager."
    "$MOKUTIL" --delete "$MOK_CERT"
    echo
    echo "Solicitação registrada. Na próxima inicialização, escolha a opção de excluir a chave BRASIL no MokManager e confirme."
    echo "Não use Reset MOK: isso poderia remover outras chaves do proprietário."
}

show_status() {
    local -a legacy=()
    printf 'Kernel em execução: %s\n' "$RUNNING_RELEASE"
    if [[ -s "$PENDING_FILE" ]]; then
        printf 'Migração pendente: Debian %s\n' "$(cat "$PENDING_FILE")"
    elif [[ -s "$COMPLETED_FILE" ]]; then
        printf 'Migração concluída: '
        cat "$COMPLETED_FILE"
    else
        echo "Estado da migração: não preparada ou não necessária."
    fi

    mapfile -t legacy < <(legacy_packages)
    if [[ "${#legacy[@]}" -gt 0 ]]; then
        printf 'Pacotes antigos ainda instalados: %s\n' "${legacy[*]}"
    else
        echo "Pacotes antigos do kernel BRASIL: nenhum detectado."
    fi
    if [[ -s "$MOK_CERT" ]]; then
        printf 'Certificado público MOK preservado em: %s\n' "$MOK_CERT"
    fi
}

main() {
    [[ "$#" -eq 1 ]] || fail "uso: $0 --stage|--cleanup|--status|--remove-mok-key"

    case "$1" in
    --stage) stage_migration ;;
    --cleanup) cleanup_after_debian_boot ;;
    --status) show_status ;;
    --remove-mok-key) request_mok_removal ;;
    *) fail "opção desconhecida: $1" ;;
    esac
}

main "$@"
