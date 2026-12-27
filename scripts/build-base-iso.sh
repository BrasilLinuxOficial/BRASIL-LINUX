#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
INSTALLER_PROFILE="calamares"
LIVE_BOOT_APPEND="boot=live components locales=pt_BR.UTF-8 keyboard-layouts=br keyboard-model=abnt2"
WORK="$ROOT/.build-calamares-work"
OUT="$ROOT/build-output-calamares"
ISO_NAME="brasil-linux-calamares-amd64-experimental.iso"

if [[ "$EUID" -ne 0 ]]; then
    echo "Execute como root: sudo bash scripts/build-base-iso.sh" >&2
    exit 1
fi

for cmd in lb xorriso debootstrap sha256sum chroot dpkg-query dpkg-deb python3 curl; do
    command -v "$cmd" >/dev/null || {
        echo "Dependência ausente: $cmd" >&2
        exit 1
    }
done

rm -rf "$WORK"
mkdir -p "$WORK" "$OUT" "$OUT/provenance"
rm -f "$OUT/$ISO_NAME" "$OUT/SHA256SUMS"
: >"$OUT/build-base.log"
exec > >(tee -a "$OUT/build-base.log") 2>&1

cd "$WORK"

echo "Perfil de instalador selecionado: $INSTALLER_PROFILE"
echo "Configurando live-build para Debian Trixie amd64..."
lb config noauto --ignore-system-defaults \
    --mode debian \
    --distribution trixie \
    --architectures amd64 \
    --binary-images iso-hybrid \
    --debian-installer false \
    --archive-areas "main contrib non-free non-free-firmware" \
    --apt-recommends true \
    --apt-secure true \
    --apt-options "--yes -o APT::Update::Error-Mode=any -o Acquire::Retries=5 -o Acquire::https::Timeout=30 -o Acquire::https::CAInfo=/etc/ssl/certs/ca-certificates.crt" \
    --apt-source-archives true \
    --security true \
    --mirror-chroot-security "https://cloudfront.debian.net/debian-security/" \
    --mirror-binary-security "https://cloudfront.debian.net/debian-security/" \
    --checksums sha256 \
    --firmware-chroot true \
    --linux-packages linux-brasil \
    --linux-flavours 6.18 \
    --iso-application "BRASIL Linux" \
    --iso-volume "BRASIL_LINUX" \
    --bootappend-live "$LIVE_BOOT_APPEND"

mkdir -p config/package-lists
cp "$ROOT/build/packages/base-live.list.chroot" config/package-lists/blackstar-base.list.chroot
cp "$ROOT/build/packages/desktop.list.chroot" config/package-lists/blackstar-desktop.list.chroot
cp "$ROOT/build/packages/amd.list.chroot" config/package-lists/blackstar-amd.list.chroot

echo "Configurando o repositório APT assinado para o kernel live-build..."
BRASIL_APT_KEYRING="$ROOT/build/apt/brasil-linux-archive-keyring.gpg"
BRASIL_APT_FINGERPRINT_FILE="$ROOT/build/apt/brasil-linux-archive-keyring.fingerprint"
EXPECTED_BRASIL_APT_FINGERPRINT="$(tr -d '[:space:]' <"$BRASIL_APT_FINGERPRINT_FILE")"
ACTUAL_BRASIL_APT_FINGERPRINT="$(
    gpg --batch --show-keys --with-colons "$BRASIL_APT_KEYRING" |
        awk -F: '$1 == "fpr" { print toupper($10); exit }'
)"
if [[ ! "$EXPECTED_BRASIL_APT_FINGERPRINT" =~ ^[A-F0-9]{40}$ ||
    "$ACTUAL_BRASIL_APT_FINGERPRINT" != "$EXPECTED_BRASIL_APT_FINGERPRINT" ]]; then
    echo "ERRO: chave pública APT BRASIL não corresponde à fingerprint versionada." >&2
    exit 1
fi
mkdir -p config/archives
cat >config/archives/brasil-linux.list.chroot <<'EOF'
deb [arch=amd64 signed-by=/usr/share/keyrings/brasil-linux-archive-keyring.gpg] https://brasillinuxoficial.github.io/BRASIL-LINUX/ trixie main
EOF
chmod 0644 config/archives/brasil-linux.list.chroot
install -m 0644 "$ROOT/build/apt/brasil-binary-apt-policy.conf.binary" config/archives/brasil-apt-policy.conf.binary

mkdir -p config/hooks/normal
install -m 0755 "$ROOT/build/hooks/9900-verify-brasil-kernel-apt-origin.hook.chroot" "config/hooks/normal/9900-verify-brasil-kernel-apt-origin.hook.chroot"

mkdir -p config/includes.chroot/usr/local/bin config/includes.chroot/usr/share/applications

cp "$ROOT/build/packages/installer-calamares.list.chroot" config/package-lists/blackstar-installer.list.chroot
install -m 0644 "$ROOT/build/includes.chroot/usr/share/applications/calamares-install-debian.desktop" config/includes.chroot/usr/share/applications/calamares-install-debian.desktop
install -m 0755 "$ROOT/scripts/blackstar-test.sh" config/includes.chroot/usr/local/bin/blackstar-test
install -m 0644 "$ROOT/scripts/blackstar-nvidia-gpu-report.py" config/includes.chroot/usr/local/bin/blackstar-nvidia-gpu-report.py
install -m 0755 "$ROOT/scripts/blackstar-hw-audit.sh" config/includes.chroot/usr/local/bin/blackstar-hw-audit
install -m 0644 "$ROOT/scripts/blackstar-redact.py" config/includes.chroot/usr/local/bin/blackstar-redact.py
install -m 0755 "$ROOT/scripts/blackstar-bug-report.py" config/includes.chroot/usr/local/bin/blackstar-bug-report
install -m 0644 "$ROOT/build/includes.chroot/usr/share/applications/blackstar-bug-report.desktop" config/includes.chroot/usr/share/applications/blackstar-bug-report.desktop
install -m 0755 "$ROOT/scripts/blackstar-mr9a-audit.sh" config/includes.chroot/usr/local/bin/blackstar-mr9a-audit
install -m 0644 "$ROOT/build/includes.chroot/usr/share/applications/blackstar-mr9a-audit.desktop" config/includes.chroot/usr/share/applications/blackstar-mr9a-audit.desktop
install -m 0644 "$ROOT/build/includes.chroot/usr/share/applications/blackstar-test.desktop" config/includes.chroot/usr/share/applications/blackstar-test.desktop

echo "Construindo os pacotes Debian próprios do BRASIL Linux com a receita compartilhada..."
mkdir -p config/packages.chroot
BRASIL_PACKAGE_OUTPUT="$WORK/brasil-packages"
bash "$ROOT/scripts/build-brasil-packages.sh" "$BRASIL_PACKAGE_OUTPUT"
(
    cd "$BRASIL_PACKAGE_OUTPUT"
    sha256sum --check SHA256SUMS
)
BRASIL_PACKAGE_FILES=("$BRASIL_PACKAGE_OUTPUT"/brasil-*.deb)
if [[ "${#BRASIL_PACKAGE_FILES[@]}" -ne 4 ]]; then
    echo "ERRO: a receita compartilhada deve produzir exatamente quatro pacotes BRASIL." >&2
    exit 1
fi
cp "${BRASIL_PACKAGE_FILES[@]}" config/packages.chroot/

echo "Validando configuração persistida do live-build..."
grep -Eq '^LB_SECURITY="true"$' config/chroot || {
    echo "ERRO: LB_SECURITY não está habilitado em config/chroot." >&2
    exit 1
}
grep -Eq '^LB_APT_SECURE="true"$' config/common || {
    echo "ERRO: verificação de assinaturas APT não está habilitada." >&2
    exit 1
}
grep -Fq 'LB_MIRROR_CHROOT_SECURITY="https://cloudfront.debian.net/debian-security/"' config/bootstrap || {
    echo "ERRO: mirror de segurança do chroot não corresponde ao Debian Trixie." >&2
    exit 1
}
grep -Fq 'LB_MIRROR_BINARY_SECURITY="https://cloudfront.debian.net/debian-security/"' config/bootstrap || {
    echo "ERRO: mirror de segurança da imagem final não corresponde ao Debian Trixie." >&2
    exit 1
}

