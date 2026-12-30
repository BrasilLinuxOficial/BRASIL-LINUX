#!/usr/bin/env bash
set -Eeuo pipefail
umask 077

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DEBIAN_KERNEL_CONFIG="$ROOT/build/kernel-config/amd64-debian-trixie.config"
VERSION="${1:-}"
OUTPUT_DIR="${2:-$ROOT/build-output-upstream-kernel}"
EXPECTED_KERNEL_SIGNER_FINGERPRINT="647F28654894E3BD457199BE38DBBDC86092693E"
EXPECTED_ARCH="amd64"
KERNEL_MOK_SIGNING_PEM_FILE="${KERNEL_MOK_SIGNING_PEM_FILE:?KERNEL_MOK_SIGNING_PEM_FILE não definido}"
KERNEL_MOK_PASSPHRASE="${KERNEL_MOK_PASSPHRASE:?KERNEL_MOK_PASSPHRASE não definido}"
WORK_ROOT="${KERNEL_BUILD_WORK_ROOT:-${RUNNER_TEMP:-${TMPDIR:-/tmp}}/brasil-upstream-kernel}"
SOURCE_DIR="$WORK_ROOT/linux-$VERSION"
GNUPG_HOME="$WORK_ROOT/gnupg"
ARTIFACT_DIR="$OUTPUT_DIR"

fail() {
    echo "ERRO: $*" >&2
    exit 1
}

[[ "$VERSION" =~ ^6\.18\.[0-9]+$ ]] || fail "Somente versões estáveis 6.18.x são aceitas."
[[ -s "$DEBIAN_KERNEL_CONFIG" && ! -L "$DEBIAN_KERNEL_CONFIG" ]] ||
    fail "Configuração de referência amd64 do Debian Trixie ausente ou inválida."
for reference_config in CONFIG_X86_64=y CONFIG_GENERIC_CPU=y CONFIG_DRM_AMDGPU=m CONFIG_IWLWIFI=m CONFIG_THINKPAD_ACPI=m CONFIG_BLK_DEV_NVME=m; do
    grep -Fqx "$reference_config" "$DEBIAN_KERNEL_CONFIG" ||
        fail "Configuração Debian de referência não contém: $reference_config"
done
[[ "$EUID" -eq 0 ]] || fail "Execute em um runner Debian Trixie com privilégios de root."
[[ -r "$KERNEL_MOK_SIGNING_PEM_FILE" ]] || fail "Arquivo da chave MOK não está legível."
[[ -n "$WORK_ROOT" && "$WORK_ROOT" != "/" && "$WORK_ROOT" != "$HOME" && "$WORK_ROOT" != "$ROOT" ]] ||
    fail "Diretório temporário de compilação inseguro: $WORK_ROOT"

for command_name in apt-get curl xz gpg openssl make nproc dpkg-deb fakeroot sbsign sbverify modinfo sha256sum awk find sort install tar stat; do
    command -v "$command_name" >/dev/null 2>&1 || fail "Dependência ausente: $command_name"
done

case "$ARTIFACT_DIR/" in
"$WORK_ROOT/"*) fail "O diretório de saída não pode ficar dentro do diretório temporário com a chave privada." ;;
esac
rm -rf "$WORK_ROOT" "$ARTIFACT_DIR"
install -d -m 0700 "$WORK_ROOT" "$GNUPG_HOME"
install -d -m 0755 "$ARTIFACT_DIR"

cleanup() {
    # The source tree also contains certs/signing_key.pem. Remove the whole
    # private build tree so no copy of the MOK private key survives the job.
    rm -rf "$WORK_ROOT"
    unset KERNEL_MOK_PASSPHRASE
}
trap cleanup EXIT

echo "== Obtendo a chave pública fixa do mantenedor upstream =="
gpg --batch --homedir "$GNUPG_HOME" --keyserver hkps://keyserver.ubuntu.com \
    --recv-keys "$EXPECTED_KERNEL_SIGNER_FINGERPRINT"
ACTUAL_KERNEL_SIGNER_FINGERPRINT="$(
    gpg --batch --homedir "$GNUPG_HOME" --with-colons --fingerprint "$EXPECTED_KERNEL_SIGNER_FINGERPRINT" |
        awk -F: '$1 == "fpr" { print toupper($10); exit }'
)"
[[ "$ACTUAL_KERNEL_SIGNER_FINGERPRINT" == "$EXPECTED_KERNEL_SIGNER_FINGERPRINT" ]] ||
    fail "A chave OpenPGP obtida não corresponde à fingerprint oficial de Greg Kroah-Hartman."

