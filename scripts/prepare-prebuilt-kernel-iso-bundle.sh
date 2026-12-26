#!/usr/bin/env bash
set -Eeuo pipefail
fail() { echo "ERRO: $*" >&2; exit 1; }
[[ "$#" -eq 4 ]] || fail "Uso: $0 <artefatos> <includes.chroot> <temporário> <metadados>"
ARTIFACT_DIR="$1"; INCLUDES_ROOT="$2"; WORK_DIR="$3"; METADATA_FILE="$4"
for c in sha256sum dpkg-deb openssl sbverify modinfo find install sort basename grep awk; do
  command -v "$c" >/dev/null 2>&1 || fail "Dependência ausente: $c"
done
[[ -s "$ARTIFACT_DIR/SHA256SUMS" && -s "$ARTIFACT_DIR/BUILD-MANIFEST.txt" && -s "$ARTIFACT_DIR/MOK-ENROLLMENT.txt" && -s "$ARTIFACT_DIR/PBK-SOURCE-METADATA.json" ]] || fail "Metadados/artefatos PBK incompletos."
(cd "$ARTIFACT_DIR" && sha256sum --check SHA256SUMS)

mapfile -t image_packages < <(find "$ARTIFACT_DIR" -maxdepth 1 -type f -name 'linux-image-6.18.*-pbk-brasil-signed.deb' -print | LC_ALL=C sort -V)
mapfile -t headers_packages < <(find "$ARTIFACT_DIR" -maxdepth 1 -type f -name 'linux-headers-6.18.*-pbk_*_amd64.deb' -print | LC_ALL=C sort -V)
[[ "${#image_packages[@]}" -eq 1 ]] || fail "Esperava exatamente uma imagem 6.18 LTS assinada; encontrei ${#image_packages[@]}."
[[ "${#headers_packages[@]}" -eq 1 ]] || fail "Esperava exatamente um pacote de headers 6.18 LTS; encontrei ${#headers_packages[@]}."
IMAGE_PACKAGE="${image_packages[0]}"; HEADERS_PACKAGE="${headers_packages[0]}"
IMAGE_PACKAGE_FILE="$(basename "$IMAGE_PACKAGE")"; HEADERS_PACKAGE_FILE="$(basename "$HEADERS_PACKAGE")"
PACKAGE_NAME="$(dpkg-deb -f "$IMAGE_PACKAGE" Package)"; PACKAGE_VERSION="$(dpkg-deb -f "$IMAGE_PACKAGE" Version)"; PACKAGE_ARCH="$(dpkg-deb -f "$IMAGE_PACKAGE" Architecture)"
HEADERS_PACKAGE_NAME="$(dpkg-deb -f "$HEADERS_PACKAGE" Package)"; HEADERS_PACKAGE_VERSION="$(dpkg-deb -f "$HEADERS_PACKAGE" Version)"; HEADERS_PACKAGE_ARCH="$(dpkg-deb -f "$HEADERS_PACKAGE" Architecture)"
PACKAGE_SHA256="$(sha256sum "$IMAGE_PACKAGE" | awk '{print $1}')"; HEADERS_SHA256="$(sha256sum "$HEADERS_PACKAGE" | awk '{print $1}')"
[[ "$PACKAGE_NAME" =~ ^linux-image-6\.18\.[0-9]+-pbk$ ]] || fail "Nome de imagem inesperado: $PACKAGE_NAME"
[[ "$HEADERS_PACKAGE_NAME" =~ ^linux-headers-6\.18\.[0-9]+-pbk$ ]] || fail "Nome de headers inesperado: $HEADERS_PACKAGE_NAME"
[[ "$PACKAGE_ARCH" == amd64 && "$HEADERS_PACKAGE_ARCH" == amd64 && "$PACKAGE_VERSION" == "$HEADERS_PACKAGE_VERSION" ]] || fail "Pacotes PBK têm arquitetura ou versão incompatível."
KERNEL_VERSION="${PACKAGE_NAME#linux-image-}"; KERNEL_VERSION="${KERNEL_VERSION%-pbk}"

MOK_DER="$ARTIFACT_DIR/brasil-linux-kernel-mok.der"; MOK_PEM="$ARTIFACT_DIR/brasil-linux-kernel-mok.pem"
[[ -s "$MOK_DER" && -s "$MOK_PEM" ]] || fail "Certificado MOK DER/PEM ausente."
openssl x509 -in "$MOK_PEM" -checkend 0 -noout || fail "Certificado MOK expirado."
MOK_PEM_FINGERPRINT="$(openssl x509 -in "$MOK_PEM" -noout -fingerprint -sha256)"
MOK_DER_FINGERPRINT="$(openssl x509 -inform DER -in "$MOK_DER" -noout -fingerprint -sha256)" || fail "Certificado DER inválido."
[[ "$MOK_PEM_FINGERPRINT" == "$MOK_DER_FINGERPRINT" ]] || fail "Certificados MOK PEM/DER não correspondem."