lb config --dump >"$OUT/live-build-config.txt"

echo "Executando o bootstrap Debian Trixie..."
lb bootstrap

CA_BUNDLE="/etc/ssl/certs/ca-certificates.crt"
if [[ ! -s "$CA_BUNDLE" ]]; then
    echo "ERRO: o bundle CA atualizado não está disponível no ambiente Debian externo." >&2
    exit 1
fi

echo "Preparando certificados antes do primeiro APT interno do live-build..."
for bootstrap_root in "$WORK/chroot" "$WORK/cache/bootstrap"; do
    if [[ -d "$bootstrap_root" ]]; then
        install -D -m 0644 "$CA_BUNDLE" "$bootstrap_root/etc/ssl/certs/ca-certificates.crt"
        cmp -s "$CA_BUNDLE" "$bootstrap_root/etc/ssl/certs/ca-certificates.crt" || {
            echo "ERRO: o bundle CA não foi copiado corretamente para $bootstrap_root." >&2
            exit 1
        }
        echo "Bundle CA instalado e conferido em $bootstrap_root."

        install -D -m 0644 "$BRASIL_APT_KEYRING" \
            "$bootstrap_root/usr/share/keyrings/brasil-linux-archive-keyring.gpg"
        cmp -s "$BRASIL_APT_KEYRING" \
            "$bootstrap_root/usr/share/keyrings/brasil-linux-archive-keyring.gpg" || {
            echo "ERRO: o chaveiro APT BRASIL não foi copiado corretamente para $bootstrap_root." >&2
            exit 1
        }
        [[ "$(stat -c '%a' "$bootstrap_root/usr/share/keyrings/brasil-linux-archive-keyring.gpg")" == "644" ]] || {
            echo "ERRO: permissões incorretas no chaveiro APT BRASIL em $bootstrap_root." >&2
            exit 1
        }
        echo "Chave pública APT BRASIL instalada antes de qualquer atualização APT em $bootstrap_root."
    fi
done

for bootstrap_root in "$WORK/chroot" "$WORK/cache/bootstrap"; do
    if [[ ! -d "$bootstrap_root" ]]; then
        continue
    fi
    [[ -s "$bootstrap_root/etc/ssl/certs/ca-certificates.crt" ]] || {
        echo "ERRO: bundle CA ausente em $bootstrap_root." >&2
        exit 1
    }
    [[ -s "$bootstrap_root/usr/share/keyrings/brasil-linux-archive-keyring.gpg" ]] || {
        echo "ERRO: chaveiro APT BRASIL ausente em $bootstrap_root antes do primeiro APT." >&2
        exit 1
    }
done

if [[ ! -s "$WORK/chroot/etc/ssl/certs/ca-certificates.crt" ]]; then
    echo "ERRO: bundle CA ausente do chroot que será configurado." >&2
    exit 1
fi
if [[ -d "$WORK/cache/bootstrap" ]] && [[ ! -s "$WORK/cache/bootstrap/etc/ssl/certs/ca-certificates.crt" ]]; then
    echo "ERRO: bundle CA ausente do cache bootstrap que pode ser reutilizado na fase binary." >&2
    exit 1
fi

echo "Construindo o sistema live com as etapas oficiais do live-build..."
lb chroot

BUILD_ROOT="$WORK/chroot"

echo "Configurando português brasileiro e teclado ABNT2 na raiz usada pelo Calamares..."
bash "$ROOT/scripts/configure-ptbr-defaults.sh" "$BUILD_ROOT"

echo "Verificando o Flatpak e o backend oficial do KDE Discover..."
BUILD_FLATPAK_STATUS="$(chroot "$BUILD_ROOT" /usr/bin/dpkg-query -W -f='${Status}' flatpak 2>/dev/null || true)"
BUILD_DISCOVER_FLATPAK_STATUS="$(chroot "$BUILD_ROOT" /usr/bin/dpkg-query -W -f='${Status}' plasma-discover-backend-flatpak 2>/dev/null || true)"
if [[ "$BUILD_FLATPAK_STATUS" != "install ok installed" ||
    "$BUILD_DISCOVER_FLATPAK_STATUS" != "install ok installed" ]]; then
    echo "ERRO: Flatpak ou o backend Flatpak do KDE Discover não foi instalado." >&2
    exit 1
fi

echo "Pré-configurando o remoto estático oficial do Flathub..."
BUILD_FLATHUB_REPO_FILE="$BUILD_ROOT/etc/flatpak/remotes.d/flathub.flatpakrepo"
bash "$ROOT/scripts/configure-flathub-remote.sh" "$BUILD_ROOT"
if [[ ! -s "$BUILD_FLATHUB_REPO_FILE" || -L "$BUILD_FLATHUB_REPO_FILE" ]]; then
    echo "ERRO: o arquivo de configuração system-wide do Flathub não foi instalado." >&2
    exit 1
fi
BUILD_BRASIL_KERNEL_META_STATUS="$(chroot "$BUILD_ROOT" /usr/bin/dpkg-query -W -f='${Status}' linux-brasil-6.18 2>/dev/null || true)"
BUILD_BRASIL_MOK_STATUS="$(chroot "$BUILD_ROOT" /usr/bin/dpkg-query -W -f='${Status}' brasil-linux-kernel-mok 2>/dev/null || true)"
BUILD_BRASIL_KEYRING_STATUS="$(chroot "$BUILD_ROOT" /usr/bin/dpkg-query -W -f='${Status}' brasil-linux-archive-keyring 2>/dev/null || true)"
BUILD_DEBIAN_KERNEL_META_STATUS="$(chroot "$BUILD_ROOT" /usr/bin/dpkg-query -W -f='${Status}' linux-image-amd64 2>/dev/null || true)"
BUILD_KERNEL_IMAGE="$(find "$BUILD_ROOT/boot" -maxdepth 1 -type f -name 'vmlinuz-6.18.*-brasil' -print -quit)"
BUILD_DEBIAN_KERNEL_IMAGE="$(find "$BUILD_ROOT/boot" -maxdepth 1 -type f -name 'vmlinuz-*-amd64' -print -quit)"
if [[ "$BUILD_BRASIL_KERNEL_META_STATUS" != "install ok installed" ||
    "$BUILD_BRASIL_MOK_STATUS" != "install ok installed" ||
    "$BUILD_BRASIL_KEYRING_STATUS" != "install ok installed" ||
    "$BUILD_DEBIAN_KERNEL_META_STATUS" != "install ok installed" ||
    -z "$BUILD_KERNEL_IMAGE" || ! -s "$BUILD_KERNEL_IMAGE" ||
    -z "$BUILD_DEBIAN_KERNEL_IMAGE" || ! -s "$BUILD_DEBIAN_KERNEL_IMAGE" ]]; then
    echo "ERRO: live-build não instalou o kernel BRASIL 6.18 e o fallback Debian." >&2
    chroot "$BUILD_ROOT" /usr/bin/dpkg-query -W 'linux-*' 'brasil-linux-kernel-mok' 2>/dev/null || true
    exit 1
fi

# live-build re-adds config/packages.chroot as a temporary file:/packages
# repository every time it enters chroot_archives install. Its pin priority
# (1001) makes the later binary phase attempt to reinstall the same packages
# from localhost and can make APT report a false downgrade (1.0.0 => 1.0.0).
# The four packages have already been installed into the live root above, so
# remove only their local .deb inputs before installer/binary phases.
echo "Verificando os quatro pacotes BRASIL instalados antes de remover os arquivos temporários..."
for package_file in "${BRASIL_PACKAGE_FILES[@]}"; do
    package_name="$(dpkg-deb -f "$package_file" Package)"
    package_status="$(chroot "$BUILD_ROOT" /usr/bin/dpkg-query -W -f='${Status}' "$package_name" 2>/dev/null || true)"
    if [[ "$package_status" != "install ok installed" ]]; then
        echo "ERRO: o pacote BRASIL $package_name não foi instalado antes da limpeza do repositório local." >&2
        exit 1
    fi
