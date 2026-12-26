#!/usr/bin/env bash
set -Eeuo pipefail
umask 077

EXPECTED_ZABBLY_FINGERPRINT="4EFC590696CB15B87C73A3AD82CC8797C838DCFD"
ZABBLY_KEY_URL="https://pkgs.zabbly.com/key.asc"
ZABBLY_REPOSITORY="https://pkgs.zabbly.com/kernel/stable"
ZABBLY_SUITE="trixie"
EXPECTED_ARCH="amd64"
KERNEL_MOK_SIGNING_PEM_FILE="${KERNEL_MOK_SIGNING_PEM_FILE:?KERNEL_MOK_SIGNING_PEM_FILE não definido}"
KERNEL_MOK_PASSPHRASE="${KERNEL_MOK_PASSPHRASE:?KERNEL_MOK_PASSPHRASE não definido}"
WORK_ROOT="${RUNNER_TEMP:-${TMPDIR:-/tmp}}/brasil-zabbly-kernel"
ARTIFACT_DIR="${GITHUB_WORKSPACE:-$PWD}/kernel-artifacts"
APT_KEYRING="/etc/apt/keyrings/zabbly.asc"
APT_SOURCE="/etc/apt/sources.list.d/zabbly-kernel-stable.sources"

fail() {
    echo "ERRO: $*" >&2
    exit 1
}
require_config() {
    grep -Fqx "$1" "$KERNEL_CONFIG" || fail "Configuração obrigatória ausente no kernel Zabbly: $1"
}

[[ "$EUID" -eq 0 ]] || fail "Execute em um ambiente Debian Trixie isolado com privilégios de root."
[[ -r "$KERNEL_MOK_SIGNING_PEM_FILE" ]] || fail "Arquivo de assinatura MOK não está legível."
command -v apt-get >/dev/null 2>&1 || fail "apt-get não está disponível."

rm -rf "$WORK_ROOT" "$ARTIFACT_DIR"
install -d -m 0700 "$WORK_ROOT" "$ARTIFACT_DIR"
export DEBIAN_FRONTEND=noninteractive

cleanup() {
    rm -f "$WORK_ROOT/kernel-signing.pem" "$WORK_ROOT/kernel-signing.key" \
        "$WORK_ROOT/kernel-signing.crt" "$WORK_ROOT/public-from-private.pem" \
        "$WORK_ROOT/public-from-certificate.pem" "$WORK_ROOT/vmlinuz.signed"
    unset KERNEL_MOK_PASSPHRASE
}
trap cleanup EXIT

echo "== Instalando ferramentas =="
apt-get update
apt-get install -y --no-install-recommends \
    ca-certificates curl diffutils gnupg kmod openssl sbsigntool xz-utils zstd
for command_name in apt-get apt-cache curl gpg openssl sbsign sbverify modinfo dpkg-deb sha256sum awk find sort stat; do
    command -v "$command_name" >/dev/null 2>&1 || fail "Dependência ausente: $command_name"
done

echo "== Verificando a chave APT oficial do Zabbly =="
curl --fail --location --retry 5 --retry-all-errors "$ZABBLY_KEY_URL" -o "$WORK_ROOT/zabbly.asc"
ZABBLY_FINGERPRINT="$(gpg --batch --with-colons --show-keys "$WORK_ROOT/zabbly.asc" | awk -F: '$1 == "fpr" { print toupper($10); exit }')"
[[ "$ZABBLY_FINGERPRINT" == "$EXPECTED_ZABBLY_FINGERPRINT" ]] || fail "Fingerprint Zabbly inesperado: $ZABBLY_FINGERPRINT"
install -d -m 0755 /etc/apt/keyrings
install -m 0644 "$WORK_ROOT/zabbly.asc" "$APT_KEYRING"

cat >"$APT_SOURCE" <<EOF
Types: deb
URIs: $ZABBLY_REPOSITORY
Suites: $ZABBLY_SUITE
Components: main
Architectures: $EXPECTED_ARCH
Signed-By: $APT_KEYRING
EOF
chmod 0644 "$APT_SOURCE"

echo "== Atualizando índices APT com autenticação obrigatória =="
apt-get -o Acquire::Retries=5 -o Acquire::https::Timeout=30 -o APT::Update::Error-Mode=any update
echo "== Selecionando exclusivamente o kernel Zabbly 6.18 LTS para Debian Trixie amd64 =="
apt-cache pkgnames |
    grep -E '^linux-image-6\\.18([.-][0-9]+)*-zabbly\\+$' |
    LC_ALL=C sort -V > "$WORK_ROOT/zabbly-6.18-image-packages.txt"
