#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "\${BASH_SOURCE[0]}")/../.." && pwd)"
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
grep -Fq 'efiBootLoader: "grub"' "$BOOTLOADER_CONF"
grep -Fq 'efiBootloaderId: "debian"' "$BOOTLOADER_CONF"

grep -Fq 'CALAMARES_BOOTLOADER_HELPER="/usr/share/calamares/helpers/calamares-bootloader-config"' "$BUILD"
grep -Fq 'build/installer/calamares-bootloader-config' "$BUILD"
grep -Fq 'dpkg-divert --local --add --rename' "$BUILD"
grep -Fq 'grub-efi-amd64-signed' "$HELPER"

if [[ "\${1:-}" == "--apt-simulate" ]]; then
    apt-get -s --no-install-recommends install grub-efi shim-signed grub-efi-amd64-signed >/dev/null
    apt-get -s --no-install-recommends install grub-pc >/dev/null
fi

echo "Calamares Secure Boot: shim Microsoft, GRUB EFI assinado Debian, ID EFI Debian e fallback Debian verificados."