done

echo "Removendo os arquivos .deb temporários para impedir que o live-build recrie file:/packages..."
for package_file in "${BRASIL_PACKAGE_FILES[@]}"; do
    target_package="config/packages.chroot/$(basename "$package_file")"
    [[ -s "$target_package" ]] || {
        echo "ERRO: pacote local esperado ausente antes da limpeza: $target_package." >&2
        exit 1
    }
    rm -f "$target_package"
done
if find config/packages.chroot -maxdepth 1 -type f -name '*.deb' -print -quit | grep -q .; then
    echo "ERRO: ainda existem pacotes .deb locais que podem recriar o repositório file:/packages." >&2
    find config/packages.chroot -maxdepth 1 -type f -name '*.deb' -print >&2
    exit 1
fi
rmdir config/packages.chroot
[[ ! -e config/packages.chroot ]] || {
    echo "ERRO: diretório temporário config/packages.chroot não foi removido." >&2
    exit 1
}
echo "Pacotes BRASIL continuam instalados; nenhum repositório APT local será recriado nas fases binary."

BUILD_KERNEL_RELEASE="$(basename "$BUILD_KERNEL_IMAGE" | sed 's/^vmlinuz-//')"

# live-build can configure the upstream image before initramfs-tools has
# installed its kernel hook. Create/update this exact kernel's initramfs now,
# after all package configuration hooks are available.
BUILD_KERNEL_INITRAMFS="$BUILD_ROOT/boot/initrd.img-$BUILD_KERNEL_RELEASE"
if [[ ! -x "$BUILD_ROOT/usr/sbin/update-initramfs" ]]; then
    echo "ERRO: initramfs-tools não disponibilizou update-initramfs no chroot." >&2
    exit 1
fi
if [[ -s "$BUILD_KERNEL_INITRAMFS" ]]; then
    echo "Atualizando initramfs do kernel BRASIL $BUILD_KERNEL_RELEASE..."
    chroot "$BUILD_ROOT" /usr/sbin/update-initramfs -u -k "$BUILD_KERNEL_RELEASE"
else
    echo "Criando initramfs do kernel BRASIL $BUILD_KERNEL_RELEASE..."
    chroot "$BUILD_ROOT" /usr/sbin/update-initramfs -c -k "$BUILD_KERNEL_RELEASE"
fi
[[ -s "$BUILD_KERNEL_INITRAMFS" ]] || {
    echo "ERRO: update-initramfs não criou uma imagem válida para $BUILD_KERNEL_RELEASE." >&2
    exit 1
}
if [[ ! "$BUILD_KERNEL_RELEASE" =~ ^6\.18\.[0-9]+-brasil$ ||
    ! -d "$BUILD_ROOT/lib/modules/$BUILD_KERNEL_RELEASE" ||
    ! -s "$BUILD_ROOT/boot/initrd.img-$BUILD_KERNEL_RELEASE" ]]; then
    echo "ERRO: imagem, módulos ou initramfs do kernel BRASIL 6.18 estão incompletos." >&2
    exit 1
fi
CALAMARES_PACKAGES_CONFIG="$BUILD_ROOT/etc/calamares/modules/packages.conf"
if [[ ! -s "$CALAMARES_PACKAGES_CONFIG" ]]; then
    echo "ERRO: configuração de pacotes do Calamares Debian ausente no sistema live." >&2
    exit 1
fi
if grep -Eq '(^|[^[:alnum:]_.+-])linux-brasil-6\.18([^[:alnum:]_.+-]|$)' "$CALAMARES_PACKAGES_CONFIG"; then
    echo "ERRO: a lista de remoção do Calamares inclui o metapacote do kernel BRASIL 6.18." >&2
    exit 1
fi
echo "Configuração oficial do Calamares não remove linux-brasil-6.18 após copiar o filesystem live."

BUILD_KERNEL_APT_POLICY="$BUILD_ROOT/var/lib/brasil-linux/kernel-apt-policy.txt"
if [[ ! -s "$BUILD_KERNEL_APT_POLICY" ]] ||
    ! grep -Fq 'https://brasillinuxoficial.github.io/BRASIL-LINUX' "$BUILD_KERNEL_APT_POLICY"; then
    echo "ERRO: o hook não confirmou a origem APT assinada do kernel BRASIL antes da limpeza das fontes." >&2
    cat "$BUILD_KERNEL_APT_POLICY" 2>/dev/null || true
    exit 1
fi
echo "Origem do kernel BRASIL confirmada no hook antes da limpeza APT:"
cat "$BUILD_KERNEL_APT_POLICY"
echo "Kernel live selecionado pelo live-build: $BUILD_KERNEL_RELEASE"
echo "Kernel Debian preservado como fallback: $(basename "$BUILD_DEBIAN_KERNEL_IMAGE")"

lb installer

echo "Criando o snapshot final do sistema live com live-build..."
lb binary_chroot

LIVE_ROOT="$WORK/chroot/chroot"
LIVE_ROOT_APT="$LIVE_ROOT/etc/apt"
LIVE_APT_SOURCES_DIR="$LIVE_ROOT_APT/sources.list.d"
LIVE_DEBIAN_KEYRING="$LIVE_ROOT/usr/share/keyrings/debian-archive-keyring.pgp"
LIVE_BRASIL_APT_KEYRING="$LIVE_ROOT/usr/share/keyrings/brasil-linux-archive-keyring.gpg"
LIVE_VENDOR_OS_RELEASE="$LIVE_ROOT/usr/lib/os-release"
LIVE_OS_RELEASE="$LIVE_ROOT/etc/os-release"
LIVE_DEBIAN_VERSION_FILE="$LIVE_ROOT/etc/debian_version"
LIVE_TIMESYNCD_WANTS="$LIVE_ROOT/etc/systemd/system/sysinit.target.wants/systemd-timesyncd.service"
LIVE_SYSTEMCTL="$LIVE_ROOT/usr/bin/systemctl"

echo "Conferindo locale PT-BR e teclado ABNT2 no snapshot final da ISO..."
LIVE_PTBR_LANG="$(sed -n 's/^LANG=//p' "$LIVE_ROOT/etc/default/locale" 2>/dev/null | tail -n 1)"
LIVE_KEYBOARD_MODEL="$(sed -n 's/^XKBMODEL=//p' "$LIVE_ROOT/etc/default/keyboard" 2>/dev/null | tr -d '"')"
LIVE_KEYBOARD_LAYOUT="$(sed -n 's/^XKBLAYOUT=//p' "$LIVE_ROOT/etc/default/keyboard" 2>/dev/null | tr -d '"')"
LIVE_KEYBOARD_VARIANT="$(sed -n 's/^XKBVARIANT=//p' "$LIVE_ROOT/etc/default/keyboard" 2>/dev/null | tr -d '"')"
LIVE_GENERATED_LOCALES="$(chroot "$LIVE_ROOT" /usr/bin/locale -a)"
if [[ "$LIVE_PTBR_LANG" != "pt_BR.UTF-8" ||
    "$LIVE_KEYBOARD_MODEL" != "abnt2" ||
    "$LIVE_KEYBOARD_LAYOUT" != "br" ||
    -n "$LIVE_KEYBOARD_VARIANT" ]] ||
    ! grep -Eiq '^pt_BR\.utf8LIVE_FLATPAK_STATUS="$(chroot "$LIVE_ROOT" /usr/bin/dpkg-query -W -f='${Status}' flatpak 2>/dev/null || true)"