echo "== Baixando a versão upstream Linux $VERSION =="
KERNEL_BASE_URL="https://cdn.kernel.org/pub/linux/kernel/v6.x"
ARCHIVE="$WORK_ROOT/linux-$VERSION.tar.xz"
SIGNATURE="$WORK_ROOT/linux-$VERSION.tar.sign"
curl --fail --location --retry 5 --retry-all-errors "$KERNEL_BASE_URL/linux-$VERSION.tar.xz" -o "$ARCHIVE"
curl --fail --location --retry 5 --retry-all-errors "$KERNEL_BASE_URL/linux-$VERSION.tar.sign" -o "$SIGNATURE"

echo "== Verificando a assinatura PGP do tarball oficial =="
VERIFY_STATUS="$(
    xz -cd "$ARCHIVE" |
        gpg --batch --homedir "$GNUPG_HOME" --status-fd 1 --verify "$SIGNATURE" - 2>&1
)" || {
    printf '%s\n' "$VERIFY_STATUS" >&2
    fail "A assinatura OpenPGP do tarball Linux $VERSION é inválida."
}
printf '%s\n' "$VERIFY_STATUS"
grep -Fq "[GNUPG:] VALIDSIG " <<<"$VERIFY_STATUS" ||
    fail "O GnuPG não confirmou uma assinatura válida do tarball upstream."

echo "== Extraindo o código-fonte original, sem aplicar patches =="
install -d -m 0755 "$SOURCE_DIR"
tar -xJf "$ARCHIVE" --strip-components=1 -C "$SOURCE_DIR"
[[ -s "$SOURCE_DIR/Makefile" && -s "$SOURCE_DIR/MAINTAINERS" ]] ||
    fail "A árvore extraída não tem a estrutura esperada do kernel Linux."

echo "== Validando e preparando a chave MOK de assinatura =="
install -m 0600 "$KERNEL_MOK_SIGNING_PEM_FILE" "$WORK_ROOT/mok-combined.pem"
awk '/-----BEGIN CERTIFICATE-----/ { p=1 } p { print } /-----END CERTIFICATE-----/ && p { exit }' \
    "$WORK_ROOT/mok-combined.pem" >"$WORK_ROOT/mok-certificate.pem"
[[ -s "$WORK_ROOT/mok-certificate.pem" ]] || fail "Certificado público MOK ausente no PEM combinado."

openssl pkey -in "$WORK_ROOT/mok-combined.pem" \
    -passin env:KERNEL_MOK_PASSPHRASE -check -noout
openssl pkey -in "$WORK_ROOT/mok-combined.pem" \
    -passin env:KERNEL_MOK_PASSPHRASE -out "$WORK_ROOT/mok-private.pem"
openssl pkey -in "$WORK_ROOT/mok-private.pem" -pubout -out "$WORK_ROOT/mok-public-private.pem"
openssl x509 -in "$WORK_ROOT/mok-certificate.pem" -pubkey -noout -out "$WORK_ROOT/mok-public-certificate.pem"
cmp -s "$WORK_ROOT/mok-public-private.pem" "$WORK_ROOT/mok-public-certificate.pem" ||
    fail "A chave privada não corresponde ao certificado MOK."
openssl x509 -in "$WORK_ROOT/mok-certificate.pem" -checkend 0 -noout ||
    fail "O certificado MOK expirou ou não é válido."
openssl x509 -in "$WORK_ROOT/mok-certificate.pem" -noout -ext keyUsage |
    grep -qi "Digital Signature" || fail "O certificado MOK não permite assinatura digital."
openssl x509 -in "$WORK_ROOT/mok-certificate.pem" -noout -ext extendedKeyUsage |
    grep -qi "Code Signing" || fail "O certificado MOK não permite assinatura de código."
chmod 0600 "$WORK_ROOT/mok-private.pem"

