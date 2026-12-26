#!/usr/bin/env bash
set -Eeuo pipefail

fail() {
    echo "ERRO: $*" >&2
    exit 1
}

if [[ "$#" -ne 4 ]]; then
    fail "Uso: $0 <diretório-do-artefato> <includes.chroot> <diretório-temporário> <arquivo-de-metadados>"
fi

ARTIFACT_DIR="$1"
INCLUDES_ROOT="$2"
WORK_DIR="$3"
METADATA_FILE="$4"

for command_name in sha256sum dpkg-deb openssl sbverify find install sort basename grep awk wc; do
    command -v "$command_name" >/dev/null 2>&1 || fail "Dependência ausente: $command_name"
done

[[ -d "$ARTIFACT_DIR" ]] || fail "Artefato assinado do Zabbly ausente: $ARTIFACT_DIR"
[[ -s "$ARTIFACT_DIR/SHA256SUMS" ]] || fail "SHA256SUMS ausente do artefato Zabbly."
[[ -s "$ARTIFACT_DIR/BUILD-MANIFEST.txt" ]] || fail "Manifesto de build Zabbly ausente."
[[ -s "$ARTIFACT_DIR/MOK-ENROLLMENT.txt" ]] || fail "Instruções de inscrição MOK ausentes."

echo "Verificando todos os checksums do artefato Zabbly..."
(
    cd "$ARTIFACT_DIR"
    sha256sum --check SHA256SUMS
)

mapfile -t package_files < <(
    find "$ARTIFACT_DIR" -maxdepth 1 -type f -name 'linux-image-*-brasil-signed.deb' -print |
        LC_ALL=C sort
)
[[ "${#package_files[@]}" -eq 1 ]] || fail "Esperava exatamente um pacote de kernel Zabbly assinado; encontrei ${#package_files[@]}."

KERNEL_PACKAGE="${package_files[0]}"
PACKAGE_FILE="$(basename "$KERNEL_PACKAGE")"
PACKAGE_NAME="$(dpkg-deb -f "$KERNEL_PACKAGE" Package)"
PACKAGE_VERSION="$(dpkg-deb -f "$KERNEL_PACKAGE" Version)"
PACKAGE_ARCH="$(dpkg-deb -f "$KERNEL_PACKAGE" Architecture)"
PACKAGE_SHA256="$(sha256sum "$KERNEL_PACKAGE" | awk '{print $1}')"

[[ "$PACKAGE_NAME" == linux-image-*-zabbly+ ]] || fail "Nome de pacote inesperado: $PACKAGE_NAME"
[[ "$PACKAGE_ARCH" == "amd64" ]] || fail "Arquitetura inesperada: $PACKAGE_ARCH"
[[ -n "$PACKAGE_VERSION" ]] || fail "Versão Debian do kernel está vazia."

MOK_DER="$ARTIFACT_DIR/brasil-linux-kernel-mok.der"
MOK_PEM="$ARTIFACT_DIR/brasil-linux-kernel-mok.pem"
[[ -s "$MOK_DER" && -s "$MOK_PEM" ]] || fail "Certificado público MOK DER/PEM ausente."
openssl x509 -in "$MOK_PEM" -checkend 0 -noout || fail "Certificado MOK expirado ou inválido."
MOK_PEM_FINGERPRINT="$(openssl x509 -in "$MOK_PEM" -noout -fingerprint -sha256)"
MOK_DER_FINGERPRINT="$(openssl x509 -inform DER -in "$MOK_DER" -noout -fingerprint -sha256)" ||
    fail "Certificado MOK DER inválido."
[[ "$MOK_PEM_FINGERPRINT" == "$MOK_DER_FINGERPRINT" ]] ||
    fail "Os certificados MOK PEM e DER não correspondem."

rm -rf "$WORK_DIR"
install -d -m 0755 "$WORK_DIR"
dpkg-deb --extract "$KERNEL_PACKAGE" "$WORK_DIR"

[[ -d "$WORK_DIR/lib/modules" ]] || fail "O pacote Zabbly não contém /lib/modules."
mapfile -t module_dirs < <(
    find "$WORK_DIR/lib/modules" -mindepth 1 -maxdepth 1 -type d -print |
        LC_ALL=C sort
)
[[ "${#module_dirs[@]}" -eq 1 ]] || fail "Esperava um diretório de módulos; encontrei ${#module_dirs[@]}."