LIVE_DISCOVER_FLATPAK_STATUS="$(chroot "$LIVE_ROOT" /usr/bin/dpkg-query -W -f='${Status}' plasma-discover-backend-flatpak 2>/dev/null || true)"
LIVE_FLATHUB_REPO_FILE="$LIVE_ROOT/etc/flatpak/remotes.d/flathub.flatpakrepo"
if [[ "$LIVE_FLATPAK_STATUS" != "install ok installed" ||
    "$LIVE_DISCOVER_FLATPAK_STATUS" != "install ok installed" ||
    ! -s "$LIVE_FLATHUB_REPO_FILE" || -L "$LIVE_FLATHUB_REPO_FILE" ]] ||
    ! cmp -s "$BUILD_FLATHUB_REPO_FILE" "$LIVE_FLATHUB_REPO_FILE"; then
    echo "ERRO: Flatpak, o backend Discover ou a configuração oficial do Flathub não foi preservada no snapshot final." >&2
    exit 1
fi
echo "O snapshot da ISO contém Flatpak, o backend Discover e o .flatpakrepo oficial do Flathub system-wide."
echo "Conferindo a instalação do kernel upstream 6.18 no snapshot live..."
LIVE_BRASIL_KERNEL_META_STATUS="$(chroot "$LIVE_ROOT" /usr/bin/dpkg-query -W -f='${Status}' linux-brasil-6.18 2>/dev/null || true)"
LIVE_BRASIL_MOK_STATUS="$(chroot "$LIVE_ROOT" /usr/bin/dpkg-query -W -f='${Status}' brasil-linux-kernel-mok 2>/dev/null || true)"
LIVE_BRASIL_KERNEL_IMAGE="$(find "$LIVE_ROOT/boot" -maxdepth 1 -type f -name 'vmlinuz-6.18.*-brasil' -print -quit)"
if [[ "$LIVE_BRASIL_KERNEL_META_STATUS" != "install ok installed" ||
    "$LIVE_BRASIL_MOK_STATUS" != "install ok installed" ||
    -z "$LIVE_BRASIL_KERNEL_IMAGE" || ! -s "$LIVE_BRASIL_KERNEL_IMAGE" ]]; then
    echo "ERRO: o snapshot live não contém o kernel 6.18 e o pacote MOK instalados." >&2
    exit 1
fi
LIVE_BRASIL_KERNEL_RELEASE="$(basename "$LIVE_BRASIL_KERNEL_IMAGE" | sed 's/^vmlinuz-//')"
if [[ ! -d "$LIVE_ROOT/lib/modules/$LIVE_BRASIL_KERNEL_RELEASE" ||
    ! -s "$LIVE_ROOT/boot/initrd.img-$LIVE_BRASIL_KERNEL_RELEASE" ]]; then
    echo "ERRO: módulos ou initramfs do kernel 6.18 ausentes no snapshot live." >&2
    exit 1
fi
echo "Snapshot live inclui kernel $LIVE_BRASIL_KERNEL_RELEASE, módulos, initramfs e certificado MOK."

echo "Conferindo o pacote de chave pública APT no snapshot final..."
LIVE_APT_KEYRING_STATUS="$(chroot "$LIVE_ROOT" /usr/bin/dpkg-query -W -f='${Status}' brasil-linux-archive-keyring 2>/dev/null || true)"
if [[ "$LIVE_APT_KEYRING_STATUS" != "install ok installed" ||
    ! -s "$LIVE_BRASIL_APT_KEYRING" ||
    ! -f "$LIVE_BRASIL_APT_KEYRING" ||
    -L "$LIVE_BRASIL_APT_KEYRING" ]] ||
    ! cmp -s "$ROOT/build/apt/brasil-linux-archive-keyring.gpg" "$LIVE_BRASIL_APT_KEYRING" ||
    [[ "$(stat -c '%a' "$LIVE_BRASIL_APT_KEYRING")" != "644" ]]; then
    echo "ERRO: o pacote de chave pública APT não foi instalado corretamente no snapshot live." >&2
    exit 1
fi
echo "Chave pública APT instalada e idêntica ao arquivo versionado."

DEBIAN_KERNEL_META_STATUS="$(chroot "$LIVE_ROOT" /usr/bin/dpkg-query -W -f='${Status}' linux-image-amd64 2>/dev/null || true)"
if [[ "$DEBIAN_KERNEL_META_STATUS" != "install ok installed" ]] ||
    ! find "$LIVE_ROOT/boot" -maxdepth 1 -type f -name 'vmlinuz-*-amd64' -print -quit | grep -q .; then
    echo "ERRO: o kernel Debian amd64 não foi preservado como fallback da mídia live." >&2
    exit 1
fi

echo "Aplicando a identidade BRASIL aos metadados da mídia live..."
sh "$ROOT/scripts/configure-brasil-live-os-release.sh" "$LIVE_ROOT"

echo "Verificando a identidade BRASIL Linux e a preservação do arquivo Debian..."
BRASIL_RELEASE_STATUS="$(chroot "$LIVE_ROOT" /usr/bin/dpkg-query -W -f='${Status}' brasil-release 2>/dev/null || true)"
LIVE_BUILD_ID="$(sed -n 's/^BUILD_ID=//p' "$LIVE_OS_RELEASE")"
if [[ "$BRASIL_RELEASE_STATUS" != "install ok installed" ]] ||
    [[ ! -s "$LIVE_VENDOR_OS_RELEASE" ]] ||
    [[ ! -s "$LIVE_ROOT/usr/lib/os-release.debian" ]] ||
    [[ ! -f "$LIVE_OS_RELEASE" ]] ||
    [[ -L "$LIVE_OS_RELEASE" ]] ||
    ! grep -Fqx 'NAME="BRASIL Linux"' "$LIVE_VENDOR_OS_RELEASE" ||
    ! grep -Fqx 'ID=brasil' "$LIVE_VENDOR_OS_RELEASE" ||
    ! grep -Fqx 'ID_LIKE=debian' "$LIVE_VENDOR_OS_RELEASE" ||
    ! grep -Fqx 'BRASIL_BASE_ID=debian' "$LIVE_VENDOR_OS_RELEASE" ||
    ! grep -Fqx 'BRASIL_BASE_VERSION=13' "$LIVE_VENDOR_OS_RELEASE" ||
    ! grep -Fqx 'BRASIL_BASE_CODENAME=trixie' "$LIVE_VENDOR_OS_RELEASE" ||
    ! grep -Fqx 'NAME="BRASIL Linux"' "$LIVE_OS_RELEASE" ||
    ! grep -Fqx 'ID=brasil' "$LIVE_OS_RELEASE" ||
    ! grep -Fqx 'IMAGE_ID=live' "$LIVE_OS_RELEASE" ||
    [[ -z "$LIVE_BUILD_ID" ]] ||
    ! grep -Fqx "BUILD_ID=$LIVE_BUILD_ID" "$LIVE_OS_RELEASE" ||
    ! grep -Fqx 'NAME="Debian GNU/Linux"' "$LIVE_ROOT/usr/lib/os-release.debian" ||
    ! chroot "$LIVE_ROOT" /usr/bin/dpkg-divert --list /usr/lib/os-release | grep -Fq 'diversion of /usr/lib/os-release to /usr/lib/os-release.debian by brasil-release'; then
    echo "ERRO: a identidade BRASIL não foi instalada com a diversion Debian esperada." >&2
    cat "$LIVE_OS_RELEASE" 2>/dev/null || true
    cat "$LIVE_VENDOR_OS_RELEASE" 2>/dev/null || true
    chroot "$LIVE_ROOT" /usr/bin/dpkg-divert --list /usr/lib/os-release 2>/dev/null || true
    exit 1
fi

echo "Instalando verificador de prontidão Plasma (inativo em hardware físico)..."
bash "$ROOT/scripts/configure-qemu-diagnostic-readiness.sh" "$LIVE_ROOT"

echo "Habilitando a sincronização automática de horário no snapshot final..."
TIMESYNCD_STATUS="$(chroot "$LIVE_ROOT" /usr/bin/dpkg-query -W -f='${Status}' systemd-timesyncd 2>/dev/null || true)"
if [[ "$TIMESYNCD_STATUS" != "install ok installed" ]]; then
    echo "ERRO: systemd-timesyncd não está instalado corretamente no snapshot final." >&2
    exit 1