echo "== Importando configuração de referência amd64 do Debian Trixie =="
cd "$SOURCE_DIR"
install -m 0644 "$DEBIAN_KERNEL_CONFIG" "$SOURCE_DIR/.config"
install -m 0600 "$WORK_ROOT/mok-private.pem" "$SOURCE_DIR/certs/signing_key.pem"
cat "$WORK_ROOT/mok-certificate.pem" >>"$SOURCE_DIR/certs/signing_key.pem"
scripts/config --set-str CONFIG_LOCALVERSION ""
scripts/config --disable CONFIG_LOCALVERSION_AUTO
scripts/config --enable CONFIG_EFI
scripts/config --enable CONFIG_EFI_STUB
scripts/config --enable CONFIG_MODULES
scripts/config --enable CONFIG_MODULE_SIG
scripts/config --enable CONFIG_MODULE_SIG_ALL
# Debian live-boot needs the ISO media and its compressed live root available
# before the real root filesystem can be mounted. Build these core filesystems
# into the kernel so the initramfs does not depend on loading them as modules.
scripts/config --enable CONFIG_BLK_DEV_LOOP
scripts/config --enable CONFIG_ISO9660_FS
scripts/config --enable CONFIG_SQUASHFS
scripts/config --enable CONFIG_SQUASHFS_XZ
scripts/config --enable CONFIG_OVERLAY_FS
# The CI display is QEMU stdvga; its KMS driver must be present in this kernel.
scripts/config --module CONFIG_DRM_BOCHS
# systemd service sandboxing uses user namespaces; memory cgroups bound their use.
scripts/config --enable CONFIG_USER_NS
scripts/config --enable CONFIG_MEMCG
# The live base installs zram-tools, so provide its driver as a signed module.
scripts/config --module CONFIG_ZRAM
# Flatpak document portals require /dev/fuse for FUSE mounts.
scripts/config --enable CONFIG_FUSE_FS
scripts/config --set-str CONFIG_MODULE_SIG_HASH "sha256"
scripts/config --set-str CONFIG_MODULE_SIG_KEY "certs/signing_key.pem"
make ARCH=x86_64 olddefconfig

KERNEL_RELEASE="$(make -s ARCH=x86_64 LOCALVERSION=-brasil kernelrelease)"
EXPECTED_KERNEL_RELEASE="$VERSION-brasil"
[[ "$KERNEL_RELEASE" == "$EXPECTED_KERNEL_RELEASE" ]] ||
    fail "Kernel release inesperada: $KERNEL_RELEASE (esperada $EXPECTED_KERNEL_RELEASE)"

for required_config in \
    CONFIG_EFI=y \
    CONFIG_EFI_STUB=y \
    CONFIG_MODULES=y \
    CONFIG_MODULE_SIG=y \
    CONFIG_MODULE_SIG_ALL=y \
    CONFIG_BLK_DEV_LOOP=y \
    CONFIG_ISO9660_FS=y \
    CONFIG_SQUASHFS=y \
    CONFIG_SQUASHFS_XZ=y \
    CONFIG_XZ_DEC=y \
    CONFIG_OVERLAY_FS=y \
    CONFIG_DRM_BOCHS=m \
    CONFIG_USER_NS=y \
    CONFIG_MEMCG=y \
    CONFIG_ZRAM=m \
    CONFIG_FUSE_FS=y \
    CONFIG_DRM_AMDGPU=m \
    CONFIG_IWLWIFI=m \
    CONFIG_THINKPAD_ACPI=m \
    CONFIG_BLK_DEV_NVME=m \
    CONFIG_NVME_CORE=m \
    CONFIG_BT=m \
    CONFIG_SND_SOC=m \
    CONFIG_SND_HDA_INTEL=m \
    CONFIG_R8169=m \
    CONFIG_PINCTRL_AMD=y \
    CONFIG_I2C_PIIX4=m \
    CONFIG_EXT4_FS=m; do
    grep -Fqx "$required_config" .config || fail "Configuração obrigatória ausente: $required_config"
done
grep -Fqx 'CONFIG_MODULE_SIG_HASH="sha256"' .config ||
    fail "O hash SHA-256 para assinatura de módulos não está habilitado."
grep -Fqx 'CONFIG_MODULE_SIG_KEY="certs/signing_key.pem"' .config ||
    fail "A chave MOK não está configurada para assinar os módulos."

echo "Kernel release: $KERNEL_RELEASE"
echo "Configuração: Debian Trixie amd64 migrada com olddefconfig; suporte live, drivers T495 e assinatura Secure Boot."
echo "Código-fonte: tarball oficial verificado; nenhum patch será aplicado."

