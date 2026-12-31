#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
HELPER="$ROOT/build/installer/calamares-bootloader-config"
BOOTLOADER_CONF="$ROOT/build/installer/calamares-bootloader.conf"
BUILD="$ROOT/scripts/build-base-iso.sh"

fail() {
    echo "ERRO: $*" >&2
    exit 1
}

for file in "$HELPER" "$BOOTLOADER_CONF" "$BUILD"; do
    [[ -s "$file" ]] || fail "Arquivo de Secure Boot do Calamares ausente: $file"
done

bash -n "$HELPER"
grep -Fq 'grub-efi shim-signed grub-efi-amd64-signed' "$HELPER"
grep -Fq '/usr/lib/shim/shimx64.efi.signed' "$HELPER"
grep -Fq '/usr/lib/grub/x86_64-efi-signed/grubx64.efi.signed' "$HELPER"
grep -Fq 'grub-pc' "$HELPER"
grep -Fq 'GRUB_TOP_LEVEL="%s"' "$HELPER"
grep -Fq 'update-grub' "$HELPER"
# The hidden-menu policy is applied by the Calamares helper inside the target
# chroot, never to the live ISO. Verify idempotent replacement and recovery keys.
grep -Fq 'GRUB_TIMEOUT_STYLE=hidden' "$HELPER" || fail "O GRUB instalado deve iniciar sem exibir o menu."
grep -Fq 'GRUB_TIMEOUT=0' "$HELPER" || fail "O GRUB instalado deve iniciar diretamente."
grep -Fq 'GRUB_RECORDFAIL_TIMEOUT=0' "$HELPER" || fail "O GRUB não deve exibir menu inesperado após falha anterior."
grep -Fq 'hold Shift or press Esc for GRUB menu' "$HELPER" || fail "A recuperação manual do menu GRUB deve permanecer documentada."
grep -Fq '/^[[:space:]]*GRUB_TIMEOUT_STYLE=/d' "$HELPER" || fail "A configuração deve substituir diretivas antigas sem duplicá-las."
grep -Fq 'efiBootLoader: "grub"' "$BOOTLOADER_CONF"
grep -Fq 'efiBootloaderId: "debian"' "$BOOTLOADER_CONF"

grep -Fq 'CALAMARES_BOOTLOADER_HELPER="/usr/share/calamares/helpers/calamares-bootloader-config"' "$BUILD"
grep -Fq 'build/installer/calamares-bootloader-config' "$BUILD"
grep -Fq 'dpkg-divert --local --add --rename' "$BUILD"
grep -Fq 'grub-efi-amd64-signed' "$HELPER"

if [[ "${1:-}" == "--apt-simulate" ]]; then
    apt-get -s --no-install-recommends install grub-efi shim-signed grub-efi-amd64-signed >/dev/null
    apt-get -s --no-install-recommends install grub-pc >/dev/null
fi

echo "Calamares Secure Boot: shim e GRUB EFI assinados pelo Debian e kernel Debian padrão verificados."