fi
if [[ ! -x "$LIVE_SYSTEMCTL" ]]; then
    echo "ERRO: systemctl não está disponível no snapshot final." >&2
    exit 1
fi
# The build runs in a minimal bootstrap chroot without systemctl. Use the
# systemctl binary and libraries from the target root in offline mode.
chroot "$LIVE_ROOT" /usr/bin/systemctl --root=/ enable systemd-timesyncd.service
if [[ ! -L "$LIVE_TIMESYNCD_WANTS" ]] ||
    [[ "$(readlink "$LIVE_TIMESYNCD_WANTS")" != "/usr/lib/systemd/system/systemd-timesyncd.service" ]] ||
    ! chroot "$LIVE_ROOT" /usr/bin/systemctl --root=/ is-enabled systemd-timesyncd.service >/dev/null; then
    echo "ERRO: systemd-timesyncd não ficou habilitado em sysinit.target." >&2
    exit 1
fi

if [[ "$INSTALLER_PROFILE" == "calamares" ]]; then
    CALAMARES_SOURCES_HELPER="/usr/share/calamares/helpers/calamares-sources-final"
    CALAMARES_SOURCES_DISTRIBUTION="${CALAMARES_SOURCES_HELPER}.debian"
    echo "Aplicando a integração APT Deb822 específica do Calamares..."
    if [[ ! -x "$LIVE_ROOT$CALAMARES_SOURCES_HELPER" ]] ||
        [[ -e "$LIVE_ROOT$CALAMARES_SOURCES_DISTRIBUTION" ]]; then
        echo "ERRO: helper Debian do Calamares ausente ou já possui uma diversion inesperada." >&2
        exit 1
    fi
    chroot "$LIVE_ROOT" /usr/bin/dpkg-divert --local --add --rename --divert "$CALAMARES_SOURCES_DISTRIBUTION" "$CALAMARES_SOURCES_HELPER"
    install -D -m 0755 "$ROOT/build/installer/calamares-sources-final" "$LIVE_ROOT$CALAMARES_SOURCES_HELPER"
    if [[ ! -x "$LIVE_ROOT$CALAMARES_SOURCES_HELPER" ]] ||
        [[ ! -s "$LIVE_ROOT$CALAMARES_SOURCES_DISTRIBUTION" ]] ||
        ! chroot "$LIVE_ROOT" /usr/bin/dpkg-divert --list "$CALAMARES_SOURCES_HELPER" | grep -Fq "$CALAMARES_SOURCES_DISTRIBUTION"; then
        echo "ERRO: a substituição registrada do helper APT Calamares não foi validada." >&2
        exit 1
    fi
fi

echo "Configurando as fontes APT Deb822 diretamente no snapshot final..."
if [[ ! -s "$LIVE_DEBIAN_KEYRING" ]]; then
    echo "ERRO: chaveiro oficial debian-archive-keyring ausente do snapshot live." >&2
    exit 1
fi
mkdir -p "$LIVE_APT_SOURCES_DIR"
rm -f "$LIVE_ROOT_APT/sources.list"
find "$LIVE_APT_SOURCES_DIR" -maxdepth 1 \( -type f -o -type l \) \( -name '*.list' -o -name '*.sources' \) -delete
cat >"$LIVE_APT_SOURCES_DIR/debian.sources" <<'EOF'
Types: deb deb-src
URIs: https://deb.debian.org/debian/
Suites: trixie trixie-updates
Components: main contrib non-free non-free-firmware
Signed-By: /usr/share/keyrings/debian-archive-keyring.pgp

Types: deb deb-src
URIs: https://cloudfront.debian.net/debian-security/
Suites: trixie-security
Components: main contrib non-free non-free-firmware
Signed-By: /usr/share/keyrings/debian-archive-keyring.pgp
EOF
cat >"$LIVE_APT_SOURCES_DIR/brasil-linux.sources" <<'EOF'
Types: deb
URIs: https://brasillinuxoficial.github.io/BRASIL-LINUX/
Suites: trixie
Components: main
Architectures: amd64
Signed-By: /usr/share/keyrings/brasil-linux-archive-keyring.gpg
EOF
chmod 0644 "$LIVE_APT_SOURCES_DIR/debian.sources" "$LIVE_APT_SOURCES_DIR/brasil-linux.sources"

echo "Verificando identidade BRASIL e fontes APT no snapshot que será usado na ISO..."
if [[ ! -s "$LIVE_OS_RELEASE" ]] ||
    ! grep -Fqx 'ID=brasil' "$LIVE_OS_RELEASE" ||
    ! grep -Fqx 'ID_LIKE=debian' "$LIVE_OS_RELEASE" ||
    ! grep -Fqx 'BRASIL_BASE_ID=debian' "$LIVE_OS_RELEASE" ||
    ! grep -Fqx 'BRASIL_BASE_VERSION=13' "$LIVE_OS_RELEASE" ||
    ! grep -Fqx 'BRASIL_BASE_CODENAME=trixie' "$LIVE_OS_RELEASE" ||
    [[ ! -s "$LIVE_DEBIAN_VERSION_FILE" ]]; then
    echo "ERRO: o snapshot não corresponde ao BRASIL Linux baseado em Debian 13 Trixie." >&2
    cat "$LIVE_OS_RELEASE" 2>/dev/null || true
    cat "$LIVE_DEBIAN_VERSION_FILE" 2>/dev/null || true
    exit 1
fi
DEBIAN_VERSION="$(tr -d '\r\n' <"$LIVE_DEBIAN_VERSION_FILE")"
if [[ ! "$DEBIAN_VERSION" =~ ^13(\.[0-9]+)?$ ]]; then
    echo "ERRO: versão Debian inesperada no snapshot: $DEBIAN_VERSION" >&2
    exit 1
fi

if [[ ! -d "$LIVE_ROOT" ]] ||
    [[ -e "$LIVE_ROOT_APT/sources.list" ]] ||
    [[ ! -s "$LIVE_APT_SOURCES_DIR/debian.sources" ]] ||
    [[ ! -s "$LIVE_APT_SOURCES_DIR/brasil-linux.sources" ]] ||
    [[ ! -s "$LIVE_DEBIAN_KEYRING" ]] ||
    [[ ! -s "$LIVE_BRASIL_APT_KEYRING" ]] ||
    ! grep -Fqx 'Types: deb deb-src' "$LIVE_APT_SOURCES_DIR/debian.sources" ||
    ! grep -Fqx 'URIs: https://deb.debian.org/debian/' "$LIVE_APT_SOURCES_DIR/debian.sources" ||
    ! grep -Fqx 'Suites: trixie trixie-updates' "$LIVE_APT_SOURCES_DIR/debian.sources" ||
    ! grep -Fqx 'URIs: https://cloudfront.debian.net/debian-security/' "$LIVE_APT_SOURCES_DIR/debian.sources" ||
    ! grep -Fqx 'Suites: trixie-security' "$LIVE_APT_SOURCES_DIR/debian.sources" ||
    ! grep -Fqx 'Signed-By: /usr/share/keyrings/debian-archive-keyring.pgp' "$LIVE_APT_SOURCES_DIR/debian.sources" ||
    ! grep -Fqx 'Types: deb' "$LIVE_APT_SOURCES_DIR/brasil-linux.sources" ||
    ! grep -Fqx 'URIs: https://brasillinuxoficial.github.io/BRASIL-LINUX/' "$LIVE_APT_SOURCES_DIR/brasil-linux.sources" ||
    ! grep -Fqx 'Suites: trixie' "$LIVE_APT_SOURCES_DIR/brasil-linux.sources" ||
    ! grep -Fqx 'Components: main' "$LIVE_APT_SOURCES_DIR/brasil-linux.sources" ||
    ! grep -Fqx 'Architectures: amd64' "$LIVE_APT_SOURCES_DIR/brasil-linux.sources" ||
    ! grep -Fqx 'Signed-By: /usr/share/keyrings/brasil-linux-archive-keyring.gpg' "$LIVE_APT_SOURCES_DIR/brasil-linux.sources" ||
    find "$LIVE_APT_SOURCES_DIR" -maxdepth 1 -type f \( -name '*.list' -o -name '*.sources' \) ! -name 'debian.sources' ! -name 'brasil-linux.sources' -print -quit | grep -q .; then
    echo "ERRO: o snapshot final não contém somente as fontes APT deb822 esperadas para Debian Trixie." >&2
    find "$LIVE_ROOT_APT" -maxdepth 3 -type f -print 2>/dev/null || true
    exit 1