ZABBLY_IMAGE_PACKAGE_NAME="$(tail -n 1 "$WORK_ROOT/zabbly-6.18-image-packages.txt")"
[[ -n "$ZABBLY_IMAGE_PACKAGE_NAME" ]] || fail "O repositório Zabbly não publicou pacote linux-image da série 6.18 LTS para Trixie amd64."
apt-cache policy "$ZABBLY_IMAGE_PACKAGE_NAME" | tee "$WORK_ROOT/zabbly-image-package-policy.txt"
ZABBLY_IMAGE_PACKAGE_CANDIDATE="$(apt-cache policy "$ZABBLY_IMAGE_PACKAGE_NAME" | awk '/Candidate:/ { print $2; exit }')"
[[ -n "$ZABBLY_IMAGE_PACKAGE_CANDIDATE" && "$ZABBLY_IMAGE_PACKAGE_CANDIDATE" != "(none)" ]] ||
    fail "O pacote selecionado da série 6.18 LTS não possui candidato APT autenticado."
ZABBLY_CANDIDATE="6.18 LTS"
ZABBLY_IMAGE_CANDIDATE="$ZABBLY_IMAGE_PACKAGE_CANDIDATE"
echo "Série obrigatória: $ZABBLY_CANDIDATE"
echo "Pacote selecionado: $ZABBLY_IMAGE_PACKAGE_NAME"
echo "Versão Debian do pacote: $ZABBLY_IMAGE_CANDIDATE"
echo "== Baixando somente a imagem Zabbly 6.18 LTS selecionada =="
apt-get --download-only install -y --no-install-recommends "$ZABBLY_IMAGE_PACKAGE_NAME"

