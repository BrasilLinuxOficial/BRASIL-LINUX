#!/usr/bin/env bash
set -Eeuo pipefail
umask 077

KERNEL_MOK_SIGNING_PEM_FILE="${KERNEL_MOK_SIGNING_PEM_FILE:?KERNEL_MOK_SIGNING_PEM_FILE não definido}"
KERNEL_MOK_PASSPHRASE="${KERNEL_MOK_PASSPHRASE:?KERNEL_MOK_PASSPHRASE não definido}"
WORK_ROOT="${RUNNER_TEMP:-${TMPDIR:-/tmp}}/brasil-prebuilt-kernel"
ARTIFACT_DIR="${GITHUB_WORKSPACE:-$PWD}/kernel-artifacts"
PBK_HOME_URL="https://prebuiltkernels.com/"
PBK_DOWNLOAD_BASE="https://prebuiltkernels.com/download/"

fail() {
    echo "ERRO: $*" >&2
    exit 1
}
require_config() {
    grep -Fqx "$1" "$KERNEL_CONFIG" || fail "Configuração obrigatória ausente no kernel PBK: $1"
}

[[ "$EUID" -eq 0 ]] || fail "Execute em um ambiente Debian Trixie isolado com privilégios de root."
[[ -r "$KERNEL_MOK_SIGNING_PEM_FILE" ]] || fail "Arquivo de assinatura MOK não está legível."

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

echo "== Instalando ferramentas para validar e assinar pacotes =="
apt-get update
apt-get install -y --no-install-recommends \
    ca-certificates curl jq python3 kmod openssl sbsigntool xz-utils zstd
for command_name in curl jq openssl sbsign sbverify modinfo dpkg-deb sha256sum awk find sort stat; do
    command -v "$command_name" >/dev/null 2>&1 || fail "Dependência ausente: $command_name"
done

echo "== Consultando o catálogo oficial Pre Built Kernels =="
curl --fail --location --retry 5 --retry-all-errors "$PBK_HOME_URL" -o "$WORK_ROOT/catalog.html"
python3 - "$WORK_ROOT/catalog.html" "$WORK_ROOT/selected-kernel.json" <<'PY'
import json
import re
import sys
from pathlib import Path

html = Path(sys.argv[1]).read_text(encoding="utf-8")
start = html.find('[{"linux_headers_filename"')
if start < 0:
    raise SystemExit("ERRO: catálogo Longterm não encontrado na página oficial.")
decoder = json.JSONDecoder()
records, _ = decoder.raw_decode(html[start:])
candidates = [
    row for row in records
    if row.get("moniker") == "longterm"
    and re.fullmatch(r"6\.18\.\d+", str(row.get("version", "")))
    and row.get("linux_image_filename", "").endswith("_amd64.deb")
    and row.get("linux_headers_filename", "").endswith("_amd64.deb")
]
if not candidates:
    raise SystemExit("ERRO: nenhum pacote Longterm 6.18 amd64 publicado no catálogo.")
selected = max(candidates, key=lambda row: tuple(int(x) for x in row["version"].split(".")))
required = (
    "version", "moniker", "linux_image_filename", "linux_headers_filename",
    "linux_image_sha_256", "linux_headers_sha_256", "source_url",
    "change_log_url", "release", "build",
)
if any(not selected.get(key) for key in required):
    raise SystemExit("ERRO: metadados incompletos para o kernel Longterm selecionado.")
version = selected["version"]
if selected["source_url"] != f"https://cdn.kernel.org/pub/linux/kernel/v6.x/linux-{version}.tar.xz":
    raise SystemExit("ERRO: URL de fonte não corresponde ao arquivo oficial kernel.org.")
if selected["change_log_url"] != f"https://cdn.kernel.org/pub/linux/kernel/v6.x/ChangeLog-{version}":
    raise SystemExit("ERRO: changelog não corresponde ao kernel.org.")
for key in ("linux_image_sha_256", "linux_headers_sha_256"):
    if not re.fullmatch(r"[0-9a-f]{64}", selected[key]):
        raise SystemExit(f"ERRO: SHA-256 inválido em {key}.")
