#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TEMP_ROOT="$(mktemp -d)"
trap 'rm -rf "$TEMP_ROOT"' EXIT

ARTIFACT_DIR="$TEMP_ROOT/artifact"
PACKAGE_ROOT="$TEMP_ROOT/package"
INCLUDES_ROOT="$TEMP_ROOT/includes.chroot"
VERIFY_ROOT="$TEMP_ROOT/extracted"
METADATA_FILE="$TEMP_ROOT/zabbly-metadata.txt"
mkdir -p "$ARTIFACT_DIR" "$PACKAGE_ROOT/DEBIAN" "$TEMP_ROOT/bin"

cat >"$TEMP_ROOT/bin/sbverify" <<'SH'
#!/usr/bin/env bash
set -Eeuo pipefail
case "$1" in
    --cert)
        [[ -s "$2" && -s "$3" ]]
        ;;
    --list)
        [[ -s "$2" ]]
        ;;
    *)
        exit 2
        ;;
esac
SH
chmod 0755 "$TEMP_ROOT/bin/sbverify"
export PATH="$TEMP_ROOT/bin:$PATH"

KERNEL_RELEASE="6.18.4-zabbly+"
cat >"$PACKAGE_ROOT/DEBIAN/control" <<EOF
Package: linux-image-$KERNEL_RELEASE
Version: 202612240226~amd64~debian13
Architecture: amd64
Maintainer: BRASIL Linux test
Description: Synthetic signed Zabbly kernel package for integration tests
EOF
mkdir -p "$PACKAGE_ROOT/boot" "$PACKAGE_ROOT/lib/modules/$KERNEL_RELEASE/kernel/drivers/test"
printf 'synthetic EFI image\n' >"$PACKAGE_ROOT/boot/vmlinuz-$KERNEL_RELEASE"
cat >"$PACKAGE_ROOT/boot/config-$KERNEL_RELEASE" <<'EOF'
CONFIG_EFI_STUB=y
CONFIG_MODULE_SIG=y
CONFIG_MODULE_SIG_ALL=y
CONFIG_MODULE_SIG_HASH="sha512"
CONFIG_SYSTEM_TRUSTED_KEYRING=y
CONFIG_SECONDARY_TRUSTED_KEYRING=y
CONFIG_INTEGRITY_MACHINE_KEYRING=y
CONFIG_LOAD_UEFI_KEYS=y
EOF
printf 'synthetic signed module\n' >"$PACKAGE_ROOT/lib/modules/$KERNEL_RELEASE/kernel/drivers/test/test.ko"
KERNEL_PACKAGE="$ARTIFACT_DIR/linux-image-$KERNEL_RELEASE-brasil-signed.deb"
dpkg-deb --root-owner-group --build "$PACKAGE_ROOT" "$KERNEL_PACKAGE" >/dev/null

openssl req -x509 -newkey rsa:2048 -nodes \
    -keyout "$ARTIFACT_DIR/test-private.key" \
    -out "$ARTIFACT_DIR/brasil-linux-kernel-mok.pem" \
    -days 2 -subj "/CN=BRASIL Linux test MOK" \
    -addext "keyUsage=critical,digitalSignature" \
    -addext "extendedKeyUsage=codeSigning" >/dev/null 2>&1
openssl x509 -in "$ARTIFACT_DIR/brasil-linux-kernel-mok.pem" -outform DER \
    -out "$ARTIFACT_DIR/brasil-linux-kernel-mok.der"
rm -f "$ARTIFACT_DIR/test-private.key"

printf 'synthetic Zabbly build manifest\n' >"$ARTIFACT_DIR/BUILD-MANIFEST.txt"
cat >"$ARTIFACT_DIR/MOK-ENROLLMENT.txt" <<'EOF'
BRASIL Linux MOK enrollment and Zabbly kernel

sudo mokutil --import brasil-linux-kernel-mok.der
sudo mokutil --test-key brasil-linux-kernel-mok.der
EOF
cp "$PACKAGE_ROOT/boot/config-$KERNEL_RELEASE" "$ARTIFACT_DIR/kernel-config-$KERNEL_RELEASE"
(
    cd "$ARTIFACT_DIR"
    sha256sum ./*.deb ./*.der ./*.pem ./*.txt ./kernel-config-* >SHA256SUMS
)

bash "$ROOT/scripts/prepare-zabbly-kernel-iso-bundle.sh" \
    "$ARTIFACT_DIR" "$INCLUDES_ROOT" "$VERIFY_ROOT" "$METADATA_FILE"

BUNDLE_DIR="$INCLUDES_ROOT/usr/share/brasil-linux/kernel-packages"
[[ -s "$BUNDLE_DIR/$(basename "$KERNEL_PACKAGE")" ]]
[[ -s "$BUNDLE_DIR/brasil-linux-kernel-mok.der" ]]
[[ -s "$INCLUDES_ROOT/usr/share/keyrings/brasil-linux-kernel-mok.der" ]]
[[ -s "$INCLUDES_ROOT/usr/share/keyrings/brasil-linux-kernel-mok.pem" ]]
[[ -s "$INCLUDES_ROOT/usr/share/doc/brasil-linux-zabbly-kernel/BUILD-MANIFEST.txt" ]]
[[ -s "$INCLUDES_ROOT/usr/share/doc/brasil-linux-zabbly-kernel/MOK-ENROLLMENT.txt" ]]
(
    cd "$BUNDLE_DIR"
    sha256sum --check SHA256SUMS
)
grep -Fq '/usr/share/keyrings/brasil-linux-kernel-mok.der' "$INCLUDES_ROOT/usr/share/doc/brasil-linux-zabbly-kernel/MOK-ENROLLMENT.txt"
grep -Fxq "package_name=linux-image-$KERNEL_RELEASE" "$METADATA_FILE"
grep -Fxq "kernel_release=$KERNEL_RELEASE" "$METADATA_FILE"

BAD_ARTIFACT_DIR="$TEMP_ROOT/tampered-artifact"
BAD_INCLUDES_ROOT="$TEMP_ROOT/tampered-includes"
cp -a "$ARTIFACT_DIR" "$BAD_ARTIFACT_DIR"
printf 'tampering\n' >>"$BAD_ARTIFACT_DIR/BUILD-MANIFEST.txt"
if bash "$ROOT/scripts/prepare-zabbly-kernel-iso-bundle.sh" \
    "$BAD_ARTIFACT_DIR" "$BAD_INCLUDES_ROOT" "$TEMP_ROOT/tampered-extract" "$TEMP_ROOT/tampered-metadata" \
    >/dev/null 2>&1; then
    echo "ERRO: o helper aceitou um artefato com SHA256 adulterado." >&2
    exit 1
fi

echo "Teste de integração do bundle Zabbly na ISO: aprovado."