KERNEL_RELEASE="$(basename "${module_dirs[0]}")"
[[ "$KERNEL_RELEASE" =~ ^6\\.18([.-][0-9]+)*-zabbly\\+$ ]] ||
    fail "A ISO aceita somente o kernel Zabbly 6.18 LTS; release recebido: $KERNEL_RELEASE"
KERNEL_IMAGE="$WORK_DIR/boot/vmlinuz-$KERNEL_RELEASE"
KERNEL_CONFIG="$WORK_DIR/boot/config-$KERNEL_RELEASE"
[[ -s "$KERNEL_IMAGE" ]] || fail "Imagem EFI ausente no pacote: $KERNEL_IMAGE"
[[ -s "$KERNEL_CONFIG" ]] || fail "Configuração do kernel ausente no pacote."

for required_config in CONFIG_EFI_STUB=y CONFIG_MODULE_SIG=y CONFIG_MODULE_SIG_ALL=y CONFIG_SYSTEM_TRUSTED_KEYRING=y CONFIG_SECONDARY_TRUSTED_KEYRING=y CONFIG_INTEGRITY_MACHINE_KEYRING=y CONFIG_LOAD_UEFI_KEYS=y; do
    grep -Fqx "$required_config" "$KERNEL_CONFIG" ||
        fail "Configuração obrigatória ausente no pacote binário: $required_config"
done
grep -Fqx 'CONFIG_MODULE_SIG_HASH="sha512"' "$KERNEL_CONFIG" ||
    fail "O hash esperado para assinatura de módulos não está habilitado."

module_count="$(find "${module_dirs[0]}" -type f \( -name '*.ko' -o -name '*.ko.xz' -o -name '*.ko.zst' -o -name '*.ko.gz' \) | wc -l)"
[[ "$module_count" -gt 0 ]] || fail "O pacote não contém módulos do kernel."

echo "Verificando novamente a assinatura EFI antes de incorporar o pacote à ISO..."
sbverify --cert "$MOK_PEM" "$KERNEL_IMAGE"
sbverify --list "$KERNEL_IMAGE"

BUNDLE_DIR="$INCLUDES_ROOT/usr/share/brasil-linux/kernel-packages"
DOC_DIR="$INCLUDES_ROOT/usr/share/doc/brasil-linux-zabbly-kernel"
install -D -m 0644 "$KERNEL_PACKAGE" "$BUNDLE_DIR/$PACKAGE_FILE"
install -D -m 0644 "$MOK_DER" "$BUNDLE_DIR/brasil-linux-kernel-mok.der"
install -D -m 0644 "$MOK_DER" "$INCLUDES_ROOT/usr/share/keyrings/brasil-linux-kernel-mok.der"
install -D -m 0644 "$MOK_PEM" "$INCLUDES_ROOT/usr/share/keyrings/brasil-linux-kernel-mok.pem"
install -D -m 0644 "$ARTIFACT_DIR/BUILD-MANIFEST.txt" "$DOC_DIR/BUILD-MANIFEST.txt"
sed 's|brasil-linux-kernel-mok.der|/usr/share/keyrings/brasil-linux-kernel-mok.der|g' \
    "$ARTIFACT_DIR/MOK-ENROLLMENT.txt" >"$DOC_DIR/MOK-ENROLLMENT.txt"
chmod 0644 "$DOC_DIR/MOK-ENROLLMENT.txt"
(
    cd "$BUNDLE_DIR"
    sha256sum "$PACKAGE_FILE" brasil-linux-kernel-mok.der >SHA256SUMS
)

mkdir -p "$(dirname "$METADATA_FILE")"
cat >"$METADATA_FILE" <<EOF
package_file=$PACKAGE_FILE
package_name=$PACKAGE_NAME
package_version=$PACKAGE_VERSION
package_architecture=$PACKAGE_ARCH
kernel_release=$KERNEL_RELEASE
package_sha256=$PACKAGE_SHA256
module_count=$module_count
EOF

echo "Pacote Zabbly validado e incluído como opção: $PACKAGE_NAME ($PACKAGE_VERSION)"
echo "Kernel release: $KERNEL_RELEASE; módulos no pacote: $module_count"
echo "A imagem EFI está assinada; o pacote não será instalado automaticamente."