fi

echo "Registrando proveniência e inventário exato de pacotes do snapshot live..."
{
    printf 'build_utc='
    date -u +'%Y-%m-%dT%H:%M:%SZ'
    printf 'installer_profile=calamares\n'
    printf 'qemu_diagnostic=false\n'
    printf 'architecture='
    dpkg --print-architecture
    printf 'debian_version=%s\n' "$DEBIAN_VERSION"
    printf 'os_id='
    sed -n 's/^ID=//p' "$LIVE_OS_RELEASE"
    printf 'os_id_like='
    sed -n 's/^ID_LIKE=//p' "$LIVE_OS_RELEASE"
    printf 'debian_base_id='
    sed -n 's/^BRASIL_BASE_ID=//p' "$LIVE_OS_RELEASE"
    printf 'debian_base_version='
    sed -n 's/^BRASIL_BASE_VERSION=//p' "$LIVE_OS_RELEASE"
    printf 'debian_base_codename='
    sed -n 's/^BRASIL_BASE_CODENAME=//p' "$LIVE_OS_RELEASE"
    printf 'base-files_version='
    chroot "$LIVE_ROOT" /usr/bin/dpkg-query -W -f='${Version}\n' base-files
    printf 'live_build='
    lb --version | head -n 1
    printf 'debootstrap='
    debootstrap --version 2>&1 | head -n 1
    printf 'xorriso='
    xorriso -version 2>&1 | head -n 1
} >"$OUT/provenance/build-environment.txt"
chroot "$LIVE_ROOT" /usr/bin/dpkg-query -W -f='${binary:Package}\t${Version}\t${Architecture}\n' | LC_ALL=C sort >"$OUT/provenance/package-manifest.tsv"
rm -rf "$OUT/provenance/apt-sources-chroot"
cp -a "$LIVE_ROOT_APT" "$OUT/provenance/apt-sources-chroot"
test -s "$OUT/provenance/package-manifest.tsv"
test -s "$OUT/provenance/build-environment.txt"
test -s "$OUT/provenance/apt-sources-chroot/sources.list.d/debian.sources"

echo "Gerando a imagem a partir do snapshot já conferido..."
lb binary
lb source

iso="$(find "$WORK" -maxdepth 1 -type f -name '*.iso' -print -quit)"
if [[ -z "$iso" ]]; then
    echo "ERRO: build terminou sem arquivo ISO." >&2
    exit 1
fi

install -m 0644 "$iso" "$OUT/$ISO_NAME"
(
    cd "$OUT"
    sha256sum "$ISO_NAME" >SHA256SUMS
)

echo "Build e verificações de repositório concluídos."
ls -lh "$OUT/$ISO_NAME" "$OUT/SHA256SUMS"
cat "$OUT/SHA256SUMS"
 <<<"$LIVE_GENERATED_LOCALES"; then
    echo "ERRO: locale PT-BR ou teclado ABNT2 não foi preservado no snapshot final." >&2
    printf 'LANG=%s MODEL=%s LAYOUT=%s VARIANT=%s\n' "$LIVE_PTBR_LANG" "$LIVE_KEYBOARD_MODEL" "$LIVE_KEYBOARD_LAYOUT" "$LIVE_KEYBOARD_VARIANT" >&2
    printf '%s\n' "$LIVE_GENERATED_LOCALES" >&2
    exit 1
fi
echo "O snapshot final contém pt_BR.UTF-8 e teclado ABNT2/br."

echo "Conferindo Flatpak, backend KDE Discover e Flathub no snapshot final da ISO..."
LIVE_FLATPAK_STATUS="$(chroot "$LIVE_ROOT" /usr/bin/dpkg-query -W -f='${Status}' flatpak 2>/dev/null || true)"
LIVE_DISCOVER_FLATPAK_STATUS="$(chroot "$LIVE_ROOT" /usr/bin/dpkg-query -W -f='${Status}' plasma-discover-backend-flatpak 2>/dev/null || true)"
LIVE_FLATHUB_REPO_FILE="$LIVE_ROOT/etc/flatpak/remotes.d/flathub.flatpakrepo"
if [[ "$LIVE_FLATPAK_STATUS" != "install ok installed" ||
    "$LIVE_DISCOVER_FLATPAK_STATUS" != "install ok installed" ||
    ! -s "$LIVE_FLATHUB_REPO_FILE" || -L "$LIVE_FLATHUB_REPO_FILE" ]] ||
    ! cmp -s "$BUILD_FLATHUB_REPO_FILE" "$LIVE_FLATHUB_REPO_FILE"; then
    echo "ERRO: Flatpak, o backend Discover ou a configuração oficial do Flathub não foi preservada no snapshot final." >&2
    exit 1
fi
echo "O snapshot da ISO contém Flatpak, o backend Discover e o .flatpakrepo oficial do Flathub system-wide."
echo "Conferindo a instalação do kernel upstream 6.18 no snapshot live..."
LIVE_BRASIL_KERNEL_META_STATUS="$(chroot "$LIVE_ROOT" /usr/bin/dpkg-query -W -f='${Status}' linux-brasil-6.18 2>/dev/null || true)"
LIVE_BRASIL_MOK_STATUS="$(chroot "$LIVE_ROOT" /usr/bin/dpkg-query -W -f='${Status}' brasil-linux-kernel-mok 2>/dev/null || true)"
LIVE_BRASIL_KERNEL_IMAGE="$(find "$LIVE_ROOT/boot" -maxdepth 1 -type f -name 'vmlinuz-6.18.*-brasil' -print -quit)"
if [[ "$LIVE_BRASIL_KERNEL_META_STATUS" != "install ok installed" ||
    "$LIVE_BRASIL_MOK_STATUS" != "install ok installed" ||
    -z "$LIVE_BRASIL_KERNEL_IMAGE" || ! -s "$LIVE_BRASIL_KERNEL_IMAGE" ]]; then
    echo "ERRO: o snapshot live não contém o kernel 6.18 e o pacote MOK instalados." >&2
    exit 1
fi
LIVE_BRASIL_KERNEL_RELEASE="$(basename "$LIVE_BRASIL_KERNEL_IMAGE" | sed 's/^vmlinuz-//')"
if [[ ! -d "$LIVE_ROOT/lib/modules/$LIVE_BRASIL_KERNEL_RELEASE" ||
    ! -s "$LIVE_ROOT/boot/initrd.img-$LIVE_BRASIL_KERNEL_RELEASE" ]]; then
    echo "ERRO: módulos ou initramfs do kernel 6.18 ausentes no snapshot live." >&2
    exit 1
fi
echo "Snapshot live inclui kernel $LIVE_BRASIL_KERNEL_RELEASE, módulos, initramfs e certificado MOK."

echo "Conferindo o pacote de chave pública APT no snapshot final..."
LIVE_APT_KEYRING_STATUS="$(chroot "$LIVE_ROOT" /usr/bin/dpkg-query -W -f='${Status}' brasil-linux-archive-keyring 2>/dev/null || true)"
if [[ "$LIVE_APT_KEYRING_STATUS" != "install ok installed" ||
    ! -s "$LIVE_BRASIL_APT_KEYRING" ||
    ! -f "$LIVE_BRASIL_APT_KEYRING" ||
    -L "$LIVE_BRASIL_APT_KEYRING" ]] ||
    ! cmp -s "$ROOT/build/apt/brasil-linux-archive-keyring.gpg" "$LIVE_BRASIL_APT_KEYRING" ||
    [[ "$(stat -c '%a' "$LIVE_BRASIL_APT_KEYRING")" != "644" ]]; then
    echo "ERRO: o pacote de chave pública APT não foi instalado corretamente no snapshot live." >&2
    exit 1
