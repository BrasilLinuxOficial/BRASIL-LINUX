#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TEMP_ROOT="$(mktemp -d)"
trap 'rm -rf "$TEMP_ROOT"' EXIT

ARTIFACT_DIR="$TEMP_ROOT/artifact"
IMAGE_ROOT="$TEMP_ROOT/image-package"
HEADERS_ROOT="$TEMP_ROOT/headers-package"
INCLUDES_ROOT="$TEMP_ROOT/includes.chroot"
VERIFY_ROOT="$TEMP_ROOT/extracted"
METADATA_FILE="$TEMP_ROOT/kernel-metadata.txt"
mkdir -p "$ARTIFACT_DIR" "$IMAGE_ROOT/DEBIAN" "$HEADERS_ROOT/DEBIAN" "$TEMP_ROOT/bin"

cat > "$TEMP_ROOT/bin/sbverify" <<'SH'
#!/usr/bin/env bash
set -Eeuo pipefail
case "$1" in
    --cert) [[ -s "$2" && -s "$3" ]] ;;
    --list) [[ -s "$2" ]] ;;
    *) exit 2 ;;
esac
SH
cat > "$TEMP_ROOT/bin/modinfo" <<'SH'
#!/usr/bin/env bash
set -Eeuo pipefail
[[ "$1" == "-F" && "$2" == "signer" && -s "$3" ]]
printf '%s\n' "PBK synthetic build signer"
SH
chmod 0755 "$TEMP_ROOT/bin/sbverify" "$TEMP_ROOT/bin/modinfo"
export PATH="$TEMP_ROOT/bin:$PATH"

KERNEL_RELEASE="6.18.4-pbk"
PACKAGE_VERSION="6.18.4-1"
cat > "$IMAGE_ROOT/DEBIAN/control" <<EOF
Package: linux-image-$KERNEL_RELEASE
Version: $PACKAGE_VERSION
Architecture: amd64
Maintainer: BRASIL Linux test
Description: Synthetic PBK 6.18 kernel image for integration tests
EOF
mkdir -p "$IMAGE_ROOT/boot" "$IMAGE_ROOT/lib/modules/$KERNEL_RELEASE/kernel/drivers/test"
printf 'synthetic EFI image\n' > "$IMAGE_ROOT/boot/vmlinuz-$KERNEL_RELEASE"
cat > "$IMAGE_ROOT/boot/config-$KERNEL_RELEASE" <<'EOF'
CONFIG_EFI_STUB=y
CONFIG_MODULE_SIG=y
CONFIG_MODULE_SIG_ALL=y
CONFIG_MODULE_SIG_HASH="sha512"
CONFIG_SYSTEM_TRUSTED_KEYRING=y
CONFIG_SECONDARY_TRUSTED_KEYRING=y
CONFIG_INTEGRITY_MACHINE_KEYRING=y
CONFIG_LOAD_UEFI_KEYS=y
EOF
printf 'synthetic signed module\n' > "$IMAGE_ROOT/lib/modules/$KERNEL_RELEASE/kernel/drivers/test/test.ko"
IMAGE_PACKAGE="$ARTIFACT_DIR/linux-image-6.18.4-pbk-brasil-signed.deb"
dpkg-deb --root-owner-group --build "$IMAGE_ROOT" "$IMAGE_PACKAGE" >/dev/null

cat > "$HEADERS_ROOT/DEBIAN/control" <<EOF
Package: linux-headers-$KERNEL_RELEASE
Version: $PACKAGE_VERSION
Architecture: amd64
Maintainer: BRASIL Linux test
Description: Synthetic PBK 6.18 kernel headers for integration tests
EOF
mkdir -p "$HEADERS_ROOT/usr/src/linux-headers-$KERNEL_RELEASE/scripts"
printf '#!/bin/sh\nexit 0\n' > "$HEADERS_ROOT/usr/src/linux-headers-$KERNEL_RELEASE/scripts/sign-file"
chmod 0755 "$HEADERS_ROOT/usr/src/linux-headers-$KERNEL_RELEASE/scripts/sign-file"
HEADERS_PACKAGE="$ARTIFACT_DIR/linux-headers-6.18.4-pbk_6.18.4-1_amd64.deb"
dpkg-deb --root-owner-group --build "$HEADERS_ROOT" "$HEADERS_PACKAGE" >/dev/null