IMAGE_PACKAGE=""
IMAGE_COUNT=0
for package_file in /var/cache/apt/archives/*.deb; do
    [[ -f "$package_file" ]] || continue
    package_name="$(dpkg-deb -f "$package_file" Package)"
    package_arch="$(dpkg-deb -f "$package_file" Architecture)"
    if [[ "$package_name" == "$ZABBLY_IMAGE_PACKAGE_NAME" && "$package_arch" == "$EXPECTED_ARCH" ]]; then
        IMAGE_PACKAGE="$package_file"
        IMAGE_COUNT=$((IMAGE_COUNT + 1))
    fi
done
[[ "$IMAGE_COUNT" -eq 1 ]] || fail "Esperava exatamente o pacote de imagem $ZABBLY_IMAGE_PACKAGE_NAME amd64; encontrei $IMAGE_COUNT."

ORIGINAL_PACKAGE_NAME="$(dpkg-deb -f "$IMAGE_PACKAGE" Package)"
ORIGINAL_PACKAGE_VERSION="$(dpkg-deb -f "$IMAGE_PACKAGE" Version)"
ORIGINAL_PACKAGE_ARCH="$(dpkg-deb -f "$IMAGE_PACKAGE" Architecture)"
ORIGINAL_PACKAGE_SHA256="$(sha256sum "$IMAGE_PACKAGE" | awk '{print $1}')"
[[ "$ORIGINAL_PACKAGE_ARCH" == "$EXPECTED_ARCH" ]] || fail "Arquitetura inesperada: $ORIGINAL_PACKAGE_ARCH"
echo "Pacote: $ORIGINAL_PACKAGE_NAME"
echo "Versão: $ORIGINAL_PACKAGE_VERSION"
echo "SHA-256 original autenticado pelo APT: $ORIGINAL_PACKAGE_SHA256"

echo "== Preparando a chave MOK do BRASIL Linux =="
install -m 0600 "$KERNEL_MOK_SIGNING_PEM_FILE" "$WORK_ROOT/kernel-signing.pem"
awk '/-----BEGIN CERTIFICATE-----/ { p=1 } p { print } /-----END CERTIFICATE-----/ && p { exit }' \
    "$WORK_ROOT/kernel-signing.pem" >"$WORK_ROOT/kernel-signing.crt"
test -s "$WORK_ROOT/kernel-signing.crt" || fail "Certificado X.509 ausente no PEM combinado."

openssl pkey -in "$WORK_ROOT/kernel-signing.pem" -passin env:KERNEL_MOK_PASSPHRASE -check -noout
openssl pkey -in "$WORK_ROOT/kernel-signing.pem" -passin env:KERNEL_MOK_PASSPHRASE -pubout -out "$WORK_ROOT/public-from-private.pem"
openssl x509 -in "$WORK_ROOT/kernel-signing.crt" -pubkey -noout -out "$WORK_ROOT/public-from-certificate.pem"
cmp -s "$WORK_ROOT/public-from-private.pem" "$WORK_ROOT/public-from-certificate.pem" || fail "Chave privada não corresponde ao certificado MOK."
openssl x509 -in "$WORK_ROOT/kernel-signing.crt" -checkend 0 -noout || fail "Certificado MOK expirado ou inválido."
openssl x509 -in "$WORK_ROOT/kernel-signing.crt" -noout -ext keyUsage | grep -qi "Digital Signature" || fail "Certificado sem keyUsage digitalSignature."
openssl x509 -in "$WORK_ROOT/kernel-signing.crt" -noout -ext extendedKeyUsage | grep -qi "Code Signing" || fail "Certificado sem extendedKeyUsage codeSigning."
openssl pkey -in "$WORK_ROOT/kernel-signing.pem" -passin env:KERNEL_MOK_PASSPHRASE -out "$WORK_ROOT/kernel-signing.key"
chmod 0600 "$WORK_ROOT/kernel-signing.key"

openssl x509 -in "$WORK_ROOT/kernel-signing.crt" -outform DER -out "$ARTIFACT_DIR/brasil-linux-kernel-mok.der"
openssl x509 -in "$WORK_ROOT/kernel-signing.crt" -out "$ARTIFACT_DIR/brasil-linux-kernel-mok.pem"
chmod 0644 "$ARTIFACT_DIR/brasil-linux-kernel-mok.der" "$ARTIFACT_DIR/brasil-linux-kernel-mok.pem"
openssl x509 -in "$WORK_ROOT/kernel-signing.crt" -noout -subject -fingerprint -sha256

echo "== Extraindo e verificando a configuração binária Zabbly =="
IMAGE_STAGE="$WORK_ROOT/image-package"
install -d -m 0755 "$IMAGE_STAGE"
dpkg-deb --raw-extract "$IMAGE_PACKAGE" "$IMAGE_STAGE"
[[ -d "$IMAGE_STAGE/lib/modules" ]] || fail "Pacote Zabbly não contém /lib/modules."
KERNEL_MODULE_DIR="$(find "$IMAGE_STAGE/lib/modules" -mindepth 1 -maxdepth 1 -type d -print -quit)"
[[ -n "$KERNEL_MODULE_DIR" ]] || fail "Diretório de módulos do kernel não encontrado."
KERNEL_RELEASE="$(basename "$KERNEL_MODULE_DIR")"
[[ "$KERNEL_RELEASE" =~ ^6\\.18([.-][0-9]+)*-zabbly\\+$ ]] ||
    fail "Kernel Zabbly inesperado: $KERNEL_RELEASE; a build exige exclusivamente 6.18 LTS."
KERNEL_IMAGE="$IMAGE_STAGE/boot/vmlinuz-$KERNEL_RELEASE"
KERNEL_CONFIG="$IMAGE_STAGE/boot/config-$KERNEL_RELEASE"
[[ -s "$KERNEL_IMAGE" ]] || fail "Imagem EFI ausente: $KERNEL_IMAGE"
[[ -s "$KERNEL_CONFIG" ]] || fail "Configuração compilada ausente: $KERNEL_CONFIG"

require_config "CONFIG_EFI_STUB=y"
require_config "CONFIG_MODULE_SIG=y"
require_config "CONFIG_MODULE_SIG_ALL=y"
require_config 'CONFIG_MODULE_SIG_HASH="sha512"'
require_config "CONFIG_SYSTEM_TRUSTED_KEYRING=y"
require_config "CONFIG_SECONDARY_TRUSTED_KEYRING=y"
require_config "CONFIG_INTEGRITY_MACHINE_KEYRING=y"
require_config "CONFIG_LOAD_UEFI_KEYS=y"

echo "Kernel release: $KERNEL_RELEASE"
grep -E '^CONFIG_(EFI_STUB|MODULE_SIG|MODULE_SIG_ALL|MODULE_SIG_HASH|SYSTEM_TRUSTED_KEYRING|SECONDARY_TRUSTED_KEYRING|INTEGRITY_MACHINE_KEYRING|LOAD_UEFI_KEYS)=' "$KERNEL_CONFIG"

echo "== Verificando as assinaturas dos módulos Zabbly =="
module_count=0
first_module_signer=""
while IFS= read -r -d '' module_file; do
    signer="$(modinfo -F signer "$module_file" 2>/dev/null || true)"
    [[ -n "$signer" ]] || fail "Módulo sem assinatura: $module_file"
    [[ -n "$first_module_signer" ]] || first_module_signer="$signer"
    module_count=$((module_count + 1))
done < <(find "$KERNEL_MODULE_DIR" -type f \( -name '*.ko' -o -name '*.ko.xz' -o -name '*.ko.zst' -o -name '*.ko.gz' \) -print0)
[[ "$module_count" -gt 0 ]] || fail "Nenhum módulo encontrado para verificar."
echo "Módulos verificados: $module_count"
echo "Assinante do primeiro módulo: $first_module_signer"

echo "== Assinando somente a imagem EFI do kernel com a chave MOK do BRASIL Linux =="
sbsign --key "$WORK_ROOT/kernel-signing.key" --cert "$WORK_ROOT/kernel-signing.crt" \
    --output "$WORK_ROOT/vmlinuz.signed" "$KERNEL_IMAGE"
install -m "$(stat -c '%a' "$KERNEL_IMAGE")" "$WORK_ROOT/vmlinuz.signed" "$KERNEL_IMAGE"
sbverify --cert "$WORK_ROOT/kernel-signing.crt" "$KERNEL_IMAGE"
sbverify --list "$KERNEL_IMAGE"

echo "== Atualizando os checksums internos do pacote Debian =="
(
    cd "$IMAGE_STAGE"
    find . -type f ! -path './DEBIAN/*' -print0 |
        LC_ALL=C sort -z |
        xargs -0 -r md5sum |
        sed 's#  \./#  #' >DEBIAN/md5sums
    md5sum --quiet --check DEBIAN/md5sums
)

SIGNED_PACKAGE="$ARTIFACT_DIR/linux-image-$KERNEL_RELEASE-brasil-signed.deb"
dpkg-deb --root-owner-group -Zxz -z6 --build "$IMAGE_STAGE" "$SIGNED_PACKAGE"
dpkg-deb --info "$SIGNED_PACKAGE" >/dev/null
SIGNED_PACKAGE_VERSION="$(dpkg-deb -f "$SIGNED_PACKAGE" Version)"
SIGNED_PACKAGE_NAME="$(dpkg-deb -f "$SIGNED_PACKAGE" Package)"
[[ "$SIGNED_PACKAGE_NAME" == "$ORIGINAL_PACKAGE_NAME" ]] || fail "Nome do pacote mudou durante o reempacotamento."
[[ "$SIGNED_PACKAGE_VERSION" == "$ORIGINAL_PACKAGE_VERSION" ]] || fail "Versão Debian mudou durante o reempacotamento."

echo "== Incluindo headers correspondentes, quando disponíveis =="
header_count=0
for package_file in /var/cache/apt/archives/*.deb; do
    [[ -f "$package_file" ]] || continue
    package_name="$(dpkg-deb -f "$package_file" Package)"
    package_arch="$(dpkg-deb -f "$package_file" Architecture)"
    if [[ "$package_name" == linux-headers-*-zabbly+* && "$package_arch" == "$EXPECTED_ARCH" ]]; then
        cp "$package_file" "$ARTIFACT_DIR/"
        header_count=$((header_count + 1))
    fi
done

cp "$KERNEL_CONFIG" "$ARTIFACT_DIR/kernel-config-$KERNEL_RELEASE"
cp "$WORK_ROOT/zabbly-package-policy.txt" "$ARTIFACT_DIR/"
cp "$WORK_ROOT/zabbly-image-package-policy.txt" "$ARTIFACT_DIR/"
SIGNED_PACKAGE_SHA256="$(sha256sum "$SIGNED_PACKAGE" | awk '{print $1}')"
MOK_SHA256="$(openssl x509 -in "$WORK_ROOT/kernel-signing.crt" -noout -fingerprint -sha256)"

cat >"$ARTIFACT_DIR/BUILD-MANIFEST.txt" <<EOF
Distribution target: Debian 13 (Trixie)
Architecture: amd64
Repository: $ZABBLY_REPOSITORY
APT suite: $ZABBLY_SUITE
APT repository signing-key fingerprint: $EXPECTED_ZABBLY_FINGERPRINT
APT verification: apt-get update completed with signature validation enabled
Zabbly metapackage candidate: $ZABBLY_CANDIDATE
Zabbly latest image metapackage candidate: $ZABBLY_IMAGE_CANDIDATE
Original image package: $ORIGINAL_PACKAGE_NAME
Original package version: $ORIGINAL_PACKAGE_VERSION
Original package SHA-256 (before modification): $ORIGINAL_PACKAGE_SHA256
Signed local package: $(basename "$SIGNED_PACKAGE")
Signed local package version: $SIGNED_PACKAGE_VERSION
Signed local package SHA-256: $SIGNED_PACKAGE_SHA256
Kernel release: $KERNEL_RELEASE
Kernel image: /boot/vmlinuz-$KERNEL_RELEASE
MOK certificate: $MOK_SHA256
EFI image signature: sbsign; verified by sbverify using the MOK certificate
In-tree module signature policy: CONFIG_MODULE_SIG_ALL=y
In-tree modules verified: $module_count
First in-tree module signer: $first_module_signer
Matching header packages included: $header_count
The original Zabbly 6.18 LTS image package was downloaded through APT after verification of the signed repository metadata.
The local image package was modified only by adding the BRASIL Linux MOK signature to the EFI kernel image and refreshing DEBIAN/md5sums.
The repackaged .deb is not signed by the Zabbly APT repository; verify SHA256SUMS before installation.
The in-tree Zabbly module signatures were preserved and checked; they were not replaced by the BRASIL Linux MOK.
EOF

cat >"$ARTIFACT_DIR/MOK-ENROLLMENT.txt" <<'EOF'
BRASIL Linux MOK enrollment and Zabbly kernel

The artifact contains the public certificate only. The private signing key and
its passphrase are not included.

1. Verify all downloaded artifacts:
   sha256sum -c SHA256SUMS

2. Enroll the public certificate:
   sudo mokutil --import brasil-linux-kernel-mok.der

3. Reboot. In MokManager, choose "Enroll MOK", review the certificate,
   confirm enrollment, enter the one-time enrollment password, and reboot.

4. Confirm that the certificate is enrolled:
   sudo mokutil --test-key brasil-linux-kernel-mok.der

5. For out-of-tree/DKMS modules signed with a MOK, first review every
   currently enrolled MOK certificate:
   sudo mokutil --list-enrolled

   Only if every listed key is trusted and approved, enable trust for all
   enrolled MOK keys:
   sudo mokutil --trust-mok

   This setting trusts ALL enrolled MOK keys, not just the BRASIL Linux key.
   The command requests an authorization password; reboot and follow any
   MokManager confirmation if shown, then reboot again so the kernel can
   read MokListTrustedRT. This step is optional for Zabbly's in-tree modules:
   their signatures are verified using the public key built into the kernel.

6. Confirm Secure Boot remains enabled:
   sudo mokutil --sb-state

Install the signed package locally, for example:
   sudo apt install ./linux-image-<kernel-release>-brasil-signed.deb

Install the matching linux-headers package from this artifact only if you need
to build out-of-tree/DKMS modules. Do not remove the Debian kernel. Keep it as
the GRUB fallback until the Zabbly kernel has passed physical testing.

Do not install the unsigned linux-zabbly metapackage directly from the external
APT repository while relying on Secure Boot. New upstream kernels must go
through the signed-package workflow before installation.

The Zabbly repository signature authenticates the original downloaded package.
After the EFI image is re-signed and the .deb is repackaged, SHA256SUMS and the
manifest identify the BRASIL Linux artifact; the modified .deb is not an
official Zabbly APT-signed package.
EOF

(
    cd "$ARTIFACT_DIR"
    sha256sum ./*.deb ./*.der ./*.pem ./*.txt ./kernel-config-* >SHA256SUMS
)

echo "== Resultado final =="
dpkg-deb -f "$SIGNED_PACKAGE" Package Version Architecture
sha256sum "$SIGNED_PACKAGE" "$ARTIFACT_DIR/SHA256SUMS"
find "$ARTIFACT_DIR" -maxdepth 1 -type f -printf '%f %s bytes\n' | sort