fi
echo "Chave pública APT instalada e idêntica ao arquivo versionado."

DEBIAN_KERNEL_META_STATUS="$(chroot "$LIVE_ROOT" /usr/bin/dpkg-query -W -f='${Status}' linux-image-amd64 2>/dev/null || true)"
if [[ "$DEBIAN_KERNEL_META_STATUS" != "install ok installed" ]] ||
    ! find "$LIVE_ROOT/boot" -maxdepth 1 -type f -name 'vmlinuz-*-amd64' -print -quit | grep -q .; then
    echo "ERRO: o kernel Debian amd64 não foi preservado como fallback da mídia live." >&2
    exit 1
fi

echo "Aplicando a identidade BRASIL aos metadados da mídia live..."
sh "$ROOT/scripts/configure-brasil-live-os-release.sh" "$LIVE_ROOT"

echo "Verificando a identidade BRASIL Linux e a preservação do arquivo Debian..."
BRASIL_RELEASE_STATUS="$(chroot "$LIVE_ROOT" /usr/bin/dpkg-query -W -f='${Status}' brasil-release 2>/dev/null || true)"
LIVE_BUILD_ID="$(sed -n 's/^BUILD_ID=//p' "$LIVE_OS_RELEASE")"
if [[ "$BRASIL_RELEASE_STATUS" != "install ok installed" ]] ||
    [[ ! -s "$LIVE_VENDOR_OS_RELEASE" ]] ||
    [[ ! -s "$LIVE_ROOT/usr/lib/os-release.debian" ]] ||
    [[ ! -f "$LIVE_OS_RELEASE" ]] ||
    [[ -L "$LIVE_OS_RELEASE" ]] ||
    ! grep -Fqx 'NAME="BRASIL Linux"' "$LIVE_VENDOR_OS_RELEASE" ||
    ! grep -Fqx 'ID=brasil' "$LIVE_VENDOR_OS_RELEASE" ||
    ! grep -Fqx 'ID_LIKE=debian' "$LIVE_VENDOR_OS_RELEASE" ||
    ! grep -Fqx 'BRASIL_BASE_ID=debian' "$LIVE_VENDOR_OS_RELEASE" ||
    ! grep -Fqx 'BRASIL_BASE_VERSION=13' "$LIVE_VENDOR_OS_RELEASE" ||
    ! grep -Fqx 'BRASIL_BASE_CODENAME=trixie' "$LIVE_VENDOR_OS_RELEASE" ||
    ! grep -Fqx 'NAME="BRASIL Linux"' "$LIVE_OS_RELEASE" ||
    ! grep -Fqx 'ID=brasil' "$LIVE_OS_RELEASE" ||
    ! grep -Fqx 'IMAGE_ID=live' "$LIVE_OS_RELEASE" ||
    [[ -z "$LIVE_BUILD_ID" ]] ||
    ! grep -Fqx "BUILD_ID=$LIVE_BUILD_ID" "$LIVE_OS_RELEASE" ||
    ! grep -Fqx 'NAME="Debian GNU/Linux"' "$LIVE_ROOT/usr/lib/os-release.debian" ||
    ! chroot "$LIVE_ROOT" /usr/bin/dpkg-divert --list /usr/lib/os-release | grep -Fq 'diversion of /usr/lib/os-release to /usr/lib/os-release.debian by brasil-release'; then
    echo "ERRO: a identidade BRASIL não foi instalada com a diversion Debian esperada." >&2
    cat "$LIVE_OS_RELEASE" 2>/dev/null || true
    cat "$LIVE_VENDOR_OS_RELEASE" 2>/dev/null || true
    chroot "$LIVE_ROOT" /usr/bin/dpkg-divert --list /usr/lib/os-release 2>/dev/null || true
    exit 1
fi

echo "Instalando verificador de prontidão Plasma (inativo em hardware físico)..."
bash "$ROOT/scripts/configure-qemu-diagnostic-readiness.sh" "$LIVE_ROOT"

echo "Habilitando a sincronização automática de horário no snapshot final..."
TIMESYNCD_STATUS="$(chroot "$LIVE_ROOT" /usr/bin/dpkg-query -W -f='${Status}' systemd-timesyncd 2>/dev/null || true)"
if [[ "$TIMESYNCD_STATUS" != "install ok installed" ]]; then
    echo "ERRO: systemd-timesyncd não está instalado corretamente no snapshot final." >&2
    exit 1
fi
if [[ ! -x "$LIVE_SYSTEMCTL" ]]; then
    echo "ERRO: systemctl não está disponível no snapshot final." >&2
    exit 1
fi
# The build runs in a minimal bootstrap chroot without systemctl. Use the
# systemctl binary and libraries from the target root in offline mode.
chroot "$LIVE_ROOT" /usr/bin/systemctl --root=/ enable systemd-timesyncd.service
if [[ ! -L "$LIVE_TIMESYNCD_WANTS" ]] ||
    [[ "$(readlink "$LIVE_TIMESYNCD_WANTS")" != "/usr/lib/systemd/system/systemd-timesyncd.service" ]] ||
    ! chroot "$LIVE_ROOT" /usr/bin/systemctl --root=/ is-enabled systemd-timesyncd.service >/dev/null; then
    echo "ERRO: systemd-timesyncd não ficou habilitado em sysinit.target." >&2
    exit 1
fi

if [[ "$INSTALLER_PROFILE" == "calamares" ]]; then
    CALAMARES_SOURCES_HELPER="/usr/share/calamares/helpers/calamares-sources-final"
    CALAMARES_SOURCES_DISTRIBUTION="${CALAMARES_SOURCES_HELPER}.debian"
    echo "Aplicando a integração APT Deb822 específica do Calamares..."
    if [[ ! -x "$LIVE_ROOT$CALAMARES_SOURCES_HELPER" ]] ||
        [[ -e "$LIVE_ROOT$CALAMARES_SOURCES_DISTRIBUTION" ]]; then
        echo "ERRO: helper Debian do Calamares ausente ou já possui uma diversion inesperada." >&2
        exit 1
    fi
    chroot "$LIVE_ROOT" /usr/bin/dpkg-divert --local --add --rename --divert "$CALAMARES_SOURCES_DISTRIBUTION" "$CALAMARES_SOURCES_HELPER"
    install -D -m 0755 "$ROOT/build/installer/calamares-sources-final" "$LIVE_ROOT$CALAMARES_SOURCES_HELPER"
    if [[ ! -x "$LIVE_ROOT$CALAMARES_SOURCES_HELPER" ]] ||
        [[ ! -s "$LIVE_ROOT$CALAMARES_SOURCES_DISTRIBUTION" ]] ||
        ! chroot "$LIVE_ROOT" /usr/bin/dpkg-divert --list "$CALAMARES_SOURCES_HELPER" | grep -Fq "$CALAMARES_SOURCES_DISTRIBUTION"; then
        echo "ERRO: a substituição registrada do helper APT Calamares não foi validada." >&2
        exit 1
    fi
fi

echo "Configurando as fontes APT Deb822 diretamente no snapshot final..."
if [[ ! -s "$LIVE_DEBIAN_KEYRING" ]]; then
    echo "ERRO: chaveiro oficial debian-archive-keyring ausente do snapshot live." >&2
    exit 1
fi
mkdir -p "$LIVE_APT_SOURCES_DIR"
rm -f "$LIVE_ROOT_APT/sources.list"
find "$LIVE_APT_SOURCES_DIR" -maxdepth 1 \( -type f -o -type l \) \( -name '*.list' -o -name '*.sources' \) -delete
cat >"$LIVE_APT_SOURCES_DIR/debian.sources" <<'EOF'
Types: deb deb-src
URIs: https://deb.debian.org/debian/
Suites: trixie trixie-updates
Components: main contrib non-free non-free-firmware
Signed-By: /usr/share/keyrings/debian-archive-keyring.pgp

