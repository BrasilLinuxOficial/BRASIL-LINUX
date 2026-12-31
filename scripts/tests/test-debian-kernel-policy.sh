#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$ROOT"

fail() {
    echo "ERRO: $*" >&2
    exit 1
}

BASE_MANIFEST="build/packages/base-live.list.chroot"
TARGET_MANIFEST="build/packages/target-common.list"
ISO_BUILDER="scripts/build-base-iso.sh"
APT_WORKFLOW=".github/workflows/publish-brasil-apt.yml"
APT_BUILDER="scripts/build-apt-repository.sh"
BOOTLOADER_HELPER="build/installer/calamares-bootloader-config"
ISO_WORKFLOW=".github/workflows/iso-base.yml"

for file in "$BASE_MANIFEST" "$TARGET_MANIFEST" "$ISO_BUILDER" \
    "$APT_WORKFLOW" "$APT_BUILDER" "$BOOTLOADER_HELPER" "$ISO_WORKFLOW"; do
    [[ -s "$file" ]] || fail "Arquivo obrigatório ausente: $file"
done

for manifest in "$BASE_MANIFEST" "$TARGET_MANIFEST"; do
    grep -Fxq 'linux-image-amd64' "$manifest" ||
        fail "O kernel oficial Debian linux-image-amd64 precisa estar em $manifest."
    if grep -Eq '^[[:space:]]*(linux-brasil-6\.18|linux-image-6\.18\..*-brasil|linux-headers-6\.18\..*-brasil|brasil-linux-kernel-mok)[[:space:]]*$' "$manifest"; then
        fail "O manifesto $manifest ainda instala um kernel próprio ou certificado MOK."
    fi
done

for required in \
    '--linux-packages linux-image' \
    '--linux-flavours amd64' \
    '--uefi-secure-boot enable' \
    'BUILD_DEBIAN_KERNEL_IMAGE=' \
    'BUILD_DEBIAN_KERNEL_INITRAMFS=' \
    'BUILD_DEBIAN_KERNEL_RELEASE=' \
    'LIVE_DEBIAN_KERNEL_RELEASE=' \
    'vmlinuz-*-amd64' \
    'GRUB_DEFAULT_ENTRY_TITLE=' \
    'linux "/live/vmlinuz-$BUILD_DEBIAN_KERNEL_RELEASE"' \
    'initrd "/live/initrd.img-$BUILD_DEBIAN_KERNEL_RELEASE"'; do
    grep -Fq -- "$required" "$ISO_BUILDER" ||
        fail "A construção da ISO não valida a política Debian-only: $required"
done

for required in \
    'linux-image-amd64' \
    'vmlinuz-*-amd64' \
    'initrd.img-$DEBIAN_KERNEL_RELEASE' \
    'shim-signed' \
    'grub-efi-amd64-signed' \
    'GRUB_TOP_LEVEL'; do
    grep -Fq -- "$required" "$BOOTLOADER_HELPER" ||
        fail "A configuração Calamares/Secure Boot não preserva o kernel Debian: $required"
done

for required in \
    'Publish BRASIL Linux APT repository' \
    'workflow_run:' \
    'needs: route' \
    'BLACKSTAR_QEMU_XFCE_SESSION_READY kernel=[^[:space:]]+-amd64'; do
    grep -Fq -- "$required" "$ISO_WORKFLOW" ||
        fail "O fluxo ISO não está sincronizado com a publicação ou kernel Debian: $required"
done

for forbidden in \
    'linux-brasil-6.18' \
    'brasil-linux-kernel-mok' \
    'KERNEL_MOK_SIGNING_PEM' \
    'build-upstream-kernel-deb.sh' \
    'Publish upstream Linux 6.18'; do
    if grep -Fq "$forbidden" "$ISO_BUILDER" "$ISO_WORKFLOW" "$BASE_MANIFEST" "$TARGET_MANIFEST" "$APT_WORKFLOW" "$APT_BUILDER"; then
        fail "Referência residual ao kernel próprio/MOK: $forbidden"
    fi
done

for forbidden_file in \
    ".github/workflows/publish-upstream-kernel-apt.yml" \
    "scripts/build-upstream-kernel-deb.sh" \
    "scripts/brasil-linux-kernel-mok-assistant.sh" \
    "scripts/brasil-linux-kernel-mok-root.sh" \
    "scripts/brasil-linux-kernel-grub-default.sh" \
    "scripts/create-kernel-mok-key.sh" \
    "build/brasil-kernel-mok/assistant.desktop" \
    "build/brasil-kernel-mok/autostart.desktop" \
    "build/brasil-kernel-mok/brasil-grub-default" \
    "build/kernel-config/amd64-debian-trixie.config" \
    "docs/UPSTREAM-KERNEL.md"; do
    [[ ! -e "$forbidden_file" ]] ||
        fail "Arquivo obsoleto do kernel próprio ainda existe: $forbidden_file"
done

grep -Fq 'if [[ "$#" -ne 4 ]]; then' "$APT_BUILDER" ||
    fail "O repositório APT deve aceitar apenas a receita de pacotes BRASIL."
if grep -Eiq 'KERNEL_PACKAGE_DIR|linux-brasil-6\.18|build-upstream-kernel' "$APT_BUILDER"; then
    fail "O construtor APT ainda aceita ou publica pacotes do kernel próprio."
fi

if [[ "${1:-}" == "--apt-simulate" ]]; then
    apt-get -s --no-install-recommends install linux-image-amd64 >/dev/null
fi

echo "Política de kernel BRASIL: Debian Trixie linux-image-amd64 como único kernel, GRUB/UEFI assinado Debian e ausência de compilação/MOK próprios: aprovado."
