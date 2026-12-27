#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
BASE_MANIFEST="$ROOT/build/packages/base-live.list.chroot"
DESKTOP_MANIFEST="$ROOT/build/packages/desktop.list.chroot"
BUILD_SCRIPT="$ROOT/scripts/build-base-iso.sh"
CONFIGURE="$ROOT/scripts/configure-ptbr-defaults.sh"

fail() {
    echo "ERRO: $*" >&2
    exit 1
}

required_base=(locales console-setup keyboard-configuration xkb-data)
required_desktop=(
    task-brazilian-portuguese
    task-brazilian-portuguese-desktop
    task-brazilian-portuguese-kde-desktop
)

for package in "${required_base[@]}"; do
    grep -Eq "^[[:space:]]*${package}[[:space:]]*$" "$BASE_MANIFEST" ||
        fail "Pacote ausente do manifesto base: $package"
done
for package in "${required_desktop[@]}"; do
    grep -Eq "^[[:space:]]*${package}[[:space:]]*$" "$DESKTOP_MANIFEST" ||
        fail "Tarefa Debian PT-BR ausente do manifesto KDE: $package"
done

grep -Fq 'LIVE_BOOT_APPEND="boot=live components locales=pt_BR.UTF-8 keyboard-model=pc105 keyboard-layouts=br keyboard-variants=abnt2"' "$BUILD_SCRIPT" ||
    fail "Parâmetros live de locale e teclado PT-BR ausentes."
grep -Fq 'bash "$ROOT/scripts/configure-ptbr-defaults.sh" "$BUILD_ROOT"' "$BUILD_SCRIPT" ||
    fail "A configuração PT-BR não é aplicada antes do snapshot Calamares."
grep -Fq 'LOCALE_CONF="$ROOTFS/etc/locale.conf"' "$CONFIGURE" ||
    fail "A configuração canônica Debian Trixie /etc/locale.conf não é usada."
grep -Fq 'LEGACY_TARGET="$(readlink -- "$LEGACY_LOCALE_FILE")"' "$CONFIGURE" ||
    fail "O link de compatibilidade Debian /etc/default/locale não é validado."
grep -Fq '"../locale.conf"' "$CONFIGURE" ||
    fail "O helper não restringe o link legado ao destino interno esperado."

for guard in \
    'pt_BR.UTF-8 UTF-8' \
    'LANG=pt_BR.UTF-8' \
    'XKBMODEL="pc105"' \
    'XKBLAYOUT="br"' \
    'XKBVARIANT="abnt2"' \
    'XKBOPTIONS=""' \
    '/usr/sbin/locale-gen' \
    '/usr/bin/locale -a' \
    'xkb_symbols "thinkpad"'; do
    grep -Fq -- "$guard" "$CONFIGURE" || fail "Configuração PT-BR incompleta: $guard"
done

if [[ "${1:-}" == "--apt-simulate" ]]; then
    if [[ $EUID -ne 0 ]] || ! command -v apt-get >/dev/null 2>&1; then
        fail "A simulação APT deve rodar como root dentro do Debian Trixie."
    fi

    shopt -s nullglob
    sources=(/etc/apt/sources.list.d/*.sources)
    (("${#sources[@]}" > 0)) || fail "Fontes APT Deb822 do Debian não encontradas."
    for source in "${sources[@]}"; do
        sed -i -E 's/^Components:.*/Components: main contrib non-free non-free-firmware/' "$source"
    done
    apt-get update
    apt-get install --simulate locales console-setup keyboard-configuration xkb-data "${required_desktop[@]}"
elif [[ $# -gt 0 ]]; then
    echo "Uso: $0 [--apt-simulate]" >&2
    exit 2
fi

echo "Pacotes, tasks Debian, ABNT2 genérico e variante XKB ThinkPad aprovados."
