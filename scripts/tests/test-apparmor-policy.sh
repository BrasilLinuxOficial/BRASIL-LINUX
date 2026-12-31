#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
BASE_MANIFEST="$ROOT/build/packages/base-live.list.chroot"
TARGET_MANIFEST="$ROOT/build/packages/target-common.list"
BUILD_SCRIPT="$ROOT/scripts/build-base-iso.sh"

fail() {
    echo "ERRO: $*" >&2
    exit 1
}

for file in "$BASE_MANIFEST" "$TARGET_MANIFEST" "$BUILD_SCRIPT"; do
    [[ -s "$file" && ! -L "$file" ]] || fail "Arquivo de política AppArmor ausente ou inválido: $file"
done

for manifest in "$BASE_MANIFEST" "$TARGET_MANIFEST"; do
    grep -Fxq 'apparmor' "$manifest" ||
        fail "Pacote apparmor ausente de $manifest."
    if grep -Eq '^[[:space:]]*(apparmor-profiles|apparmor-profiles-extra)[[:space:]]*$' "$manifest"; then
        fail "Perfis AppArmor experimentais não podem ser instalados por padrão: $manifest."
    fi
done

for builder_guard in \
    'LIVE_APPARMOR_WANTS="$LIVE_ROOT/etc/systemd/system/sysinit.target.wants/apparmor.service"' \
    'chroot "$LIVE_ROOT" /usr/bin/systemctl --root=/ enable apparmor.service' \
    'chroot "$LIVE_ROOT" /usr/bin/systemctl --root=/ is-enabled apparmor.service' \
    'for apparmor_profile_package in apparmor-profiles apparmor-profiles-extra; do' \
    'snapshot final não pode incluir perfis AppArmor experimentais' \
    'ConditionSecurity=apparmor' \
    'ConditionPathExists=!/run/live/overlay/work'; do
    grep -Fq -- "$builder_guard" "$BUILD_SCRIPT" ||
        fail "Integração AppArmor ausente no builder: $builder_guard."
done

if grep -Eq '(^|[[:space:]])(apparmor=1|security=apparmor)([[:space:]]|$)' "$BUILD_SCRIPT"; then
    fail "A integração não deve adicionar parâmetros de kernel/GRUB; Debian Trixie já habilita o LSM por padrão."
fi

if [[ "${1:-}" == "--apt-simulate" ]]; then
    [[ "$EUID" -eq 0 ]] || fail "A simulação APT deve rodar como root no container Debian Trixie."
    command -v apt-get >/dev/null 2>&1 || fail "apt-get ausente."
    command -v dpkg-deb >/dev/null 2>&1 || fail "dpkg-deb ausente."

    apt-get install --simulate --no-install-recommends apparmor

    DOWNLOAD_DIR="$(mktemp -d)"
    trap 'rm -rf "$DOWNLOAD_DIR"' EXIT
    chmod 1777 "$DOWNLOAD_DIR"
    (
        cd "$DOWNLOAD_DIR"
        apt-get download apparmor
    )
    PACKAGE_DEB="$(find "$DOWNLOAD_DIR" -maxdepth 1 -type f -name 'apparmor_*.deb' -print -quit)"
    [[ -s "$PACKAGE_DEB" ]] || fail "Não foi possível baixar o pacote AppArmor assinado de Debian Trixie."
    [[ "$(dpkg-deb -f "$PACKAGE_DEB" Package)" == "apparmor" ]] ||
        fail "O arquivo baixado não é o pacote Debian apparmor."

    PACKAGE_ROOT="$DOWNLOAD_DIR/package-root"
    mkdir -p "$PACKAGE_ROOT"
    dpkg-deb --extract "$PACKAGE_DEB" "$PACKAGE_ROOT"
    UNIT_FILE="$(find "$PACKAGE_ROOT" -type f -name apparmor.service -print -quit)"
    [[ -s "$UNIT_FILE" ]] || fail "O pacote Debian apparmor não fornece apparmor.service."
    for unit_guard in \
        'ConditionSecurity=apparmor' \
        'ConditionPathExists=!/rofs/etc/apparmor.d' \
        'ConditionPathExists=!/run/live/overlay/work' \
        'ExecStart=/lib/apparmor/apparmor.systemd reload' \
        'WantedBy=sysinit.target'; do
        grep -Fq -- "$unit_guard" "$UNIT_FILE" ||
            fail "Unidade AppArmor Trixie não contém a diretiva oficial: $unit_guard."
    done
    echo "AppArmor Debian Trixie: pacote $(dpkg-deb -f "$PACKAGE_DEB" Version); unidade e exclusões Live confirmadas."
elif [[ $# -gt 0 ]]; then
    echo "Uso: $0 [--apt-simulate]" >&2
    exit 2
fi

echo "Política AppArmor: pacote Debian no Live/destino, serviço habilitado para o sistema instalado e sem perfis experimentais: aprovado."