Types: deb deb-src
URIs: https://cloudfront.debian.net/debian-security/
Suites: trixie-security
Components: main contrib non-free non-free-firmware
Signed-By: /usr/share/keyrings/debian-archive-keyring.pgp
EOF
cat >"$LIVE_APT_SOURCES_DIR/brasil-linux.sources" <<'EOF'
Types: deb
URIs: https://brasillinuxoficial.github.io/BRASIL-LINUX/
Suites: trixie
Components: main
Architectures: amd64
Signed-By: /usr/share/keyrings/brasil-linux-archive-keyring.gpg
EOF
chmod 0644 "$LIVE_APT_SOURCES_DIR/debian.sources" "$LIVE_APT_SOURCES_DIR/brasil-linux.sources"

echo "Verificando identidade BRASIL e fontes APT no snapshot que será usado na ISO..."
if [[ ! -s "$LIVE_OS_RELEASE" ]] ||
    ! grep -Fqx 'ID=brasil' "$LIVE_OS_RELEASE" ||
    ! grep -Fqx 'ID_LIKE=debian' "$LIVE_OS_RELEASE" ||
    ! grep -Fqx 'BRASIL_BASE_ID=debian' "$LIVE_OS_RELEASE" ||
    ! grep -Fqx 'BRASIL_BASE_VERSION=13' "$LIVE_OS_RELEASE" ||
    ! grep -Fqx 'BRASIL_BASE_CODENAME=trixie' "$LIVE_OS_RELEASE" ||
    [[ ! -s "$LIVE_DEBIAN_VERSION_FILE" ]]; then
    echo "ERRO: o snapshot não corresponde ao BRASIL Linux baseado em Debian 13 Trixie." >&2
    cat "$LIVE_OS_RELEASE" 2>/dev/null || true
    cat "$LIVE_DEBIAN_VERSION_FILE" 2>/dev/null || true
    exit 1
fi
DEBIAN_VERSION="$(tr -d '\r\n' <"$LIVE_DEBIAN_VERSION_FILE")"
if [[ ! "$DEBIAN_VERSION" =~ ^13(\.[0-9]+)?$ ]]; then
    echo "ERRO: versão Debian inesperada no snapshot: $DEBIAN_VERSION" >&2
    exit 1
fi

if [[ ! -d "$LIVE_ROOT" ]] ||
    [[ -e "$LIVE_ROOT_APT/sources.list" ]] ||
    [[ ! -s "$LIVE_APT_SOURCES_DIR/debian.sources" ]] ||
    [[ ! -s "$LIVE_APT_SOURCES_DIR/brasil-linux.sources" ]] ||
    [[ ! -s "$LIVE_DEBIAN_KEYRING" ]] ||
    [[ ! -s "$LIVE_BRASIL_APT_KEYRING" ]] ||
    ! grep -Fqx 'Types: deb deb-src' "$LIVE_APT_SOURCES_DIR/debian.sources" ||
    ! grep -Fqx 'URIs: https://deb.debian.org/debian/' "$LIVE_APT_SOURCES_DIR/debian.sources" ||
    ! grep -Fqx 'Suites: trixie trixie-updates' "$LIVE_APT_SOURCES_DIR/debian.sources" ||
    ! grep -Fqx 'URIs: https://cloudfront.debian.net/debian-security/' "$LIVE_APT_SOURCES_DIR/debian.sources" ||
    ! grep -Fqx 'Suites: trixie-security' "$LIVE_APT_SOURCES_DIR/debian.sources" ||
    ! grep -Fqx 'Signed-By: /usr/share/keyrings/debian-archive-keyring.pgp' "$LIVE_APT_SOURCES_DIR/debian.sources" ||
    ! grep -Fqx 'Types: deb' "$LIVE_APT_SOURCES_DIR/brasil-linux.sources" ||
    ! grep -Fqx 'URIs: https://brasillinuxoficial.github.io/BRASIL-LINUX/' "$LIVE_APT_SOURCES_DIR/brasil-linux.sources" ||
    ! grep -Fqx 'Suites: trixie' "$LIVE_APT_SOURCES_DIR/brasil-linux.sources" ||
    ! grep -Fqx 'Components: main' "$LIVE_APT_SOURCES_DIR/brasil-linux.sources" ||
    ! grep -Fqx 'Architectures: amd64' "$LIVE_APT_SOURCES_DIR/brasil-linux.sources" ||
    ! grep -Fqx 'Signed-By: /usr/share/keyrings/brasil-linux-archive-keyring.gpg' "$LIVE_APT_SOURCES_DIR/brasil-linux.sources" ||
    find "$LIVE_APT_SOURCES_DIR" -maxdepth 1 -type f \( -name '*.list' -o -name '*.sources' \) ! -name 'debian.sources' ! -name 'brasil-linux.sources' -print -quit | grep -q .; then
    echo "ERRO: o snapshot final não contém somente as fontes APT deb822 esperadas para Debian Trixie." >&2
    find "$LIVE_ROOT_APT" -maxdepth 3 -type f -print 2>/dev/null || true
    exit 1
fi

echo "Registrando proveniência e inventário exato de pacotes do snapshot live..."
{
    printf 'build_utc='
    date -u +'%Y-%m-%dT%H:%M:%SZ'
    printf 'installer_profile=calamares\n'
    printf 'qemu_diagnostic=false\n'
    printf 'architecture='
    dpkg --print-architecture
    printf 'debian_version=%s\n' "$DEBIAN_VERSION"
    printf 'os_id='
    sed -n 's/^ID=//p' "$LIVE_OS_RELEASE"
    printf 'os_id_like='
    sed -n 's/^ID_LIKE=//p' "$LIVE_OS_RELEASE"
    printf 'debian_base_id='
    sed -n 's/^BRASIL_BASE_ID=//p' "$LIVE_OS_RELEASE"
    printf 'debian_base_version='
    sed -n 's/^BRASIL_BASE_VERSION=//p' "$LIVE_OS_RELEASE"
    printf 'debian_base_codename='
    sed -n 's/^BRASIL_BASE_CODENAME=//p' "$LIVE_OS_RELEASE"
    printf 'base-files_version='
    chroot "$LIVE_ROOT" /usr/bin/dpkg-query -W -f='${Version}\n' base-files
    printf 'live_build='
    lb --version | head -n 1
    printf 'debootstrap='
    debootstrap --version 2>&1 | head -n 1
    printf 'xorriso='
    xorriso -version 2>&1 | head -n 1
} >"$OUT/provenance/build-environment.txt"
chroot "$LIVE_ROOT" /usr/bin/dpkg-query -W -f='${binary:Package}\t${Version}\t${Architecture}\n' | LC_ALL=C sort >"$OUT/provenance/package-manifest.tsv"
rm -rf "$OUT/provenance/apt-sources-chroot"
cp -a "$LIVE_ROOT_APT" "$OUT/provenance/apt-sources-chroot"
test -s "$OUT/provenance/package-manifest.tsv"
test -s "$OUT/provenance/build-environment.txt"
test -s "$OUT/provenance/apt-sources-chroot/sources.list.d/debian.sources"

echo "Gerando a imagem a partir do snapshot já conferido..."
lb binary
lb source

iso="$(find "$WORK" -maxdepth 1 -type f -name '*.iso' -print -quit)"
if [[ -z "$iso" ]]; then
    echo "ERRO: build terminou sem arquivo ISO." >&2
    exit 1
fi

install -m 0644 "$iso" "$OUT/$ISO_NAME"
(
    cd "$OUT"
    sha256sum "$ISO_NAME" >SHA256SUMS
)

echo "Build e verificações de repositório concluídos."
ls -lh "$OUT/$ISO_NAME" "$OUT/SHA256SUMS"
cat "$OUT/SHA256SUMS"