openssl req -x509 -newkey rsa:2048 -nodes \
    -keyout "$ARTIFACT_DIR/test-private.key" \
    -out "$ARTIFACT_DIR/brasil-linux-kernel-mok.pem" \
    -days 2 -subj "/CN=BRASIL Linux test MOK" \
    -addext "keyUsage=critical,digitalSignature" \
    -addext "extendedKeyUsage=codeSigning" >/dev/null 2>&1
openssl x509 -in "$ARTIFACT_DIR/brasil-linux-kernel-mok.pem" -outform DER \
    -out "$ARTIFACT_DIR/brasil-linux-kernel-mok.der"
rm -f "$ARTIFACT_DIR/test-private.key"

cat > "$ARTIFACT_DIR/BUILD-MANIFEST.txt" <<'EOF'
Provider: Pre Built Kernels
Kernel series: 6.18 LTS
Kernel.org source: https://cdn.kernel.org/pub/linux/kernel/v6.x/linux-6.18.4.tar.xz
Source policy: provider states it builds the original/unmodified kernel.org source.
EOF
cat > "$ARTIFACT_DIR/MOK-ENROLLMENT.txt" <<'EOF'
BRASIL Linux MOK enrollment for PBK 6.18 LTS
sudo mokutil --import /usr/share/keyrings/brasil-linux-kernel-mok.der
EOF
cat > "$ARTIFACT_DIR/PBK-SOURCE-METADATA.json" <<'EOF'
{"version":"6.18.4","moniker":"longterm"}
EOF
(
    cd "$ARTIFACT_DIR"
    sha256sum ./*.deb ./*.der ./*.pem ./*.txt ./*.json > SHA256SUMS
)

bash "$ROOT/scripts/prepare-prebuilt-kernel-iso-bundle.sh" \
    "$ARTIFACT_DIR" "$INCLUDES_ROOT" "$VERIFY_ROOT" "$METADATA_FILE"

BUNDLE_DIR="$INCLUDES_ROOT/usr/share/brasil-linux/kernel-packages"
[[ -s "$BUNDLE_DIR/linux-image-6.18.4-pbk-brasil-signed.deb" ]]
[[ -s "$BUNDLE_DIR/linux-headers-6.18.4-pbk_6.18.4-1_amd64.deb" ]]
[[ -s "$BUNDLE_DIR/brasil-linux-kernel-mok.der" ]]
[[ -s "$INCLUDES_ROOT/usr/share/keyrings/brasil-linux-kernel-mok.der" ]]
[[ -s "$INCLUDES_ROOT/usr/share/keyrings/brasil-linux-kernel-mok.pem" ]]
[[ -s "$INCLUDES_ROOT/usr/share/doc/brasil-linux-prebuilt-kernel/BUILD-MANIFEST.txt" ]]
[[ -s "$INCLUDES_ROOT/usr/share/doc/brasil-linux-prebuilt-kernel/MOK-ENROLLMENT.txt" ]]
(
    cd "$BUNDLE_DIR"
    sha256sum --check SHA256SUMS
)
grep -Fxq "kernel_release=$KERNEL_RELEASE" "$METADATA_FILE"
grep -Fxq "headers_package_name=linux-headers-$KERNEL_RELEASE" "$METADATA_FILE"
grep -Fq "/usr/share/keyrings/brasil-linux-kernel-mok.der" "$INCLUDES_ROOT/usr/share/doc/brasil-linux-prebuilt-kernel/MOK-ENROLLMENT.txt"

BAD_ARTIFACT_DIR="$TEMP_ROOT/tampered-artifact"
BAD_INCLUDES_ROOT="$TEMP_ROOT/tampered-includes"
cp -a "$ARTIFACT_DIR" "$BAD_ARTIFACT_DIR"
printf 'tampering\n' >> "$BAD_ARTIFACT_DIR/BUILD-MANIFEST.txt"
if bash "$ROOT/scripts/prepare-prebuilt-kernel-iso-bundle.sh" \
    "$BAD_ARTIFACT_DIR" "$BAD_INCLUDES_ROOT" "$TEMP_ROOT/tampered-extract" "$TEMP_ROOT/tampered-metadata" \
    >/dev/null 2>&1; then
    echo "ERRO: o helper aceitou artefato PBK com SHA256 adulterado." >&2
    exit 1
fi

echo "Teste de integração do pacote PBK 6.18 LTS na ISO: aprovado."