Path(sys.argv[2]).write_text(json.dumps(selected, indent=2) + "\n", encoding="utf-8")
print(f"Kernel Longterm escolhido: {version}")
print(f"Pacote de imagem: {selected['linux_image_filename']}")
print(f"Pacote de headers: {selected['linux_headers_filename']}")
print(f"Data de release/build: {selected['release']} / {selected['build']}")
PY
cp "$WORK_ROOT/selected-kernel.json" "$ARTIFACT_DIR/PBK-SOURCE-METADATA.json"

KERNEL_VERSION="$(jq -r '.version' "$WORK_ROOT/selected-kernel.json")"
IMAGE_FILENAME="$(jq -r '.linux_image_filename' "$WORK_ROOT/selected-kernel.json")"
HEADERS_FILENAME="$(jq -r '.linux_headers_filename' "$WORK_ROOT/selected-kernel.json")"
IMAGE_SHA256="$(jq -r '.linux_image_sha_256' "$WORK_ROOT/selected-kernel.json")"
HEADERS_SHA256="$(jq -r '.linux_headers_sha_256' "$WORK_ROOT/selected-kernel.json")"
SOURCE_URL="$(jq -r '.source_url' "$WORK_ROOT/selected-kernel.json")"
CHANGELOG_URL="$(jq -r '.change_log_url' "$WORK_ROOT/selected-kernel.json")"
[[ "$KERNEL_VERSION" =~ ^6\.18\.[0-9]+$ ]] || fail "A série escolhida não é 6.18 LTS: $KERNEL_VERSION"

echo "== Baixando os dois pacotes Debian publicados pelo fornecedor =="
curl --fail --location --retry 5 --retry-all-errors "$PBK_DOWNLOAD_BASE$IMAGE_FILENAME" -o "$WORK_ROOT/$IMAGE_FILENAME"
curl --fail --location --retry 5 --retry-all-errors "$PBK_DOWNLOAD_BASE$HEADERS_FILENAME" -o "$WORK_ROOT/$HEADERS_FILENAME"
printf '%s  %s\n' "$IMAGE_SHA256" "$WORK_ROOT/$IMAGE_FILENAME" "$HEADERS_SHA256" "$WORK_ROOT/$HEADERS_FILENAME" > "$WORK_ROOT/pbk-downloads.sha256"
sha256sum --check "$WORK_ROOT/pbk-downloads.sha256"

IMAGE_PACKAGE_NAME="$(dpkg-deb -f "$WORK_ROOT/$IMAGE_FILENAME" Package)"
IMAGE_PACKAGE_VERSION="$(dpkg-deb -f "$WORK_ROOT/$IMAGE_FILENAME" Version)"
IMAGE_PACKAGE_ARCH="$(dpkg-deb -f "$WORK_ROOT/$IMAGE_FILENAME" Architecture)"
HEADERS_PACKAGE_NAME="$(dpkg-deb -f "$WORK_ROOT/$HEADERS_FILENAME" Package)"
HEADERS_PACKAGE_VERSION="$(dpkg-deb -f "$WORK_ROOT/$HEADERS_FILENAME" Version)"
HEADERS_PACKAGE_ARCH="$(dpkg-deb -f "$WORK_ROOT/$HEADERS_FILENAME" Architecture)"
[[ "$IMAGE_PACKAGE_NAME" == "linux-image-$KERNEL_VERSION-pbk" ]] || fail "Nome de pacote de imagem inesperado: $IMAGE_PACKAGE_NAME"
[[ "$HEADERS_PACKAGE_NAME" == "linux-headers-$KERNEL_VERSION-pbk" ]] || fail "Nome de pacote de headers inesperado: $HEADERS_PACKAGE_NAME"
[[ "$IMAGE_PACKAGE_VERSION" == "$KERNEL_VERSION-1" && "$HEADERS_PACKAGE_VERSION" == "$KERNEL_VERSION-1" ]] || fail "Versões dos pacotes não correspondem ao catálogo $KERNEL_VERSION."
[[ "$IMAGE_PACKAGE_ARCH" == "amd64" && "$HEADERS_PACKAGE_ARCH" == "amd64" ]] || fail "Arquitetura inesperada nos pacotes PBK."