rm -rf "$WORK_DIR"; install -d -m 0755 "$WORK_DIR"
dpkg-deb --extract "$IMAGE_PACKAGE" "$WORK_DIR"
[[ -d "$WORK_DIR/lib/modules" ]] || fail "Pacote PBK sem /lib/modules."
mapfile -t module_dirs < <(find "$WORK_DIR/lib/modules" -mindepth 1 -maxdepth 1 -type d -print | LC_ALL=C sort)
[[ "${#module_dirs[@]}" -eq 1 ]] || fail "Esperava um diretório de módulos; encontrei ${#module_dirs[@]}."
KERNEL_RELEASE="$(basename "${module_dirs[0]}")"
[[ "$KERNEL_RELEASE" == "$KERNEL_VERSION-pbk" ]] || fail "Release inesperado: $KERNEL_RELEASE"
KERNEL_IMAGE="$WORK_DIR/boot/vmlinuz-$KERNEL_RELEASE"; KERNEL_CONFIG="$WORK_DIR/boot/config-$KERNEL_RELEASE"
[[ -s "$KERNEL_IMAGE" && -s "$KERNEL_CONFIG" ]] || fail "Imagem EFI ou configuração compilada ausente."
for cfg in CONFIG_EFI_STUB=y CONFIG_MODULE_SIG=y CONFIG_MODULE_SIG_ALL=y CONFIG_SYSTEM_TRUSTED_KEYRING=y CONFIG_SECONDARY_TRUSTED_KEYRING=y CONFIG_INTEGRITY_MACHINE_KEYRING=y CONFIG_LOAD_UEFI_KEYS=y; do
  grep -Fqx "$cfg" "$KERNEL_CONFIG" || fail "Configuração obrigatória ausente: $cfg"
done
grep -Fqx 'CONFIG_MODULE_SIG_HASH="sha512"' "$KERNEL_CONFIG" || fail "Hash de assinatura não é SHA-512."
module_count=0
while IFS= read -r -d '' module_file; do
  signer="$(modinfo -F signer "$module_file" 2>/dev/null || true)"
  [[ -n "$signer" ]] || fail "Módulo PBK sem assinatura: $module_file"
  module_count=$((module_count + 1))
done < <(find "${module_dirs[0]}" -type f \( -name '*.ko' -o -name '*.ko.xz' -o -name '*.ko.zst' -o -name '*.ko.gz' \) -print0)
[[ "$module_count" -gt 0 ]] || fail "Nenhum módulo assinado encontrado."
sbverify --cert "$MOK_PEM" "$KERNEL_IMAGE"
sbverify --list "$KERNEL_IMAGE"

BUNDLE_DIR="$INCLUDES_ROOT/usr/share/brasil-linux/kernel-packages"; DOC_DIR="$INCLUDES_ROOT/usr/share/doc/brasil-linux-prebuilt-kernel"
install -D -m 0644 "$IMAGE_PACKAGE" "$BUNDLE_DIR/$IMAGE_PACKAGE_FILE"
install -D -m 0644 "$HEADERS_PACKAGE" "$BUNDLE_DIR/$HEADERS_PACKAGE_FILE"
install -D -m 0644 "$MOK_DER" "$BUNDLE_DIR/brasil-linux-kernel-mok.der"
install -D -m 0644 "$MOK_DER" "$INCLUDES_ROOT/usr/share/keyrings/brasil-linux-kernel-mok.der"
install -D -m 0644 "$MOK_PEM" "$INCLUDES_ROOT/usr/share/keyrings/brasil-linux-kernel-mok.pem"
install -D -m 0644 "$ARTIFACT_DIR/BUILD-MANIFEST.txt" "$DOC_DIR/BUILD-MANIFEST.txt"
sed 's|brasil-linux-kernel-mok.der|/usr/share/keyrings/brasil-linux-kernel-mok.der|g' "$ARTIFACT_DIR/MOK-ENROLLMENT.txt" > "$DOC_DIR/MOK-ENROLLMENT.txt"
chmod 0644 "$DOC_DIR/MOK-ENROLLMENT.txt"
(cd "$BUNDLE_DIR" && sha256sum "$IMAGE_PACKAGE_FILE" "$HEADERS_PACKAGE_FILE" brasil-linux-kernel-mok.der > SHA256SUMS)

mkdir -p "$(dirname "$METADATA_FILE")"
cat > "$METADATA_FILE" <<EOF
image_package_file=$IMAGE_PACKAGE_FILE
image_package_name=$PACKAGE_NAME
image_package_version=$PACKAGE_VERSION
headers_package_file=$HEADERS_PACKAGE_FILE
headers_package_name=$HEADERS_PACKAGE_NAME
headers_package_version=$HEADERS_PACKAGE_VERSION
kernel_version=$KERNEL_VERSION
kernel_release=$KERNEL_RELEASE
image_package_sha256=$PACKAGE_SHA256
headers_package_sha256=$HEADERS_SHA256
module_count=$module_count
EOF
echo "Pacotes PBK 6.18 LTS validados: $PACKAGE_NAME e $HEADERS_PACKAGE_NAME"
echo "Release: $KERNEL_RELEASE; módulos assinados: $module_count"