echo "== Compilando e empacotando para Debian amd64 =="
BUILD_PARENT="$(dirname "$SOURCE_DIR")"
DEBIAN_PACKAGE_REVISION="9"
DEBIAN_PACKAGE_VERSION="$VERSION-$DEBIAN_PACKAGE_REVISION"
make -j"$(nproc)" ARCH=x86_64 LOCALVERSION=-brasil KDEB_PKGVERSION="$DEBIAN_PACKAGE_VERSION" \
    KDEB_COMPRESS=xz bindeb-pkg

IMAGE_PACKAGE=""
HEADERS_PACKAGE=""
for package_file in "$BUILD_PARENT"/*.deb; do
    [[ -f "$package_file" ]] || continue
    package_name="$(dpkg-deb -f "$package_file" Package)"
    package_architecture="$(dpkg-deb -f "$package_file" Architecture)"
    [[ "$package_architecture" == "$EXPECTED_ARCH" ]] || continue
    case "$package_name" in
    "linux-image-$KERNEL_RELEASE")
        [[ -z "$IMAGE_PACKAGE" ]] || fail "Mais de um pacote de imagem foi produzido."
        IMAGE_PACKAGE="$package_file"
        ;;
    "linux-headers-$KERNEL_RELEASE")
        [[ -z "$HEADERS_PACKAGE" ]] || fail "Mais de um pacote de headers foi produzido."
        HEADERS_PACKAGE="$package_file"
        ;;
    esac
done
[[ -s "$IMAGE_PACKAGE" ]] || fail "Pacote de imagem linux-image-$KERNEL_RELEASE não encontrado."
[[ -s "$HEADERS_PACKAGE" ]] || fail "Pacote linux-headers-$KERNEL_RELEASE não encontrado."

for package_file in "$IMAGE_PACKAGE" "$HEADERS_PACKAGE"; do
    [[ "$(dpkg-deb -f "$package_file" Version)" == "$DEBIAN_PACKAGE_VERSION" ]] ||
        fail "Versão Debian inesperada em $(basename "$package_file")."
done

echo "== Verificando assinaturas de todos os módulos incluídos =="
IMAGE_STAGE="$WORK_ROOT/image-package"
install -d -m 0755 "$IMAGE_STAGE"
dpkg-deb --raw-extract "$IMAGE_PACKAGE" "$IMAGE_STAGE"
MODULE_DIR="$IMAGE_STAGE/lib/modules/$KERNEL_RELEASE"
ZRAM_MODULE="$(find "$MODULE_DIR" -type f -name 'zram.ko*' -print -quit)"
KERNEL_IMAGE="$IMAGE_STAGE/boot/vmlinuz-$KERNEL_RELEASE"
KERNEL_CONFIG="$IMAGE_STAGE/boot/config-$KERNEL_RELEASE"
[[ -d "$MODULE_DIR" ]] || fail "Diretório de módulos ausente no pacote de imagem."
[[ -s "$ZRAM_MODULE" ]] || fail "Módulo zram ausente do pacote de kernel, embora zram-tools faça parte da imagem live."
[[ -s "$KERNEL_IMAGE" && -s "$KERNEL_CONFIG" ]] || fail "Imagem EFI ou configuração do kernel ausente."
for module_name in amdgpu iwlwifi iwlmvm thinkpad_acpi nvme nvme-core r8169 snd_hda_intel btusb btintel; do
    hardware_module="$(find "$MODULE_DIR" -type f -name "$module_name.ko*" -print -quit)"
    [[ -s "$hardware_module" ]] || fail "Módulo de hardware essencial ausente do pacote de kernel: $module_name"
done
for required_live_config in \
    CONFIG_BLK_DEV_LOOP=y \
    CONFIG_ISO9660_FS=y \
    CONFIG_SQUASHFS=y \
    CONFIG_SQUASHFS_XZ=y \
    CONFIG_XZ_DEC=y \
    CONFIG_OVERLAY_FS=y \
    CONFIG_DRM_BOCHS=m \
    CONFIG_USER_NS=y \
    CONFIG_MEMCG=y \
    CONFIG_ZRAM=m \
    CONFIG_FUSE_FS=y \
    CONFIG_DRM_AMDGPU=m \
    CONFIG_IWLWIFI=m \
    CONFIG_THINKPAD_ACPI=m \
    CONFIG_BLK_DEV_NVME=m \
    CONFIG_NVME_CORE=m \
    CONFIG_BT=m \
    CONFIG_SND_SOC=m \
    CONFIG_SND_HDA_INTEL=m \
    CONFIG_R8169=m \
    CONFIG_PINCTRL_AMD=y \
    CONFIG_I2C_PIIX4=m \
    CONFIG_EXT4_FS=m; do
    grep -Fqx "$required_live_config" "$KERNEL_CONFIG" ||
        fail "Pacote de kernel não preservou suporte ao sistema live: $required_live_config"
done
module_count=0
while IFS= read -r -d '' module_file; do
    signer="$(modinfo -F signer "$module_file" 2>/dev/null || true)"
    hash_algorithm="$(modinfo -F sig_hashalgo "$module_file" 2>/dev/null || true)"
    [[ -n "$signer" && "$hash_algorithm" == "sha256" ]] ||
        fail "Módulo sem assinatura SHA-256 válida nos metadados: $module_file"
    module_count=$((module_count + 1))
done < <(find "$MODULE_DIR" -type f \( -name '*.ko' -o -name '*.ko.xz' -o -name '*.ko.zst' -o -name '*.ko.gz' \) -print0)
[[ "$module_count" -gt 0 ]] || fail "Nenhum módulo de kernel foi encontrado."

echo "Módulos assinados: $module_count"

echo "== Assinando a imagem EFI do kernel com o mesmo certificado MOK =="
sbsign --key "$WORK_ROOT/mok-private.pem" --cert "$WORK_ROOT/mok-certificate.pem" \
    --output "$WORK_ROOT/vmlinuz.signed" "$KERNEL_IMAGE"
install -m "$(stat -c '%a' "$KERNEL_IMAGE")" "$WORK_ROOT/vmlinuz.signed" "$KERNEL_IMAGE"
sbverify --cert "$WORK_ROOT/mok-certificate.pem" "$KERNEL_IMAGE"
sbverify --list "$KERNEL_IMAGE"

echo "== Atualizando checksums internos e recriando o pacote de imagem =="
(
    cd "$IMAGE_STAGE"
    find . -type f ! -path './DEBIAN/*' -print0 |
        LC_ALL=C sort -z |
        xargs -0 -r md5sum |
        sed 's#  \./#  #' >DEBIAN/md5sums
    md5sum --quiet --check DEBIAN/md5sums
)
FINAL_IMAGE_PACKAGE="$ARTIFACT_DIR/linux-image-$KERNEL_RELEASE"_"$DEBIAN_PACKAGE_VERSION"_"$EXPECTED_ARCH".deb
dpkg-deb --root-owner-group -Zxz -z6 --build "$IMAGE_STAGE" "$FINAL_IMAGE_PACKAGE" >/dev/null
FINAL_HEADERS_PACKAGE="$ARTIFACT_DIR/linux-headers-$KERNEL_RELEASE"_"$DEBIAN_PACKAGE_VERSION"_"$EXPECTED_ARCH".deb
install -m 0644 "$HEADERS_PACKAGE" "$FINAL_HEADERS_PACKAGE"

echo "== Empacotando certificado MOK e metapacote de atualização =="
MOK_PACKAGE_ROOT="$WORK_ROOT/mok-package"
install -d -m 0755 "$MOK_PACKAGE_ROOT/DEBIAN" "$MOK_PACKAGE_ROOT/usr/share/keyrings" \
    "$MOK_PACKAGE_ROOT/usr/share/doc/brasil-linux-kernel-mok" \
    "$MOK_PACKAGE_ROOT/usr/bin" "$MOK_PACKAGE_ROOT/usr/libexec" \
    "$MOK_PACKAGE_ROOT/usr/share/applications" "$MOK_PACKAGE_ROOT/etc/xdg/autostart" \
    "$MOK_PACKAGE_ROOT/etc/initramfs/post-update.d"
cat >"$MOK_PACKAGE_ROOT/DEBIAN/control" <<'EOF'
Package: brasil-linux-kernel-mok
Version: 1.1.4
Architecture: all
Maintainer: BRASIL Linux Project <noreply@github.com>
Section: admin
Priority: optional
Depends: mokutil, openssl, kdialog | zenity, pkexec, grub2-common
Description: Secure Boot enrollment assistant for BRASIL Linux upstream kernel
 Installs the public kernel signing certificate and a first-login assistant
 for KDE Plasma or Xfce to request MOK enrollment and activate the signed kernel.
 The user must explicitly approve the key in UEFI MokManager.
EOF
openssl x509 -in "$WORK_ROOT/mok-certificate.pem" -outform DER \
    -out "$MOK_PACKAGE_ROOT/usr/share/keyrings/brasil-linux-kernel-mok.der"
# The desktop assistant runs as the logged-in user and calls mokutil --test-key.
# This public certificate must therefore be readable without root privileges.
chmod 0644 "$MOK_PACKAGE_ROOT/usr/share/keyrings/brasil-linux-kernel-mok.der"
[[ "$(stat -c '%a' "$MOK_PACKAGE_ROOT/usr/share/keyrings/brasil-linux-kernel-mok.der")" == "644" ]] ||
    fail "O certificado público MOK precisa ser legível pelo usuário normal."
install -m 0644 "$WORK_ROOT/mok-certificate.pem" \
    "$MOK_PACKAGE_ROOT/usr/share/keyrings/brasil-linux-kernel-mok.pem"
install -m 0755 "$ROOT/scripts/brasil-linux-kernel-mok-assistant.sh" \
    "$MOK_PACKAGE_ROOT/usr/bin/brasil-linux-kernel-mok-assistant"
install -m 0755 "$ROOT/scripts/brasil-linux-kernel-mok-root.sh" \
    "$MOK_PACKAGE_ROOT/usr/libexec/brasil-linux-kernel-mok"
install -m 0644 "$ROOT/build/brasil-kernel-mok/assistant.desktop" \
    "$MOK_PACKAGE_ROOT/usr/share/applications/brasil-linux-kernel-mok-assistant.desktop"
install -m 0644 "$ROOT/build/brasil-kernel-mok/autostart.desktop" \
    "$MOK_PACKAGE_ROOT/etc/xdg/autostart/brasil-linux-kernel-mok-assistant.desktop"
install -m 0755 "$ROOT/scripts/brasil-linux-kernel-grub-default.sh" \
    "$MOK_PACKAGE_ROOT/usr/libexec/brasil-linux-kernel-grub-default"
install -m 0755 "$ROOT/build/brasil-kernel-mok/brasil-grub-default" \
    "$MOK_PACKAGE_ROOT/etc/initramfs/post-update.d/brasil-grub-default"
cat >"$MOK_PACKAGE_ROOT/DEBIAN/postinst" <<'EOF'
#!/bin/sh
set -eu

case "${1:-}" in
    configure)
        # On an installed system, immediately repair a stale pinned kernel.
        # During ISO construction no target GRUB menu exists yet; Calamares
        # establishes the signed Debian default later in the target system.
        if [ -s /boot/grub/grub.cfg ] &&
            [ -f /etc/default/grub ] && [ ! -L /etc/default/grub ]; then
            /usr/libexec/brasil-linux-kernel-grub-default --refresh
        fi
        ;;
esac

exit 0
EOF
chmod 0755 "$MOK_PACKAGE_ROOT/DEBIAN/postinst"
cat >"$MOK_PACKAGE_ROOT/usr/share/doc/brasil-linux-kernel-mok/README" <<'EOF'
BRASIL Linux kernel Secure Boot assistant

On first KDE Plasma or Xfce login, the assistant explains how to authorize
the BRASIL Linux kernel signing key. It uses KDialog on KDE and Zenity on
Xfce. It asks for a one-time password, then uses mokutil to
queue the public certificate for enrollment. The user must restart and
explicitly confirm Enroll MOK in UEFI MokManager.

After enrollment, the assistant verifies the key with mokutil --test-key.
Only then can it offer to make the BRASIL Linux 6.18 kernel the GRUB default.
The Debian-signed kernel remains installed as a recovery option.

After a kernel update, the Debian initramfs post-update hook refreshes
GRUB_TOP_LEVEL before Debian's own zz-update-grub hook rebuilds grub.cfg.
Before MOK enrollment, the newest bootable Debian amd64 kernel remains the
default. After Secure Boot is enabled and the MOK key is enrolled, the newest
bootable BRASIL 6.18 kernel becomes the default automatically. Older Debian
kernels remain available in the GRUB advanced menu.

The assistant never disables Secure Boot and never stores or ships the
private signing key. For manual enrollment, use:

  sudo mokutil --import /usr/share/keyrings/brasil-linux-kernel-mok.der

The private signing key is never included in this package.
EOF
MOK_PACKAGE_VERSION="1.1.4"
MOK_PACKAGE="$ARTIFACT_DIR/brasil-linux-kernel-mok_${MOK_PACKAGE_VERSION}_all.deb"
dpkg-deb --root-owner-group --build "$MOK_PACKAGE_ROOT" "$MOK_PACKAGE" >/dev/null

META_ROOT="$WORK_ROOT/meta-package"
install -d -m 0755 "$META_ROOT/DEBIAN"
cat >"$META_ROOT/DEBIAN/control" <<EOF
Package: linux-brasil-6.18
Version: $DEBIAN_PACKAGE_VERSION
Architecture: amd64
Maintainer: BRASIL Linux Project <noreply@github.com>
Section: kernel
Priority: optional
Depends: linux-image-$KERNEL_RELEASE (= $DEBIAN_PACKAGE_VERSION), linux-headers-$KERNEL_RELEASE (= $DEBIAN_PACKAGE_VERSION), brasil-linux-kernel-mok (= $MOK_PACKAGE_VERSION)
Description: BRASIL Linux upstream Linux 6.18 LTS kernel and headers
 Installs the unmodified upstream Linux 6.18 LTS kernel packaged for Debian,
 with the matching headers and the public BRASIL Linux Secure Boot certificate.
EOF
META_PACKAGE="$ARTIFACT_DIR/linux-brasil-6.18"_"$DEBIAN_PACKAGE_VERSION"_"$EXPECTED_ARCH".deb
dpkg-deb --root-owner-group --build "$META_ROOT" "$META_PACKAGE" >/dev/null

for package_file in "$ARTIFACT_DIR"/*.deb; do
    dpkg-deb --info "$package_file" >/dev/null
done
(
    cd "$ARTIFACT_DIR"
    sha256sum ./*.deb >SHA256SUMS
)

cat >"$ARTIFACT_DIR/BUILD-MANIFEST.txt" <<EOF
Source: https://cdn.kernel.org/pub/linux/kernel/v6.x/linux-$VERSION.tar.xz
Source signature: https://cdn.kernel.org/pub/linux/kernel/v6.x/linux-$VERSION.tar.sign
Kernel.org release-signing key fingerprint: $EXPECTED_KERNEL_SIGNER_FINGERPRINT
Kernel version: $VERSION
Kernel release: $KERNEL_RELEASE
Kernel source changes: none; no patches are applied
Kernel configuration source: build/kernel-config/amd64-debian-trixie.config
Kernel configuration source SHA-256: $(sha256sum "$DEBIAN_KERNEL_CONFIG" | awk '{print $1}')
Kernel configuration: Debian Trixie amd64 6.12.123 baseline migrated to Linux 6.18 with make olddefconfig; live-boot and Secure Boot requirements applied
Architecture: $EXPECTED_ARCH
Debian package version: $DEBIAN_PACKAGE_VERSION
Image package: $(basename "$FINAL_IMAGE_PACKAGE")
Headers package: $(basename "$FINAL_HEADERS_PACKAGE")
Meta package: $(basename "$META_PACKAGE")
MOK certificate/assistant package version: $MOK_PACKAGE_VERSION
MOK certificate package: $(basename "$MOK_PACKAGE")
MOK certificate SHA-256: $(openssl x509 -in "$WORK_ROOT/mok-certificate.pem" -outform DER | sha256sum | awk '{print $1}')
Modules signed with the BRASIL Linux MOK key: $module_count
EFI image signed with sbsign and verified with sbverify: yes
EOF

echo "Pacotes upstream BRASIL Linux construídos e verificados:"
printf ' - %s\n' "$ARTIFACT_DIR"/*.deb
echo "Kernel release: $KERNEL_RELEASE"
echo "Módulos assinados: $module_count"
echo "Manifesto: $ARTIFACT_DIR/BUILD-MANIFEST.txt"
echo "SHA256SUMS: $ARTIFACT_DIR/SHA256SUMS"