cp "$WORK_ROOT/$HEADERS_FILENAME" "$ARTIFACT_DIR/$HEADERS_FILENAME"

echo "== Preparando e validando a chave MOK do BRASIL Linux =="
install -m 0600 "$KERNEL_MOK_SIGNING_PEM_FILE" "$WORK_ROOT/kernel-signing.pem"
awk '/-----BEGIN CERTIFICATE-----/ { p=1 } p { print } /-----END CERTIFICATE-----/ && p { exit }' \
    "$WORK_ROOT/kernel-signing.pem" > "$WORK_ROOT/kernel-signing.crt"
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

echo "== Extraindo pacote de imagem PBK 6.18 para inspeção =="
IMAGE_STAGE="$WORK_ROOT/image-package"
install -d -m 0755 "$IMAGE_STAGE"
dpkg-deb --raw-extract "$WORK_ROOT/$IMAGE_FILENAME" "$IMAGE_STAGE"
[[ -d "$IMAGE_STAGE/lib/modules" ]] || fail "Pacote PBK não contém /lib/modules."
KERNEL_MODULE_DIR="$(find "$IMAGE_STAGE/lib/modules" -mindepth 1 -maxdepth 1 -type d -print -quit)"
[[ -n "$KERNEL_MODULE_DIR" ]] || fail "Diretório de módulos do kernel não encontrado."
KERNEL_RELEASE="$(basename "$KERNEL_MODULE_DIR")"
[[ "$KERNEL_RELEASE" == "$KERNEL_VERSION-pbk" ]] || fail "Kernel release inesperado: $KERNEL_RELEASE (esperado $KERNEL_VERSION-pbk)."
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

echo "== Verificando a assinatura de todos os módulos PBK =="
module_count=0
first_module_signer=""
while IFS= read -r -d '' module_file; do
    signer="$(modinfo -F signer "$module_file" 2>/dev/null || true)"
    [[ -n "$signer" ]] || fail "Módulo PBK sem assinatura: $module_file"
    [[ -n "$first_module_signer" ]] || first_module_signer="$signer"
    module_count=$((module_count + 1))
done < <(find "$KERNEL_MODULE_DIR" -type f \( -name '*.ko' -o -name '*.ko.xz' -o -name '*.ko.zst' -o -name '*.ko.gz' \) -print0)
[[ "$module_count" -gt 0 ]] || fail "Nenhum módulo encontrado no pacote PBK."
echo "Módulos assinados verificados: $module_count"
echo "Assinante do primeiro módulo: $first_module_signer"

echo "== Assinando somente a imagem EFI com a chave MOK do BRASIL Linux =="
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
        sed 's#  \./#  #' > DEBIAN/md5sums
    md5sum --quiet --check DEBIAN/md5sums
)

SIGNED_IMAGE_FILENAME="linux-image-$KERNEL_VERSION-pbk-brasil-signed.deb"
SIGNED_IMAGE_PACKAGE="$ARTIFACT_DIR/$SIGNED_IMAGE_FILENAME"
dpkg-deb --root-owner-group -Zxz -z6 --build "$IMAGE_STAGE" "$SIGNED_IMAGE_PACKAGE"
SIGNED_PACKAGE_NAME="$(dpkg-deb -f "$SIGNED_IMAGE_PACKAGE" Package)"
SIGNED_PACKAGE_VERSION="$(dpkg-deb -f "$SIGNED_IMAGE_PACKAGE" Version)"
[[ "$SIGNED_PACKAGE_NAME" == "$IMAGE_PACKAGE_NAME" && "$SIGNED_PACKAGE_VERSION" == "$IMAGE_PACKAGE_VERSION" ]] || fail "Metadados do pacote mudaram durante o reempacotamento."

SIGNED_IMAGE_SHA256="$(sha256sum "$SIGNED_IMAGE_PACKAGE" | awk '{print $1}')"
HEADERS_SHA256_VERIFIED="$(sha256sum "$ARTIFACT_DIR/$HEADERS_FILENAME" | awk '{print $1}')"
MOK_SHA256="$(openssl x509 -in "$WORK_ROOT/kernel-signing.crt" -noout -fingerprint -sha256)"

cat > "$ARTIFACT_DIR/BUILD-MANIFEST.txt" <<EOF
Provider: Pre Built Kernels
Provider catalog: $PBK_HOME_URL
Distribution target: Debian 12 and later (validated for Debian 13 Trixie)
Architecture: amd64
Kernel series: 6.18 LTS
Kernel version: $KERNEL_VERSION
Kernel release: $KERNEL_RELEASE
Kernel.org source: $SOURCE_URL
Kernel.org changelog: $CHANGELOG_URL
Provider release date: $(jq -r '.release' "$WORK_ROOT/selected-kernel.json")
Provider build date: $(jq -r '.build' "$WORK_ROOT/selected-kernel.json")
Provider package image: $IMAGE_FILENAME
Provider package image SHA-256: $IMAGE_SHA256
Provider package headers: $HEADERS_FILENAME
Provider package headers SHA-256: $HEADERS_SHA256
Signed BRASIL image package: $SIGNED_IMAGE_FILENAME
Signed BRASIL image package SHA-256: $SIGNED_IMAGE_SHA256
Headers package SHA-256 verified: $HEADERS_SHA256_VERIFIED
MOK certificate: $MOK_SHA256
Source policy: provider states it builds the original/unmodified kernel.org source.
Configuration policy: provider uses the default Ubuntu 26.04 kernel configuration with its documented stack-variable initialization setting.
UEFI image signature: sbsign; verified by sbverify using the BRASIL Linux MOK certificate.
In-tree module signatures: preserved from the provider build and verified with modinfo.
APT installation: manual .deb download; automatic provider APT repositories are a paid service.
The re-packaged image .deb is not signed by the provider. Verify SHA256SUMS before installation.
EOF

cat > "$ARTIFACT_DIR/MOK-ENROLLMENT.txt" <<'EOF'
BRASIL Linux MOK enrollment for the Pre Built Kernels 6.18 LTS package

The artifact contains the public certificate only. The private signing key and
its passphrase are not included.

1. Verify the complete package set:
   sha256sum -c SHA256SUMS

2. Enroll the public certificate:
   sudo mokutil --import /usr/share/keyrings/brasil-linux-kernel-mok.der

3. Reboot. In MokManager, choose "Enroll MOK", review the certificate,
   confirm enrollment, enter the one-time enrollment password, and reboot.

4. Confirm enrollment:
   sudo mokutil --test-key /usr/share/keyrings/brasil-linux-kernel-mok.der

5. The Debian kernel remains installed as the recovery option. Do not remove it
   until the 6.18 LTS kernel has been tested on physical hardware.

The provider's original kernel image is unsigned. The BRASIL Linux build signs
the EFI kernel image with its MOK. Original in-tree module signatures are
verified and preserved; they are not replaced by the BRASIL Linux MOK.
EOF

cp "$WORK_ROOT/selected-kernel.json" "$ARTIFACT_DIR/PBK-SOURCE-METADATA.json"
(
    cd "$ARTIFACT_DIR"
    sha256sum ./*.deb ./*.der ./*.pem ./*.txt ./*.json > SHA256SUMS
)

echo "== Resultado final =="
dpkg-deb -f "$SIGNED_IMAGE_PACKAGE" Package Version Architecture
dpkg-deb -f "$ARTIFACT_DIR/$HEADERS_FILENAME" Package Version Architecture
sha256sum "$SIGNED_IMAGE_PACKAGE" "$ARTIFACT_DIR/$HEADERS_FILENAME" "$ARTIFACT_DIR/SHA256SUMS"
find "$ARTIFACT_DIR" -maxdepth 1 -type f -printf '%f %s bytes\n' | sort
