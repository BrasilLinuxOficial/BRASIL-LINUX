#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/scripts/grub-entry-validation.sh"
INSTALLER_PROFILE="calamares"
LIVE_BOOT_APPEND="boot=live components locales=pt_BR.UTF-8 keyboard-model=pc105 keyboard-layouts=br keyboard-variants=abnt2"
WORK="$ROOT/.build-calamares-work"
OUT="$ROOT/build-output-calamares"
ISO_NAME="brasil-linux-calamares-amd64-experimental.iso"

if [[ "$EUID" -ne 0 ]]; then
    echo "Execute como root: sudo bash scripts/build-base-iso.sh" >&2
    exit 1
fi

for cmd in lb xorriso debootstrap sha256sum chroot dpkg-query dpkg-deb python3 curl mksquashfs unsquashfs; do
    command -v "$cmd" >/dev/null || {
        echo "Dependência ausente: $cmd" >&2
        exit 1
    }
done

verify_brasil_start_menu() {
    local root="$1"
    local menu_binary="$root/usr/libexec/brasil-linux/brasil-start-menu"
    local menu_desktop="$root/usr/share/applications/brasil-start-menu.desktop"

    [[ -x "$menu_binary" ]] || {
        echo "ERRO: o Menu BRASIL não está instalado ou não é executável: $menu_binary." >&2
        return 1
    }
    [[ -s "$menu_desktop" ]] || {
        echo "ERRO: o atalho gráfico do Menu BRASIL está ausente: $menu_desktop." >&2
        return 1
    }
    grep -Fqx 'Exec=/usr/libexec/brasil-linux/brasil-start-menu' "$menu_desktop" || {
        echo "ERRO: o atalho gráfico não aponta para o executável oficial do Menu BRASIL." >&2
        return 1
    }
}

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
    --bootloaders "grub-pc grub-efi" \
    --uefi-secure-boot enable \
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
    --linux-packages linux-image \
    --linux-flavours amd64 \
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
install -m 0755 "$ROOT/build/hooks/9900-verify-brasil-xfce-apt-origin.hook.chroot" "config/hooks/normal/9900-verify-brasil-xfce-apt-origin.hook.chroot"

mkdir -p config/includes.chroot/usr/local/bin config/includes.chroot/usr/local/libexec/brasil-linux config/includes.chroot/usr/share/applications config/includes.chroot/etc/calamares/modules
install -D -m 0644 "$ROOT/build/includes.chroot/etc/live/config.conf.d/10-brasil-linux-user.conf" \
    config/includes.chroot/etc/live/config.conf.d/10-brasil-linux-user.conf
install -D -m 0644 "$ROOT/build/includes.chroot/etc/apt/apt.conf.d/99brasil-live-disable-apt-periodic" \
    config/includes.chroot/etc/apt/apt.conf.d/99brasil-live-disable-apt-periodic
install -m 0644 "$ROOT/build/installer/calamares-bootloader.conf" \
    config/includes.chroot/etc/calamares/modules/bootloader.conf

cp "$ROOT/build/packages/installer-calamares.list.chroot" config/package-lists/blackstar-installer.list.chroot
install -m 0644 "$ROOT/build/includes.chroot/usr/share/applications/calamares-install-debian.desktop" config/includes.chroot/usr/share/applications/calamares-install-debian.desktop
install -D -m 0755 "$ROOT/build/includes.chroot/usr/share/applications/calamares-install-debian.desktop" config/includes.chroot/etc/skel/Desktop/calamares-install-debian.desktop
install -m 0755 "$ROOT/scripts/blackstar-test.sh" config/includes.chroot/usr/local/bin/blackstar-test
install -m 0644 "$ROOT/scripts/blackstar-nvidia-gpu-report.py" config/includes.chroot/usr/local/bin/blackstar-nvidia-gpu-report.py
install -m 0755 "$ROOT/scripts/blackstar-hw-audit.sh" config/includes.chroot/usr/local/bin/blackstar-hw-audit
install -m 0755 "$ROOT/scripts/blackstar-mr9a-audit.sh" config/includes.chroot/usr/local/bin/blackstar-mr9a-audit
install -m 0644 "$ROOT/build/includes.chroot/usr/share/applications/blackstar-mr9a-audit.desktop" config/includes.chroot/usr/share/applications/blackstar-mr9a-audit.desktop
install -m 0644 "$ROOT/build/includes.chroot/usr/share/applications/blackstar-test.desktop" config/includes.chroot/usr/share/applications/blackstar-test.desktop
install -m 0755 "$ROOT/scripts/prepare-calamares-target.sh" config/includes.chroot/usr/local/libexec/brasil-linux/prepare-calamares-target
install -m 0755 "$ROOT/scripts/cleanup-calamares-target.sh" config/includes.chroot/usr/local/libexec/brasil-linux/cleanup-calamares-target
install -m 0755 "$ROOT/scripts/configure-ptbr-defaults.sh" config/includes.chroot/usr/local/libexec/brasil-linux/configure-ptbr-defaults
install -m 0755 "$ROOT/scripts/configure-flathub-remote.sh" config/includes.chroot/usr/local/libexec/brasil-linux/configure-flathub-remote
install -m 0644 "$ROOT/build/installer/security-updates.conf" config/includes.chroot/etc/calamares/modules/security-updates.conf
install -D -m 0644 "$ROOT/build/packages/target-common.list" config/includes.chroot/usr/share/brasil-linux/target-common.list

XFCE_PACKAGE_EXPECTED_VERSION="$(awk -F ': ' '$1 == "Version" { print $2; exit }' "$ROOT/build/brasil-xfce-branding/control")"
if [[ ! "$XFCE_PACKAGE_EXPECTED_VERSION" =~ ^[0-9][A-Za-z0-9.+:~_-]*$ ]]; then
    echo "ERRO: versão inválida no control de brasil-xfce-branding." >&2
    exit 1
fi
XFCE_PACKAGE_EXPECTED_VERSION_FILE="config/includes.chroot/usr/share/brasil-linux/xfce-branding-expected-version"
install -D -m 0644 /dev/null "$XFCE_PACKAGE_EXPECTED_VERSION_FILE"
printf '%s\n' "$XFCE_PACKAGE_EXPECTED_VERSION" >"$XFCE_PACKAGE_EXPECTED_VERSION_FILE"

echo "Construindo os pacotes Debian próprios do BRASIL Linux com a receita compartilhada..."
mkdir -p config/packages.chroot
BRASIL_PACKAGE_OUTPUT="$WORK/brasil-packages"
bash "$ROOT/scripts/build-brasil-packages.sh" "$BRASIL_PACKAGE_OUTPUT"
(
    cd "$BRASIL_PACKAGE_OUTPUT"
    sha256sum --check SHA256SUMS
)
BRASIL_PACKAGE_FILES=("$BRASIL_PACKAGE_OUTPUT"/brasil-*.deb)
if [[ "${#BRASIL_PACKAGE_FILES[@]}" -ne 8 ]]; then
    echo "ERRO: a receita compartilhada deve produzir exatamente oito pacotes BRASIL." >&2
    exit 1
fi

# Install all desktop-independent BRASIL packages and the XFCE branding
# into the Live root. Keep the legacy KDE-only T495 launcher out of the image.
BRASIL_LIVE_PACKAGE_FILES=()
for package_file in "${BRASIL_PACKAGE_FILES[@]}"; do
    package_name="$(dpkg-deb -f "$package_file" Package)"
    if [[ "$package_name" == "brasil-t495-power-kde" ]]; then
        echo "Mantendo brasil-t495-power-kde fora da sessão XFCE única."
        continue
    fi
    BRASIL_LIVE_PACKAGE_FILES+=("$package_file")
done
if [[ "${#BRASIL_LIVE_PACKAGE_FILES[@]}" -ne 7 ]]; then
    echo "ERRO: a sessão XFCE deve receber exatamente sete pacotes BRASIL, sem o launcher KDE." >&2
    exit 1
fi
cp "${BRASIL_LIVE_PACKAGE_FILES[@]}" config/packages.chroot/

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

# lb chroot removes APT sources and indexes after running the normal hooks.
# Inspect the signed candidate recorded by hook 9900 instead of querying the
# now-cleaned APT cache from outside the live-build lifecycle.
BUILD_ROOT="$WORK/chroot"
XFCE_PACKAGE_EXPECTED_VERSION="$(awk -F ': ' '$1 == "Version" { print $2; exit }' "$ROOT/build/brasil-xfce-branding/control")"
XFCE_PACKAGE_EXPECTED_VERSION_FILE="$BUILD_ROOT/usr/share/brasil-linux/xfce-branding-expected-version"
XFCE_PACKAGE_APT_POLICY_FILE="$BUILD_ROOT/var/lib/brasil-linux/xfce-branding-apt-policy.txt"
if [[ ! "$XFCE_PACKAGE_EXPECTED_VERSION" =~ ^[0-9][A-Za-z0-9.+:~_-]*$ ||
    ! -s "$XFCE_PACKAGE_EXPECTED_VERSION_FILE" ||
    -L "$XFCE_PACKAGE_EXPECTED_VERSION_FILE" ||
    "$(cat "$XFCE_PACKAGE_EXPECTED_VERSION_FILE")" != "$XFCE_PACKAGE_EXPECTED_VERSION" ||
    ! -s "$XFCE_PACKAGE_APT_POLICY_FILE" ||
    -L "$XFCE_PACKAGE_APT_POLICY_FILE" ]]; then
    echo "ERRO: hook APT não preservou a versão esperada e a política assinada de brasil-xfce-branding." >&2
    exit 1
fi
XFCE_PACKAGE_APT_POLICY="$(cat "$XFCE_PACKAGE_APT_POLICY_FILE")"
XFCE_PACKAGE_APT_CANDIDATE="$(printf '%s\n' "$XFCE_PACKAGE_APT_POLICY" | awk '/^[[:space:]]*Candidate:/ { print $2; exit }')"
XFCE_PACKAGE_APT_ORIGIN_MATCH="$(grep -F 'https://brasillinuxoficial.github.io/BRASIL-LINUX' <<<"$XFCE_PACKAGE_APT_POLICY" || true)"
if [[ "$XFCE_PACKAGE_APT_CANDIDATE" != "$XFCE_PACKAGE_EXPECTED_VERSION" ||
    -z "$XFCE_PACKAGE_APT_ORIGIN_MATCH" ]]; then
    echo "ERRO: brasil-xfce-branding não foi confirmado como candidato da versão esperada no APT BRASIL assinado." >&2
    printf 'Versão esperada: %s\nCandidato APT: %s\n' "$XFCE_PACKAGE_EXPECTED_VERSION" "${XFCE_PACKAGE_APT_CANDIDATE:-nenhum}" >&2
    printf '%s\n' "$XFCE_PACKAGE_APT_POLICY" >&2
    exit 1
fi
rm -f "$XFCE_PACKAGE_EXPECTED_VERSION_FILE" "config/includes.chroot/usr/share/brasil-linux/xfce-branding-expected-version"
if [[ -e "$XFCE_PACKAGE_EXPECTED_VERSION_FILE" || -L "$XFCE_PACKAGE_EXPECTED_VERSION_FILE" ||
    -e "config/includes.chroot/usr/share/brasil-linux/xfce-branding-expected-version" ||
    -L "config/includes.chroot/usr/share/brasil-linux/xfce-branding-expected-version" ]]; then
    echo "ERRO: marcador temporário da versão Xfce permaneceu no build." >&2
    exit 1
fi
BUILD_XFCE_BRANDING_STATUS="$(chroot "$BUILD_ROOT" /usr/bin/dpkg-query -W -f='${Status}' brasil-xfce-branding 2>/dev/null || true)"
if [[ "$BUILD_XFCE_BRANDING_STATUS" != "install ok installed" ]]; then
    echo "ERRO: o pacote brasil-xfce-branding não foi instalado na sessão Live." >&2
    exit 1
fi
echo "Perfil visual BRASIL Clássico instalado e confirmado no APT BRASIL assinado: $XFCE_PACKAGE_APT_CANDIDATE."
for reporter_file in \
    "$BUILD_ROOT/usr/libexec/brasil-linux/blackstar-bug-report.py" \
    "$BUILD_ROOT/usr/libexec/brasil-linux/blackstar-redact.py" \
    "$BUILD_ROOT/usr/share/applications/blackstar-bug-report.desktop"; do
    [[ -s "$reporter_file" ]] || {
        echo "ERRO: o pacote APT brasil-xfce-branding não instalou o relator de problemas: $reporter_file." >&2
        exit 1
    }
done
[[ -L "$BUILD_ROOT/usr/bin/brasil-bug-report" && -x "$BUILD_ROOT/usr/bin/brasil-bug-report" ]] || {
    echo "ERRO: os comandos do relator de problemas não estão disponíveis após a instalação do pacote XFCE." >&2
    exit 1
}

BUILD_ROOT_RESOLV_CONF="$BUILD_ROOT/etc/resolv.conf"
BUILD_ROOT_RESOLV_BACKUP="$WORK/.build-root-resolv.conf.original"

restore_build_root_resolver() {
    if [[ -e "$BUILD_ROOT_RESOLV_BACKUP" || -L "$BUILD_ROOT_RESOLV_BACKUP" ]]; then
        rm -f "$BUILD_ROOT_RESOLV_CONF"
        cp -a "$BUILD_ROOT_RESOLV_BACKUP" "$BUILD_ROOT_RESOLV_CONF"
        rm -f "$BUILD_ROOT_RESOLV_BACKUP"
        echo "Configuração original de /etc/resolv.conf restaurada no chroot."
    fi
}
trap restore_build_root_resolver EXIT

# These two kernel firmware blobs post-date the Trixie stable firmware snapshot.
# Use Debian's signed Backports archive only while assembling the Live root;
# remove the source again before the final snapshot and installed-system config.
BUILD_FIRMWARE_BACKPORTS_SOURCE="$BUILD_ROOT/etc/apt/sources.list.d/brasil-firmware-backports.sources"
if [[ -e "$BUILD_FIRMWARE_BACKPORTS_SOURCE" || -L "$BUILD_FIRMWARE_BACKPORTS_SOURCE" ]]; then
    echo "ERRO: a fonte temporária de firmware Backports já existe no chroot." >&2
    exit 1
fi
cat >"$BUILD_FIRMWARE_BACKPORTS_SOURCE" <<'EOF'
Types: deb
URIs: https://deb.debian.org/debian/
Suites: trixie-backports
Components: main non-free-firmware
Architectures: amd64
Signed-By: /usr/share/keyrings/debian-archive-keyring.pgp
EOF
chmod 0644 "$BUILD_FIRMWARE_BACKPORTS_SOURCE"

# live-build restores the chroot's original resolv.conf when its chroot stage
# ends. That may be a systemd-resolved stub symlink whose /run target is not
# mounted in this nested build chroot. Reuse the active outer-chroot resolver
# only for this signed APT transaction, then restore the original file/link.
if [[ ! -s /etc/resolv.conf ]] ||
    ! grep -Eq '^[[:space:]]*nameserver[[:space:]]+' /etc/resolv.conf; then
    echo "ERRO: o resolver ativo do ambiente de build está ausente ou inválido." >&2
    exit 1
fi
if [[ ! -e "$BUILD_ROOT_RESOLV_CONF" && ! -L "$BUILD_ROOT_RESOLV_CONF" ]]; then
    echo "ERRO: /etc/resolv.conf original do chroot não existe para restauração segura." >&2
    exit 1
fi
if [[ -e "$BUILD_ROOT_RESOLV_BACKUP" || -L "$BUILD_ROOT_RESOLV_BACKUP" ]]; then
    echo "ERRO: já existe um backup inesperado do resolver do chroot." >&2
    exit 1
fi
cp -a "$BUILD_ROOT_RESOLV_CONF" "$BUILD_ROOT_RESOLV_BACKUP"
rm -f "$BUILD_ROOT_RESOLV_CONF"
install -m 0644 /etc/resolv.conf "$BUILD_ROOT_RESOLV_CONF"
if [[ ! -f "$BUILD_ROOT_RESOLV_CONF" || -L "$BUILD_ROOT_RESOLV_CONF" ]]; then
    echo "ERRO: não foi possível preparar um resolv.conf regular e temporário no chroot." >&2
    exit 1
fi
for resolver_host in deb.debian.org cloudfront.debian.net; do
    if ! chroot "$BUILD_ROOT" /usr/bin/getent ahostsv4 "$resolver_host" >/dev/null; then
        echo "ERRO: o chroot não consegue resolver $resolver_host usando o resolver ativo do runner." >&2
        exit 1
    fi
    echo "DNS do chroot validado: $resolver_host."
done

echo "Atualizando somente firmware Intel e Realtek pela suite oficial Debian Trixie Backports..."
BACKPORTS_UPDATE_SUCCEEDED=false
for attempt in 1 2 3; do
    echo "Atualização APT Backports: tentativa $attempt de 3."
    if chroot "$BUILD_ROOT" /usr/bin/apt-get \
        -o APT::Update::Error-Mode=any \
        -o Acquire::Retries=5 \
        -o Acquire::http::Timeout=30 \
        -o Acquire::https::Timeout=30 \
        -o Acquire::ForceIPv4=true \
        update; then
        BACKPORTS_UPDATE_SUCCEEDED=true
        break
    fi
    if [[ "$attempt" -lt 3 ]]; then
        echo "Atualização APT falhou; aguardando 20 segundos antes de repetir a consulta assinada."
        sleep 20
    fi
done
if [[ "$BACKPORTS_UPDATE_SUCCEEDED" != true ]]; then
    echo "ERRO: não foi possível atualizar os índices Debian estáveis e Backports após três tentativas." >&2
    exit 1
fi
chroot "$BUILD_ROOT" /usr/bin/env DEBIAN_FRONTEND=noninteractive /usr/bin/apt-get \
    -y --no-install-recommends -t trixie-backports \
    install firmware-intel-graphics firmware-realtek

INTEL_XE3_FIRMWARE="$BUILD_ROOT/usr/lib/firmware/i915/xe3lpd_3002_dmc.bin"
REALTEK_RTL8127_FIRMWARE="$BUILD_ROOT/usr/lib/firmware/rtl_nic/rtl8127a-1.fw"
if [[ ! -s "$INTEL_XE3_FIRMWARE" && ! -s "$BUILD_ROOT/lib/firmware/i915/xe3lpd_3002_dmc.bin" ]]; then
    echo "ERRO: firmware Intel xe3lpd_3002_dmc.bin não foi instalado pelo pacote Debian." >&2
    exit 1
fi
if [[ ! -s "$REALTEK_RTL8127_FIRMWARE" && ! -s "$BUILD_ROOT/lib/firmware/rtl_nic/rtl8127a-1.fw" ]]; then
    echo "ERRO: firmware Realtek rtl8127a-1.fw não foi instalado pelo pacote Debian." >&2
    exit 1
fi
chroot "$BUILD_ROOT" /usr/bin/dpkg-query -W -f='${binary:Package} ${Version}\n' \
    firmware-intel-graphics firmware-realtek

echo "Removendo a fonte temporária Trixie Backports e seus índices antes do snapshot..."
rm -f "$BUILD_FIRMWARE_BACKPORTS_SOURCE"
find "$BUILD_ROOT/var/lib/apt/lists" -type f -name '*trixie-backports*' -delete
if [[ -e "$BUILD_FIRMWARE_BACKPORTS_SOURCE" || -L "$BUILD_FIRMWARE_BACKPORTS_SOURCE" ]] ||
    grep -R -E '^[[:space:]]*Suites:.*trixie-backports|^[[:space:]]*deb .*trixie-backports' \
        "$BUILD_ROOT/etc/apt" 2>/dev/null ||
    find "$BUILD_ROOT/var/lib/apt/lists" -type f -name '*trixie-backports*' -print -quit | grep -q .; then
    echo "ERRO: Trixie Backports permaneceu configurado ou indexado no sistema live." >&2
    exit 1
fi
echo "Firmware Intel Xe3 e Realtek RTL8127 presentes; fonte e índices Backports removidos sem uma segunda atualização APT."
restore_build_root_resolver

echo "Configurando português brasileiro e teclado ABNT2 na raiz usada pelo Calamares..."
bash "$ROOT/scripts/configure-ptbr-defaults.sh" "$BUILD_ROOT"

echo "Verificando a sessão XFCE e a identidade visual BRASIL Clássico..."
BUILD_T495_KDE_STATUS="$(chroot "$BUILD_ROOT" /usr/bin/dpkg-query -W -f='${Status}' brasil-t495-power-kde 2>/dev/null || true)"
if [[ "$BUILD_T495_KDE_STATUS" == "install ok installed" ]]; then
    echo "ERRO: launcher de energia específico do KDE não pode ser instalado na sessão XFCE." >&2
    exit 1
fi
for package in xfce4-session xfce4-panel xfwm4 xfdesktop4 thunar lightdm lightdm-gtk-greeter brasil-xfce-branding xdg-desktop-portal xdg-desktop-portal-gtk gsettings-desktop-schemas dconf-gsettings-backend libglib2.0-bin; do
    status="$(chroot "$BUILD_ROOT" /usr/bin/dpkg-query -W -f='${Status}' "$package" 2>/dev/null || true)"
    [[ "$status" == "install ok installed" ]] || {
        echo "ERRO: componente obrigatório da sessão XFCE ausente: $package ($status)." >&2
        exit 1
    }
done
verify_brasil_start_menu "$BUILD_ROOT"
for desktop_package in task-kde-desktop plasma-workspace plasma-desktop sddm plasma-welcome plasma-discover plasma-discover-backend-flatpak plasma-discover-backend-fwupd brasil-t495-power-kde; do
    status="$(chroot "$BUILD_ROOT" /usr/bin/dpkg-query -W -f='${Status}' "$desktop_package" 2>/dev/null || true)"
    if [[ "$status" == "install ok installed" ]]; then
        echo "ERRO: a ISO XFCE única contém componente de desktop KDE: $desktop_package." >&2
        exit 1
    fi
done
for theme_file in \
    "$BUILD_ROOT/usr/share/themes/BRASIL-Classico/gtk-3.0/gtk.css" \
    "$BUILD_ROOT/usr/share/themes/BRASIL-Classico/xfwm4/themerc" \
    "$BUILD_ROOT/usr/share/themes/BRASIL-Classico-Escuro/gtk-3.0/gtk.css" \
    "$BUILD_ROOT/usr/share/themes/BRASIL-Classico-Escuro/xfwm4/themerc" \
    "$BUILD_ROOT/usr/libexec/brasil-linux/brasil-theme-selector" \
    "$BUILD_ROOT/usr/share/applications/brasil-theme-selector.desktop" \
    "$BUILD_ROOT/usr/share/icons/hicolor/scalable/apps/brasil-linux-menu.svg" \
    "$BUILD_ROOT/etc/skel/.config/xfce4/xfconf/xfce-perchannel-xml/xfce4-panel.xml"; do
    [[ -s "$theme_file" ]] || {
        echo "ERRO: ativo obrigatório do BRASIL Clássico não foi instalado: $theme_file." >&2
        exit 1
    }
done

PORTAL_CONFIG="$BUILD_ROOT/usr/share/xdg-desktop-portal/xfce-portals.conf"
[[ -s "$PORTAL_CONFIG" ]] && grep -Fq 'default=gtk;' "$PORTAL_CONFIG" || {
    echo "ERRO: o XFCE precisa do backend GTK do XDG Desktop Portal para publicar a preferência de tema escuro." >&2
    exit 1
}
GTK_PORTAL_CONFIG="$BUILD_ROOT/usr/share/xdg-desktop-portal/portals/gtk.portal"
[[ -s "$GTK_PORTAL_CONFIG" ]] && grep -Fq 'org.freedesktop.impl.portal.Settings;' "$GTK_PORTAL_CONFIG" || {
    echo "ERRO: o backend GTK do XDG Desktop Portal não anuncia a interface Settings." >&2
    exit 1
}
for appearance_key in gtk-theme color-scheme; do
    [[ "$(chroot "$BUILD_ROOT" /usr/bin/gsettings writable org.gnome.desktop.interface "$appearance_key" 2>/dev/null || true)" == true ]] || {
        echo "ERRO: a preferência moderna de aparência não está disponível no sistema Live: $appearance_key." >&2
        exit 1
    }
done

echo "Verificando a infraestrutura Flatpak no desktop XFCE..."
BUILD_FLATPAK_STATUS="$(chroot "$BUILD_ROOT" /usr/bin/dpkg-query -W -f='${Status}' flatpak 2>/dev/null || true)"
BUILD_DISCOVER_STATUS="$(chroot "$BUILD_ROOT" /usr/bin/dpkg-query -W -f='${Status}' plasma-discover 2>/dev/null || true)"
if [[ "$BUILD_DISCOVER_STATUS" == "install ok installed" ]]; then
    echo "ERRO: KDE Discover não pode estar instalado no XFCE único." >&2
    exit 1
fi
if [[ "$BUILD_FLATPAK_STATUS" != "install ok installed" ]]; then
    echo "ERRO: Flatpak não foi instalado no desktop XFCE." >&2
    exit 1
fi

echo "Pré-configurando o remoto estático oficial do Flathub..."
BUILD_FLATHUB_REPO_FILE="$BUILD_ROOT/usr/share/flatpak/remotes.d/flathub.flatpakrepo"
bash "$ROOT/scripts/configure-flathub-remote.sh" "$BUILD_ROOT"
if [[ ! -s "$BUILD_FLATHUB_REPO_FILE" || -L "$BUILD_FLATHUB_REPO_FILE" ]]; then
    echo "ERRO: o arquivo de configuração system-wide do Flathub não foi instalado." >&2
    exit 1
fi
BUILD_DEBIAN_KERNEL_META_STATUS="$(chroot "$BUILD_ROOT" /usr/bin/dpkg-query -W -f='${Status}' linux-image-amd64 2>/dev/null || true)"
BUILD_DEBIAN_KERNEL_IMAGE="$(find "$BUILD_ROOT/boot" -maxdepth 1 -type f -name 'vmlinuz-*-amd64' -print | sort -V | tail -n 1)"
if [[ "$BUILD_DEBIAN_KERNEL_META_STATUS" != "install ok installed" ||
    -z "$BUILD_DEBIAN_KERNEL_IMAGE" || ! -s "$BUILD_DEBIAN_KERNEL_IMAGE" ]]; then
    echo "ERRO: live-build não instalou a imagem oficial linux-image-amd64 do Debian." >&2
    chroot "$BUILD_ROOT" /usr/bin/dpkg-query -W 'linux-image*' 2>/dev/null || true
    exit 1
fi
BUILD_DEBIAN_KERNEL_RELEASE="${BUILD_DEBIAN_KERNEL_IMAGE##*/vmlinuz-}"
BUILD_DEBIAN_KERNEL_INITRAMFS="$BUILD_ROOT/boot/initrd.img-$BUILD_DEBIAN_KERNEL_RELEASE"
if [[ ! -d "$BUILD_ROOT/lib/modules/$BUILD_DEBIAN_KERNEL_RELEASE" ||
    ! -s "$BUILD_DEBIAN_KERNEL_INITRAMFS" ]]; then
    echo "ERRO: módulos ou initramfs do kernel Debian $BUILD_DEBIAN_KERNEL_RELEASE estão ausentes." >&2
    exit 1
fi

# live-build re-adds config/packages.chroot as a temporary file:/packages
# repository every time it enters chroot_archives install. Its pin priority
# (1001) makes the later binary phase attempt to reinstall the same packages
# from localhost and can make APT report a false downgrade (1.0.0 => 1.0.0).
# The seven selected BRASIL packages have already been installed into the live root above, so
# remove only their local .deb inputs before installer/binary phases.
echo "Verificando os sete pacotes BRASIL da sessão XFCE antes de remover os arquivos temporários..."
for package_file in "${BRASIL_LIVE_PACKAGE_FILES[@]}"; do
    package_name="$(dpkg-deb -f "$package_file" Package)"
    package_status="$(chroot "$BUILD_ROOT" /usr/bin/dpkg-query -W -f='${Status}' "$package_name" 2>/dev/null || true)"
    if [[ "$package_status" != "install ok installed" ]]; then
        echo "ERRO: o pacote BRASIL $package_name não foi instalado antes da limpeza do repositório local." >&2
        exit 1
    fi
done

echo "Removendo os arquivos .deb temporários para impedir que o live-build recrie file:/packages..."
for package_file in "${BRASIL_LIVE_PACKAGE_FILES[@]}"; do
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

echo "Configurando o Calamares para instalar a única sessão XFCE local..."
bash "$ROOT/scripts/configure-calamares-desktop-profiles.sh" \
    "$BUILD_ROOT" "$ROOT/build/installer"
CALAMARES_SETTINGS="$BUILD_ROOT/etc/calamares/settings.conf"
CALAMARES_PREPARE_CONFIG="$BUILD_ROOT/etc/calamares/modules/prepare-target.conf"
CALAMARES_CLEANUP_CONFIG="$BUILD_ROOT/etc/calamares/modules/cleanup-target.conf"
CALAMARES_SECURITY_CONFIG="$BUILD_ROOT/etc/calamares/modules/security-updates.conf"
CALAMARES_UNPACKFS_CONFIG="$BUILD_ROOT/etc/calamares/modules/unpackfs.conf"
if [[ ! -s "$CALAMARES_PREPARE_CONFIG" || -L "$CALAMARES_PREPARE_CONFIG" ||
    ! -s "$CALAMARES_CLEANUP_CONFIG" || -L "$CALAMARES_CLEANUP_CONFIG" ||
    ! -s "$CALAMARES_SECURITY_CONFIG" || -L "$CALAMARES_SECURITY_CONFIG" ||
    ! -s "$CALAMARES_UNPACKFS_CONFIG" || -L "$CALAMARES_UNPACKFS_CONFIG" ]] ||
    [[ "$(grep -Fc 'shellprocess@prepare-target' "$CALAMARES_SETTINGS")" -ne 1 ]] ||
    [[ "$(grep -Fc 'shellprocess@cleanup-target' "$CALAMARES_SETTINGS")" -ne 1 ]] ||
    [[ "$(grep -Fc 'shellprocess@configure-security-updates' "$CALAMARES_SETTINGS")" -ne 1 ]] ||
    [[ "$(grep -Fc '  - unpackfs' "$CALAMARES_SETTINGS")" -ne 1 ]] ||
    [[ "$(grep -Fc '  - packages' "$CALAMARES_SETTINGS")" -ne 1 ]] ||
    grep -Eiq 'packagechooser|brasil-profile' "$CALAMARES_SETTINGS"; then
    echo "ERRO: Calamares não ficou configurado para uma única instalação XFCE offline." >&2
    exit 1
fi
for live_helper in prepare-calamares-target cleanup-calamares-target configure-ptbr-defaults configure-flathub-remote; do
    [[ -x "$BUILD_ROOT/usr/local/libexec/brasil-linux/$live_helper" ]] || {
        echo "ERRO: auxiliar Live do Calamares ausente: $live_helper." >&2
        exit 1
    }
done
[[ -s "$BUILD_ROOT/usr/share/brasil-linux/target-common.list" ]] || {
    echo "ERRO: lista de pacotes comuns do alvo Xfce ausente na sessão Live." >&2
    exit 1
}
CALAMARES_PACKAGES_CONFIG="$BUILD_ROOT/etc/calamares/modules/packages.conf"
if [[ ! -s "$CALAMARES_PACKAGES_CONFIG" ]]; then
    echo "ERRO: configuração de pacotes do Calamares Debian ausente no sistema live." >&2
    exit 1
fi
for protected_calamares_package in linux-image-amd64; do
    if grep -Eq "(^|[^[:alnum:]_.+-])${protected_calamares_package}([^[:alnum:]_.+-]|$)" "$CALAMARES_PACKAGES_CONFIG"; then
        echo "ERRO: a configuração de remoção do Calamares inclui pacote necessário ao Secure Boot: $protected_calamares_package." >&2
        exit 1
    fi
done
for security_package in unattended-upgrades powermgmt-base brasil-security-updates; do
    UPDATE_PACKAGE_STATUS="$(chroot "$BUILD_ROOT" /usr/bin/dpkg-query -W -f='${Status}' "$security_package" 2>/dev/null || true)"
    if [[ "$UPDATE_PACKAGE_STATUS" != "install ok installed" ]]; then
        echo "ERRO: pacote necessário à política Debian Security ausente do Calamares: $security_package." >&2
        exit 1
    fi
done
[[ -x "$BUILD_ROOT/usr/libexec/brasil-linux/configure-security-auto-updates" ]] || {
    echo "ERRO: helper do pacote brasil-security-updates ausente do rootfs." >&2
    exit 1
}
echo "Configuração do Calamares preserva o kernel Debian e inclui o pacote APT de atualizações de segurança."

echo "Kernel Debian selecionado para a sessão Live: $(basename "$BUILD_DEBIAN_KERNEL_IMAGE")"

lb installer

# binary_chroot moves the original build root to chroot/chroot. Save the
# validated vendor descriptor digest before that move so the final snapshot
# can be checked without depending on the old path still existing.
if [[ ! -s "$BUILD_FLATHUB_REPO_FILE" || -L "$BUILD_FLATHUB_REPO_FILE" ]]; then
    echo "ERRO: descriptor Flathub validado no rootfs de build ausente antes do snapshot." >&2
    exit 1
fi
BUILD_FLATHUB_REPO_SHA256="$(sha256sum "$BUILD_FLATHUB_REPO_FILE" | awk '{print $1}')"
if [[ ! "$BUILD_FLATHUB_REPO_SHA256" =~ ^[a-f0-9]{64}$ ]]; then
    echo "ERRO: não foi possível calcular um SHA-256 válido para o descriptor Flathub do build." >&2
    exit 1
fi
echo "SHA-256 do descriptor Flathub antes do snapshot: $BUILD_FLATHUB_REPO_SHA256"

echo "Criando o snapshot final do sistema live com live-build..."
lb binary_chroot

LIVE_ROOT="$WORK/chroot/chroot"
LIVE_APT_DISABLE_POLICY="$LIVE_ROOT/etc/apt/apt.conf.d/99brasil-live-disable-apt-periodic"
bash "$ROOT/scripts/cleanup-build-apt-diagnostics.sh" --live-root "$LIVE_ROOT"
for live_policy_file in 99brasil-security-updates-periodic 52brasil-security-updates; do
    if [[ -e "$LIVE_ROOT/etc/apt/apt.conf.d/$live_policy_file" || -L "$LIVE_ROOT/etc/apt/apt.conf.d/$live_policy_file" ]]; then
        echo "ERRO: configuração de atualização do sistema instalado vazou para a sessão Live: $live_policy_file." >&2
        exit 1
    fi
done
if [[ ! -s "$LIVE_APT_DISABLE_POLICY" || -L "$LIVE_APT_DISABLE_POLICY" ]] ||
    ! grep -Fqx 'APT::Periodic::Update-Package-Lists "0";' "$LIVE_APT_DISABLE_POLICY" ||
    ! grep -Fqx 'APT::Periodic::Download-Upgradeable-Packages "0";' "$LIVE_APT_DISABLE_POLICY" ||
    ! grep -Fqx 'APT::Periodic::Unattended-Upgrade "0";' "$LIVE_APT_DISABLE_POLICY" ||
    ! grep -Fqx 'APT::Periodic::AutocleanInterval "0";' "$LIVE_APT_DISABLE_POLICY"; then
    echo "ERRO: a sessão Live precisa de um override APT explícito que desative atividades periódicas." >&2
    exit 1
fi

for live_periodic_setting in Update-Package-Lists Download-Upgradeable-Packages Unattended-Upgrade AutocleanInterval; do
    LIVE_PERIODIC_VALUE="$(chroot "$LIVE_ROOT" /usr/bin/apt-config shell BRASIL_LIVE_APT "APT::Periodic::$live_periodic_setting")"
    [[ "$LIVE_PERIODIC_VALUE" == "BRASIL_LIVE_APT='0'" ]] || {
        echo "ERRO: APT periódico efetivo não está desativado no Live: $live_periodic_setting=$LIVE_PERIODIC_VALUE." >&2
        exit 1
    }
done
LIVE_USER_CONFIG="$LIVE_ROOT/etc/live/config.conf.d/10-brasil-linux-user.conf"
if [[ ! -s "$LIVE_USER_CONFIG" || -L "$LIVE_USER_CONFIG" ]] ||
    ! grep -Fqx 'LIVE_USER_FULLNAME="BRASIL Linux"' "$LIVE_USER_CONFIG"; then
    echo "ERRO: live-config não recebeu o nome público BRASIL Linux para a conta temporária da sessão Live." >&2
    exit 1
fi
LIVE_SETTINGS="$LIVE_ROOT/etc/calamares/settings.conf"
LIVE_PREPARE_CONFIG="$LIVE_ROOT/etc/calamares/modules/prepare-target.conf"
LIVE_CLEANUP_CONFIG="$LIVE_ROOT/etc/calamares/modules/cleanup-target.conf"
LIVE_SECURITY_CONFIG="$LIVE_ROOT/etc/calamares/modules/security-updates.conf"
LIVE_UNPACKFS_CONFIG="$LIVE_ROOT/etc/calamares/modules/unpackfs.conf"
if [[ ! -s "$LIVE_PREPARE_CONFIG" || -L "$LIVE_PREPARE_CONFIG" ||
    ! -s "$LIVE_CLEANUP_CONFIG" || -L "$LIVE_CLEANUP_CONFIG" ||
    ! -s "$LIVE_SECURITY_CONFIG" || -L "$LIVE_SECURITY_CONFIG" ||
    ! -s "$LIVE_UNPACKFS_CONFIG" || -L "$LIVE_UNPACKFS_CONFIG" ]] ||
    [[ ! -x "$LIVE_ROOT/usr/libexec/brasil-linux/configure-security-auto-updates" ]] ||
    [[ "$(grep -Fc 'shellprocess@prepare-target' "$LIVE_SETTINGS")" -ne 1 ]] ||
    [[ "$(grep -Fc 'shellprocess@cleanup-target' "$LIVE_SETTINGS")" -ne 1 ]] ||
    [[ "$(grep -Fc 'shellprocess@configure-security-updates' "$LIVE_SETTINGS")" -ne 1 ]] ||
    [[ "$(grep -Fc '  - unpackfs' "$LIVE_SETTINGS")" -ne 1 ]] ||
    [[ "$(grep -Fc '  - packages' "$LIVE_SETTINGS")" -ne 1 ]] ||
    ! grep -Fq '/run/calamares/selected-rootfs.squashfs' "$LIVE_UNPACKFS_CONFIG" ||
    grep -Fq 'usr/libexec/brasil-linux/configure-security-auto-updates' "$LIVE_UNPACKFS_CONFIG" ||
    ! grep -Fq 'etc/calamares/modules/security-updates.conf' "$LIVE_UNPACKFS_CONFIG" ||
    ! grep -Fq 'etc/skel/Desktop/calamares-install-debian.desktop' "$LIVE_UNPACKFS_CONFIG" ||
    ! grep -Fq 'usr/share/applications/calamares-install-debian.desktop' "$LIVE_UNPACKFS_CONFIG" ||
    grep -Eiq 'packagechooser|brasil-profile' "$LIVE_SETTINGS"; then
    echo "ERRO: configuração Calamares XFCE offline não foi preservada no snapshot." >&2
    exit 1
fi
for live_helper in prepare-calamares-target cleanup-calamares-target configure-ptbr-defaults configure-flathub-remote; do
    [[ -x "$LIVE_ROOT/usr/local/libexec/brasil-linux/$live_helper" ]] || {
        echo "ERRO: auxiliar de preparação do destino ausente no snapshot: $live_helper." >&2
        exit 1
    }
done
grep -Fq "prepare-calamares-target" "$LIVE_PREPARE_CONFIG"
grep -Fq "cleanup-calamares-target" "$LIVE_CLEANUP_CONFIG"
echo "O Calamares extrairá o mesmo SquashFS XFCE local usado no Live, sem download ou escolha de desktop."
LIVE_ROOT_APT="$LIVE_ROOT/etc/apt"
LIVE_APT_SOURCES_DIR="$LIVE_ROOT_APT/sources.list.d"
LIVE_DEBIAN_KEYRING="$LIVE_ROOT/usr/share/keyrings/debian-archive-keyring.pgp"
LIVE_BRASIL_APT_KEYRING="$LIVE_ROOT/usr/share/keyrings/brasil-linux-archive-keyring.gpg"
LIVE_VENDOR_OS_RELEASE="$LIVE_ROOT/usr/lib/os-release"
LIVE_OS_RELEASE="$LIVE_ROOT/etc/os-release"
LIVE_DEBIAN_VERSION_FILE="$LIVE_ROOT/etc/debian_version"
LIVE_TIMESYNCD_WANTS="$LIVE_ROOT/etc/systemd/system/sysinit.target.wants/systemd-timesyncd.service"
LIVE_APPARMOR_WANTS="$LIVE_ROOT/etc/systemd/system/sysinit.target.wants/apparmor.service"
LIVE_SYSTEMCTL="$LIVE_ROOT/usr/bin/systemctl"

echo "Conferindo XFCE, ausência do KDE e identidade BRASIL Clássico no snapshot final..."
for package in xfce4-session xfce4-panel xfwm4 xfdesktop4 thunar lightdm lightdm-gtk-greeter brasil-xfce-branding xdg-desktop-portal xdg-desktop-portal-gtk gsettings-desktop-schemas dconf-gsettings-backend libglib2.0-bin; do
    status="$(chroot "$LIVE_ROOT" /usr/bin/dpkg-query -W -f='${Status}' "$package" 2>/dev/null || true)"
    [[ "$status" == "install ok installed" ]] || {
        echo "ERRO: componente XFCE ausente no snapshot final: $package ($status)." >&2
        exit 1
    }
done
verify_brasil_start_menu "$LIVE_ROOT"
for desktop_package in task-kde-desktop plasma-workspace plasma-desktop sddm plasma-welcome plasma-discover plasma-discover-backend-flatpak plasma-discover-backend-fwupd brasil-t495-power-kde; do
    status="$(chroot "$LIVE_ROOT" /usr/bin/dpkg-query -W -f='${Status}' "$desktop_package" 2>/dev/null || true)"
    if [[ "$status" == "install ok installed" ]]; then
        echo "ERRO: o snapshot final contém um segundo ambiente KDE: $desktop_package." >&2
        exit 1
    fi
done
for theme_file in \
    "$LIVE_ROOT/usr/share/themes/BRASIL-Classico/gtk-3.0/gtk.css" \
    "$LIVE_ROOT/usr/share/themes/BRASIL-Classico/xfwm4/themerc" \
    "$LIVE_ROOT/usr/share/icons/hicolor/scalable/apps/brasil-linux-menu.svg" \
    "$LIVE_ROOT/etc/skel/.config/xfce4/xfconf/xfce-perchannel-xml/xfce4-panel.xml"; do
    [[ -s "$theme_file" ]] || {
        echo "ERRO: identidade BRASIL Clássico incompleta no snapshot: $theme_file." >&2
        exit 1
    }
done
LIVE_PORTAL_CONFIG="$LIVE_ROOT/usr/share/xdg-desktop-portal/xfce-portals.conf"
[[ -s "$LIVE_PORTAL_CONFIG" ]] && grep -Fq 'default=gtk;' "$LIVE_PORTAL_CONFIG" || {
    echo "ERRO: o snapshot Live não contém a seleção GTK do XDG Desktop Portal." >&2
    exit 1
}
LIVE_GTK_PORTAL_CONFIG="$LIVE_ROOT/usr/share/xdg-desktop-portal/portals/gtk.portal"
[[ -s "$LIVE_GTK_PORTAL_CONFIG" ]] && grep -Fq 'org.freedesktop.impl.portal.Settings;' "$LIVE_GTK_PORTAL_CONFIG" || {
    echo "ERRO: o snapshot Live não oferece a interface Settings pelo backend GTK." >&2
    exit 1
}
for appearance_key in gtk-theme color-scheme; do
    [[ "$(chroot "$LIVE_ROOT" /usr/bin/gsettings writable org.gnome.desktop.interface "$appearance_key" 2>/dev/null || true)" == true ]] || {
        echo "ERRO: o snapshot final não oferece a preferência de aparência: $appearance_key." >&2
        exit 1
    }
done
echo "XFCE único, LightDM, painel BRASIL, tema GTK/Xfwm4 e menu original presentes; pacotes KDE ausentes."

echo "Conferindo locale PT-BR e teclado ABNT2 no snapshot final da ISO..."
LIVE_PTBR_LANG="$(sed -n 's/^LANG=//p' "$LIVE_ROOT/etc/locale.conf" 2>/dev/null | tail -n 1)"
LIVE_DEFAULT_PTBR_LANG="$(sed -n 's/^LANG=//p' "$LIVE_ROOT/etc/default/locale" 2>/dev/null | tail -n 1)"
if [[ -L "$LIVE_ROOT/etc/default/locale" ]] &&
    [[ "$(readlink -- "$LIVE_ROOT/etc/default/locale")" != "../locale.conf" ]]; then
    echo "ERRO: o link de compatibilidade /etc/default/locale aponta para um destino inesperado." >&2
    exit 1
fi
LIVE_KEYBOARD_MODEL="$(sed -n 's/^XKBMODEL=//p' "$LIVE_ROOT/etc/default/keyboard" 2>/dev/null | tr -d '"')"
LIVE_KEYBOARD_LAYOUT="$(sed -n 's/^XKBLAYOUT=//p' "$LIVE_ROOT/etc/default/keyboard" 2>/dev/null | tr -d '"')"
LIVE_KEYBOARD_VARIANT="$(sed -n 's/^XKBVARIANT=//p' "$LIVE_ROOT/etc/default/keyboard" 2>/dev/null | tr -d '"')"
LIVE_KEYBOARD_OPTIONS="$(sed -n 's/^XKBOPTIONS=//p' "$LIVE_ROOT/etc/default/keyboard" 2>/dev/null | tr -d '"')"
LIVE_GENERATED_LOCALES="$(chroot "$LIVE_ROOT" /usr/bin/locale -a)"
if [[ ! -s "$LIVE_ROOT/etc/locale.conf" ||
    -L "$LIVE_ROOT/etc/locale.conf" ||
    ! -s "$LIVE_ROOT/etc/default/locale" ||
    "$LIVE_PTBR_LANG" != "pt_BR.UTF-8" ||
    "$LIVE_DEFAULT_PTBR_LANG" != "$LIVE_PTBR_LANG" ||
    "$LIVE_KEYBOARD_MODEL" != "pc105" ||
    "$LIVE_KEYBOARD_LAYOUT" != "br" ||
    "$LIVE_KEYBOARD_VARIANT" != "abnt2" ||
    -n "$LIVE_KEYBOARD_OPTIONS" ]] ||
    ! grep -Eiq '^pt_BR\.utf8$' <<<"$LIVE_GENERATED_LOCALES"; then
    echo "ERRO: locale PT-BR ou teclado ABNT2 genérico não foi preservado no snapshot final." >&2
    printf 'LANG=%s LEGACY_LANG=%s MODEL=%s LAYOUT=%s VARIANT=%s OPTIONS=%s\n' "$LIVE_PTBR_LANG" "$LIVE_DEFAULT_PTBR_LANG" "$LIVE_KEYBOARD_MODEL" "$LIVE_KEYBOARD_LAYOUT" "$LIVE_KEYBOARD_VARIANT" "$LIVE_KEYBOARD_OPTIONS" >&2
    printf '%s\n' "$LIVE_GENERATED_LOCALES" >&2
    exit 1
fi
echo "O snapshot final contém pt_BR.UTF-8 e XKB pc105/br(abnt2); br(thinkpad) permanece disponível para seleção."

echo "Conferindo Flatpak e Flathub no snapshot final da ISO..."
LIVE_FLATPAK_STATUS="$(chroot "$LIVE_ROOT" /usr/bin/dpkg-query -W -f='${Status}' flatpak 2>/dev/null || true)"
LIVE_FLATHUB_REPO_FILE="$LIVE_ROOT/usr/share/flatpak/remotes.d/flathub.flatpakrepo"
if [[ "$LIVE_FLATPAK_STATUS" != "install ok installed" ]]; then
    echo "ERRO: Flatpak ausente no snapshot final." >&2
    exit 1
fi
if [[ ! -s "$LIVE_FLATHUB_REPO_FILE" || -L "$LIVE_FLATHUB_REPO_FILE" ]]; then
    echo "ERRO: descriptor oficial do Flathub ausente, vazio ou symlink no snapshot final: $LIVE_FLATHUB_REPO_FILE" >&2
    ls -ld "$LIVE_ROOT/usr/share/flatpak" "$LIVE_ROOT/usr/share/flatpak/remotes.d" 2>&1 || true
    find "$LIVE_ROOT/usr/share/flatpak" -maxdepth 3 -type f -name '*.flatpakrepo' -print 2>&1 || true
    exit 1
fi
LIVE_FLATHUB_REPO_SHA256="$(sha256sum "$LIVE_FLATHUB_REPO_FILE" | awk '{print $1}')"
if [[ "$LIVE_FLATHUB_REPO_SHA256" != "$BUILD_FLATHUB_REPO_SHA256" ]]; then
    echo "ERRO: SHA-256 do descriptor Flathub no snapshot difere do arquivo validado antes de lb binary_chroot." >&2
    printf 'build=%s\nsnapshot=%s\n' "$BUILD_FLATHUB_REPO_SHA256" "$LIVE_FLATHUB_REPO_SHA256" >&2
    exit 1
fi
echo "Snapshot final contém Flatpak e descriptor Flathub em /usr/share/flatpak/remotes.d; SHA-256 $LIVE_FLATHUB_REPO_SHA256 conferido."
echo "Conferindo o chaveiro APT BRASIL no snapshot final..."
if [[ ! -s "$LIVE_BRASIL_APT_KEYRING" ]] ||
    ! cmp -s "$ROOT/build/apt/brasil-linux-archive-keyring.gpg" "$LIVE_BRASIL_APT_KEYRING"; then
    echo "ERRO: o chaveiro APT BRASIL no snapshot não corresponde ao arquivo público versionado." >&2
    exit 1
fi

echo "Conferindo o kernel oficial Debian no snapshot live..."
DEBIAN_KERNEL_META_STATUS="$(chroot "$LIVE_ROOT" /usr/bin/dpkg-query -W -f='${Status}' linux-image-amd64 2>/dev/null || true)"
LIVE_DEBIAN_KERNEL_IMAGE="$(find "$LIVE_ROOT/boot" -maxdepth 1 -type f -name 'vmlinuz-*-amd64' -print | sort -V | tail -n 1)"
if [[ "$DEBIAN_KERNEL_META_STATUS" != "install ok installed" ||
    -z "$LIVE_DEBIAN_KERNEL_IMAGE" || ! -s "$LIVE_DEBIAN_KERNEL_IMAGE" ]]; then
    echo "ERRO: o kernel Debian amd64 não foi preservado na mídia live." >&2
    exit 1
fi
LIVE_DEBIAN_KERNEL_RELEASE="$(basename "$LIVE_DEBIAN_KERNEL_IMAGE" | sed 's/^vmlinuz-//')"
LIVE_DEBIAN_KERNEL_INITRAMFS="$LIVE_ROOT/boot/initrd.img-$LIVE_DEBIAN_KERNEL_RELEASE"
if [[ ! -s "$LIVE_DEBIAN_KERNEL_INITRAMFS" ]]; then
    echo "ERRO: o initramfs do kernel Debian $LIVE_DEBIAN_KERNEL_RELEASE não foi preservado." >&2
    exit 1
fi

# Calamares generates GRUB from the installed target. Keep Debian's
# officially signed kernel as the default for Secure Boot compatibility.
LIVE_GRUB_DEFAULT="$LIVE_ROOT/etc/default/grub"
if [[ -L "$LIVE_GRUB_DEFAULT" || (-e "$LIVE_GRUB_DEFAULT" && ! -f "$LIVE_GRUB_DEFAULT") ]]; then
    echo "ERRO: /etc/default/grub existe, mas não é um arquivo regular no snapshot live." >&2
    exit 1
fi
if [[ ! -e "$LIVE_GRUB_DEFAULT" ]]; then
    install -D -m 0644 /dev/null "$LIVE_GRUB_DEFAULT"
fi
if [[ ! -f "$LIVE_GRUB_DEFAULT" || -L "$LIVE_GRUB_DEFAULT" ]]; then
    echo "ERRO: não foi possível preparar um arquivo regular /etc/default/grub no snapshot live." >&2
    exit 1
fi
sed -i '/^[[:space:]]*GRUB_TOP_LEVEL=/d' "$LIVE_GRUB_DEFAULT"
printf '\n# Keep the official Debian kernel as the default boot entry.\nGRUB_TOP_LEVEL="/boot/vmlinuz-%s"\n' \
    "$LIVE_DEBIAN_KERNEL_RELEASE" >>"$LIVE_GRUB_DEFAULT"
if ! grep -Fqx "GRUB_TOP_LEVEL=\"/boot/vmlinuz-$LIVE_DEBIAN_KERNEL_RELEASE\"" "$LIVE_GRUB_DEFAULT"; then
    echo "ERRO: GRUB não foi configurado para iniciar pelo kernel Debian assinado após a instalação." >&2
    exit 1
fi
echo "Primeiro boot instalado preparado para o kernel Debian assinado: $LIVE_DEBIAN_KERNEL_RELEASE."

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

echo "Instalando verificador de prontidão XFCE (inativo em hardware físico)..."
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

echo "Habilitando AppArmor padrão do Debian no sistema instalado..."
APPARMOR_STATUS="$(chroot "$LIVE_ROOT" /usr/bin/dpkg-query -W -f='${Status}' apparmor 2>/dev/null || true)"
if [[ "$APPARMOR_STATUS" != "install ok installed" ]]; then
    echo "ERRO: o pacote Debian apparmor não está instalado no snapshot final." >&2
    exit 1
fi
LIVE_APPARMOR_UNIT=""
for apparmor_unit_candidate in \
    "$LIVE_ROOT/usr/lib/systemd/system/apparmor.service" \
    "$LIVE_ROOT/lib/systemd/system/apparmor.service"; do
    if [[ -s "$apparmor_unit_candidate" ]]; then
        LIVE_APPARMOR_UNIT="$apparmor_unit_candidate"
        break
    fi
done
if [[ -z "$LIVE_APPARMOR_UNIT" ]] ||
    ! grep -Fq 'ConditionSecurity=apparmor' "$LIVE_APPARMOR_UNIT" ||
    ! grep -Fq 'ConditionPathExists=!/rofs/etc/apparmor.d' "$LIVE_APPARMOR_UNIT" ||
    ! grep -Fq 'ConditionPathExists=!/run/live/overlay/work' "$LIVE_APPARMOR_UNIT" ||
    ! grep -Fq 'WantedBy=sysinit.target' "$LIVE_APPARMOR_UNIT"; then
    echo "ERRO: unidade AppArmor do Debian ausente ou sem as condições oficiais de segurança/Live." >&2
    exit 1
fi
# Debian skips the overlay-based Live session; Calamares extracts this enabled
# sysinit link into the installed target, where the Live-only conditions are absent.
chroot "$LIVE_ROOT" /usr/bin/systemctl --root=/ enable apparmor.service
APPARMOR_LINK_TARGET="$(readlink -- "$LIVE_APPARMOR_WANTS" 2>/dev/null || true)"
case "$APPARMOR_LINK_TARGET" in
    /usr/lib/systemd/system/apparmor.service | /lib/systemd/system/apparmor.service) ;;
    *)
        echo "ERRO: AppArmor não ficou habilitado em sysinit.target: ${APPARMOR_LINK_TARGET:-link ausente}." >&2
        exit 1
        ;;
esac
if [[ ! -L "$LIVE_APPARMOR_WANTS" ]] ||
    ! chroot "$LIVE_ROOT" /usr/bin/systemctl --root=/ is-enabled apparmor.service >/dev/null; then
    echo "ERRO: apparmor.service não ficou habilitado no snapshot destinado ao sistema instalado." >&2
    exit 1
fi
echo "AppArmor Debian confirmado: serviço habilitado para o sistema instalado e protegido contra execução na sessão Live."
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

    CALAMARES_BOOTLOADER_HELPER="/usr/share/calamares/helpers/calamares-bootloader-config"
    CALAMARES_BOOTLOADER_DISTRIBUTION="${CALAMARES_BOOTLOADER_HELPER}.debian"
    echo "Preparando a cadeia UEFI assinada Debian durante a instalação pelo Calamares..."
    if [[ ! -x "$LIVE_ROOT$CALAMARES_BOOTLOADER_HELPER" ]] ||
        [[ -e "$LIVE_ROOT$CALAMARES_BOOTLOADER_DISTRIBUTION" ]]; then
        echo "ERRO: helper Debian de bootloader ausente ou já possui uma diversion inesperada." >&2
        exit 1
    fi
    chroot "$LIVE_ROOT" /usr/bin/dpkg-divert --local --add --rename \
        --divert "$CALAMARES_BOOTLOADER_DISTRIBUTION" "$CALAMARES_BOOTLOADER_HELPER"
    install -D -m 0755 "$ROOT/build/installer/calamares-bootloader-config" \
        "$LIVE_ROOT$CALAMARES_BOOTLOADER_HELPER"
    if [[ ! -x "$LIVE_ROOT$CALAMARES_BOOTLOADER_HELPER" ]] ||
        [[ ! -s "$LIVE_ROOT$CALAMARES_BOOTLOADER_DISTRIBUTION" ]] ||
        ! chroot "$LIVE_ROOT" /usr/bin/dpkg-divert --list "$CALAMARES_BOOTLOADER_HELPER" |
        grep -Fq "$CALAMARES_BOOTLOADER_DISTRIBUTION"; then
        echo "ERRO: o override do helper de bootloader do Calamares não foi validado." >&2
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

# The Debian amd64 kernel metapackage is the sole kernel provider.
# Keep the live GRUB default bound to the exact signed Debian image and initramfs.
echo "Configurando GRUB para usar somente o kernel oficial Debian amd64..."
lb config noauto --ignore-system-defaults \
    --bootloaders "grub-pc grub-efi" \
    --uefi-secure-boot enable \
    --linux-packages linux-image \
    --linux-flavours amd64
if ! grep -Fqx 'LB_LINUX_FLAVOURS_WITH_ARCH="amd64"' config/chroot; then
    echo "ERRO: o GRUB não foi configurado para usar o kernel Debian amd64." >&2
    grep -F 'LB_LINUX_FLAVOURS_WITH_ARCH=' config/chroot >&2 || true
    exit 1
fi
echo "A sessão Live usará exclusivamente o kernel Debian assinado."

echo "Gerando a imagem a partir do snapshot já conferido..."
lb binary

echo "Imagem gerada. A inspeção do conteúdo final da ISO permanece uma etapa manual."

BUILD_DEBIAN_KERNEL_RELEASE="$LIVE_DEBIAN_KERNEL_RELEASE"
echo "Conferindo a entrada padrão do GRUB para o kernel Debian assinado..."
GRUB_CONFIG_DIR="$WORK/binary/boot/grub"
GRUB_DEFAULT_ENTRY_FILE=""
if [[ -d "$GRUB_CONFIG_DIR" ]]; then
    GRUB_DEFAULT_ENTRY_FILE="$(grep -lF 'menuentry "Live system (amd64)"' "$GRUB_CONFIG_DIR"/*.cfg 2>/dev/null | head -n 1 || true)"
fi
if [[ -z "$GRUB_DEFAULT_ENTRY_FILE" ||
    ! -s "$WORK/binary/live/vmlinuz-$BUILD_DEBIAN_KERNEL_RELEASE" ||
    ! -s "$WORK/binary/live/initrd.img-$BUILD_DEBIAN_KERNEL_RELEASE" ]]; then
    echo "ERRO: a mídia não contém o kernel Debian/initramfs ou a entrada GRUB esperada." >&2
    find "$WORK/binary/boot/grub" "$WORK/binary/live" -maxdepth 2 -type f -print 2>/dev/null | sort | tail -n 100 >&2 || true
    exit 1
fi
GRUB_DEFAULT_ENTRY_TITLE='menuentry "Live system (amd64)"'
GRUB_DEFAULT_ENTRY="$(awk -v title="$GRUB_DEFAULT_ENTRY_TITLE" 'index($0, title) { in_entry=1 } in_entry { print } in_entry && /^[[:space:]]*}/ { exit }' "$GRUB_DEFAULT_ENTRY_FILE")"
if ! brasil_grub_entry_references_path "$GRUB_DEFAULT_ENTRY" linux "/live/vmlinuz-$BUILD_DEBIAN_KERNEL_RELEASE" ||
    ! brasil_grub_entry_references_path "$GRUB_DEFAULT_ENTRY" initrd "/live/initrd.img-$BUILD_DEBIAN_KERNEL_RELEASE"; then
    echo "ERRO: a entrada padrão do GRUB não aponta para o kernel Debian assinado $BUILD_DEBIAN_KERNEL_RELEASE." >&2
    printf '%s\n' "$GRUB_DEFAULT_ENTRY" >&2
    exit 1
fi
echo "Entrada Live padrão confirmada: kernel Debian /live/vmlinuz-$BUILD_DEBIAN_KERNEL_RELEASE."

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
 "$LIVE_APPARMOR_UNIT" ||
    ! grep -Eq '^[[:space:]]*ConditionPathExists=!/rofs/etc/apparmor.d[[:space:]]*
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

    CALAMARES_BOOTLOADER_HELPER="/usr/share/calamares/helpers/calamares-bootloader-config"
    CALAMARES_BOOTLOADER_DISTRIBUTION="${CALAMARES_BOOTLOADER_HELPER}.debian"
    echo "Preparando a cadeia UEFI assinada Debian durante a instalação pelo Calamares..."
    if [[ ! -x "$LIVE_ROOT$CALAMARES_BOOTLOADER_HELPER" ]] ||
        [[ -e "$LIVE_ROOT$CALAMARES_BOOTLOADER_DISTRIBUTION" ]]; then
        echo "ERRO: helper Debian de bootloader ausente ou já possui uma diversion inesperada." >&2
        exit 1
    fi
    chroot "$LIVE_ROOT" /usr/bin/dpkg-divert --local --add --rename \
        --divert "$CALAMARES_BOOTLOADER_DISTRIBUTION" "$CALAMARES_BOOTLOADER_HELPER"
    install -D -m 0755 "$ROOT/build/installer/calamares-bootloader-config" \
        "$LIVE_ROOT$CALAMARES_BOOTLOADER_HELPER"
    if [[ ! -x "$LIVE_ROOT$CALAMARES_BOOTLOADER_HELPER" ]] ||
        [[ ! -s "$LIVE_ROOT$CALAMARES_BOOTLOADER_DISTRIBUTION" ]] ||
        ! chroot "$LIVE_ROOT" /usr/bin/dpkg-divert --list "$CALAMARES_BOOTLOADER_HELPER" |
        grep -Fq "$CALAMARES_BOOTLOADER_DISTRIBUTION"; then
        echo "ERRO: o override do helper de bootloader do Calamares não foi validado." >&2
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

# The Debian amd64 kernel metapackage is the sole kernel provider.
# Keep the live GRUB default bound to the exact signed Debian image and initramfs.
echo "Configurando GRUB para usar somente o kernel oficial Debian amd64..."
lb config noauto --ignore-system-defaults \
    --bootloaders "grub-pc grub-efi" \
    --uefi-secure-boot enable \
    --linux-packages linux-image \
    --linux-flavours amd64
if ! grep -Fqx 'LB_LINUX_FLAVOURS_WITH_ARCH="amd64"' config/chroot; then
    echo "ERRO: o GRUB não foi configurado para usar o kernel Debian amd64." >&2
    grep -F 'LB_LINUX_FLAVOURS_WITH_ARCH=' config/chroot >&2 || true
    exit 1
fi
echo "A sessão Live usará exclusivamente o kernel Debian assinado."

echo "Gerando a imagem a partir do snapshot já conferido..."
lb binary

echo "Imagem gerada. A inspeção do conteúdo final da ISO permanece uma etapa manual."

BUILD_DEBIAN_KERNEL_RELEASE="$LIVE_DEBIAN_KERNEL_RELEASE"
echo "Conferindo a entrada padrão do GRUB para o kernel Debian assinado..."
GRUB_CONFIG_DIR="$WORK/binary/boot/grub"
GRUB_DEFAULT_ENTRY_FILE=""
if [[ -d "$GRUB_CONFIG_DIR" ]]; then
    GRUB_DEFAULT_ENTRY_FILE="$(grep -lF 'menuentry "Live system (amd64)"' "$GRUB_CONFIG_DIR"/*.cfg 2>/dev/null | head -n 1 || true)"
fi
if [[ -z "$GRUB_DEFAULT_ENTRY_FILE" ||
    ! -s "$WORK/binary/live/vmlinuz-$BUILD_DEBIAN_KERNEL_RELEASE" ||
    ! -s "$WORK/binary/live/initrd.img-$BUILD_DEBIAN_KERNEL_RELEASE" ]]; then
    echo "ERRO: a mídia não contém o kernel Debian/initramfs ou a entrada GRUB esperada." >&2
    find "$WORK/binary/boot/grub" "$WORK/binary/live" -maxdepth 2 -type f -print 2>/dev/null | sort | tail -n 100 >&2 || true
    exit 1
fi
GRUB_DEFAULT_ENTRY_TITLE='menuentry "Live system (amd64)"'
GRUB_DEFAULT_ENTRY="$(awk -v title="$GRUB_DEFAULT_ENTRY_TITLE" 'index($0, title) { in_entry=1 } in_entry { print } in_entry && /^[[:space:]]*}/ { exit }' "$GRUB_DEFAULT_ENTRY_FILE")"
if ! brasil_grub_entry_references_path "$GRUB_DEFAULT_ENTRY" linux "/live/vmlinuz-$BUILD_DEBIAN_KERNEL_RELEASE" ||
    ! brasil_grub_entry_references_path "$GRUB_DEFAULT_ENTRY" initrd "/live/initrd.img-$BUILD_DEBIAN_KERNEL_RELEASE"; then
    echo "ERRO: a entrada padrão do GRUB não aponta para o kernel Debian assinado $BUILD_DEBIAN_KERNEL_RELEASE." >&2
    printf '%s\n' "$GRUB_DEFAULT_ENTRY" >&2
    exit 1
fi
echo "Entrada Live padrão confirmada: kernel Debian /live/vmlinuz-$BUILD_DEBIAN_KERNEL_RELEASE."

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
 "$LIVE_APPARMOR_UNIT" ||
    ! grep -Eq '^[[:space:]]*ConditionPathExists=!/run/live/overlay/work[[:space:]]*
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

    CALAMARES_BOOTLOADER_HELPER="/usr/share/calamares/helpers/calamares-bootloader-config"
    CALAMARES_BOOTLOADER_DISTRIBUTION="${CALAMARES_BOOTLOADER_HELPER}.debian"
    echo "Preparando a cadeia UEFI assinada Debian durante a instalação pelo Calamares..."
    if [[ ! -x "$LIVE_ROOT$CALAMARES_BOOTLOADER_HELPER" ]] ||
        [[ -e "$LIVE_ROOT$CALAMARES_BOOTLOADER_DISTRIBUTION" ]]; then
        echo "ERRO: helper Debian de bootloader ausente ou já possui uma diversion inesperada." >&2
        exit 1
    fi
    chroot "$LIVE_ROOT" /usr/bin/dpkg-divert --local --add --rename \
        --divert "$CALAMARES_BOOTLOADER_DISTRIBUTION" "$CALAMARES_BOOTLOADER_HELPER"
    install -D -m 0755 "$ROOT/build/installer/calamares-bootloader-config" \
        "$LIVE_ROOT$CALAMARES_BOOTLOADER_HELPER"
    if [[ ! -x "$LIVE_ROOT$CALAMARES_BOOTLOADER_HELPER" ]] ||
        [[ ! -s "$LIVE_ROOT$CALAMARES_BOOTLOADER_DISTRIBUTION" ]] ||
        ! chroot "$LIVE_ROOT" /usr/bin/dpkg-divert --list "$CALAMARES_BOOTLOADER_HELPER" |
        grep -Fq "$CALAMARES_BOOTLOADER_DISTRIBUTION"; then
        echo "ERRO: o override do helper de bootloader do Calamares não foi validado." >&2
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

# The Debian amd64 kernel metapackage is the sole kernel provider.
# Keep the live GRUB default bound to the exact signed Debian image and initramfs.
echo "Configurando GRUB para usar somente o kernel oficial Debian amd64..."
lb config noauto --ignore-system-defaults \
    --bootloaders "grub-pc grub-efi" \
    --uefi-secure-boot enable \
    --linux-packages linux-image \
    --linux-flavours amd64
if ! grep -Fqx 'LB_LINUX_FLAVOURS_WITH_ARCH="amd64"' config/chroot; then
    echo "ERRO: o GRUB não foi configurado para usar o kernel Debian amd64." >&2
    grep -F 'LB_LINUX_FLAVOURS_WITH_ARCH=' config/chroot >&2 || true
    exit 1
fi
echo "A sessão Live usará exclusivamente o kernel Debian assinado."

echo "Gerando a imagem a partir do snapshot já conferido..."
lb binary

echo "Imagem gerada. A inspeção do conteúdo final da ISO permanece uma etapa manual."

BUILD_DEBIAN_KERNEL_RELEASE="$LIVE_DEBIAN_KERNEL_RELEASE"
echo "Conferindo a entrada padrão do GRUB para o kernel Debian assinado..."
GRUB_CONFIG_DIR="$WORK/binary/boot/grub"
GRUB_DEFAULT_ENTRY_FILE=""
if [[ -d "$GRUB_CONFIG_DIR" ]]; then
    GRUB_DEFAULT_ENTRY_FILE="$(grep -lF 'menuentry "Live system (amd64)"' "$GRUB_CONFIG_DIR"/*.cfg 2>/dev/null | head -n 1 || true)"
fi
if [[ -z "$GRUB_DEFAULT_ENTRY_FILE" ||
    ! -s "$WORK/binary/live/vmlinuz-$BUILD_DEBIAN_KERNEL_RELEASE" ||
    ! -s "$WORK/binary/live/initrd.img-$BUILD_DEBIAN_KERNEL_RELEASE" ]]; then
    echo "ERRO: a mídia não contém o kernel Debian/initramfs ou a entrada GRUB esperada." >&2
    find "$WORK/binary/boot/grub" "$WORK/binary/live" -maxdepth 2 -type f -print 2>/dev/null | sort | tail -n 100 >&2 || true
    exit 1
fi
GRUB_DEFAULT_ENTRY_TITLE='menuentry "Live system (amd64)"'
GRUB_DEFAULT_ENTRY="$(awk -v title="$GRUB_DEFAULT_ENTRY_TITLE" 'index($0, title) { in_entry=1 } in_entry { print } in_entry && /^[[:space:]]*}/ { exit }' "$GRUB_DEFAULT_ENTRY_FILE")"
if ! brasil_grub_entry_references_path "$GRUB_DEFAULT_ENTRY" linux "/live/vmlinuz-$BUILD_DEBIAN_KERNEL_RELEASE" ||
    ! brasil_grub_entry_references_path "$GRUB_DEFAULT_ENTRY" initrd "/live/initrd.img-$BUILD_DEBIAN_KERNEL_RELEASE"; then
    echo "ERRO: a entrada padrão do GRUB não aponta para o kernel Debian assinado $BUILD_DEBIAN_KERNEL_RELEASE." >&2
    printf '%s\n' "$GRUB_DEFAULT_ENTRY" >&2
    exit 1
fi
echo "Entrada Live padrão confirmada: kernel Debian /live/vmlinuz-$BUILD_DEBIAN_KERNEL_RELEASE."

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
 "$LIVE_APPARMOR_UNIT" ||
    ! grep -Eq '^[[:space:]]*WantedBy=sysinit.target[[:space:]]*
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

    CALAMARES_BOOTLOADER_HELPER="/usr/share/calamares/helpers/calamares-bootloader-config"
    CALAMARES_BOOTLOADER_DISTRIBUTION="${CALAMARES_BOOTLOADER_HELPER}.debian"
    echo "Preparando a cadeia UEFI assinada Debian durante a instalação pelo Calamares..."
    if [[ ! -x "$LIVE_ROOT$CALAMARES_BOOTLOADER_HELPER" ]] ||
        [[ -e "$LIVE_ROOT$CALAMARES_BOOTLOADER_DISTRIBUTION" ]]; then
        echo "ERRO: helper Debian de bootloader ausente ou já possui uma diversion inesperada." >&2
        exit 1
    fi
    chroot "$LIVE_ROOT" /usr/bin/dpkg-divert --local --add --rename \
        --divert "$CALAMARES_BOOTLOADER_DISTRIBUTION" "$CALAMARES_BOOTLOADER_HELPER"
    install -D -m 0755 "$ROOT/build/installer/calamares-bootloader-config" \
        "$LIVE_ROOT$CALAMARES_BOOTLOADER_HELPER"
    if [[ ! -x "$LIVE_ROOT$CALAMARES_BOOTLOADER_HELPER" ]] ||
        [[ ! -s "$LIVE_ROOT$CALAMARES_BOOTLOADER_DISTRIBUTION" ]] ||
        ! chroot "$LIVE_ROOT" /usr/bin/dpkg-divert --list "$CALAMARES_BOOTLOADER_HELPER" |
        grep -Fq "$CALAMARES_BOOTLOADER_DISTRIBUTION"; then
        echo "ERRO: o override do helper de bootloader do Calamares não foi validado." >&2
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

# The Debian amd64 kernel metapackage is the sole kernel provider.
# Keep the live GRUB default bound to the exact signed Debian image and initramfs.
echo "Configurando GRUB para usar somente o kernel oficial Debian amd64..."
lb config noauto --ignore-system-defaults \
    --bootloaders "grub-pc grub-efi" \
    --uefi-secure-boot enable \
    --linux-packages linux-image \
    --linux-flavours amd64
if ! grep -Fqx 'LB_LINUX_FLAVOURS_WITH_ARCH="amd64"' config/chroot; then
    echo "ERRO: o GRUB não foi configurado para usar o kernel Debian amd64." >&2
    grep -F 'LB_LINUX_FLAVOURS_WITH_ARCH=' config/chroot >&2 || true
    exit 1
fi
echo "A sessão Live usará exclusivamente o kernel Debian assinado."

echo "Gerando a imagem a partir do snapshot já conferido..."
lb binary

echo "Imagem gerada. A inspeção do conteúdo final da ISO permanece uma etapa manual."

BUILD_DEBIAN_KERNEL_RELEASE="$LIVE_DEBIAN_KERNEL_RELEASE"
echo "Conferindo a entrada padrão do GRUB para o kernel Debian assinado..."
GRUB_CONFIG_DIR="$WORK/binary/boot/grub"
GRUB_DEFAULT_ENTRY_FILE=""
if [[ -d "$GRUB_CONFIG_DIR" ]]; then
    GRUB_DEFAULT_ENTRY_FILE="$(grep -lF 'menuentry "Live system (amd64)"' "$GRUB_CONFIG_DIR"/*.cfg 2>/dev/null | head -n 1 || true)"
fi
if [[ -z "$GRUB_DEFAULT_ENTRY_FILE" ||
    ! -s "$WORK/binary/live/vmlinuz-$BUILD_DEBIAN_KERNEL_RELEASE" ||
    ! -s "$WORK/binary/live/initrd.img-$BUILD_DEBIAN_KERNEL_RELEASE" ]]; then
    echo "ERRO: a mídia não contém o kernel Debian/initramfs ou a entrada GRUB esperada." >&2
    find "$WORK/binary/boot/grub" "$WORK/binary/live" -maxdepth 2 -type f -print 2>/dev/null | sort | tail -n 100 >&2 || true
    exit 1
fi
GRUB_DEFAULT_ENTRY_TITLE='menuentry "Live system (amd64)"'
GRUB_DEFAULT_ENTRY="$(awk -v title="$GRUB_DEFAULT_ENTRY_TITLE" 'index($0, title) { in_entry=1 } in_entry { print } in_entry && /^[[:space:]]*}/ { exit }' "$GRUB_DEFAULT_ENTRY_FILE")"
if ! brasil_grub_entry_references_path "$GRUB_DEFAULT_ENTRY" linux "/live/vmlinuz-$BUILD_DEBIAN_KERNEL_RELEASE" ||
    ! brasil_grub_entry_references_path "$GRUB_DEFAULT_ENTRY" initrd "/live/initrd.img-$BUILD_DEBIAN_KERNEL_RELEASE"; then
    echo "ERRO: a entrada padrão do GRUB não aponta para o kernel Debian assinado $BUILD_DEBIAN_KERNEL_RELEASE." >&2
    printf '%s\n' "$GRUB_DEFAULT_ENTRY" >&2
    exit 1
fi
echo "Entrada Live padrão confirmada: kernel Debian /live/vmlinuz-$BUILD_DEBIAN_KERNEL_RELEASE."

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
 "$LIVE_APPARMOR_UNIT"; then
    echo "ERRO: unidade AppArmor do Debian ausente ou sem as condições oficiais de segurança/Live." >&2
    exit 1
fi
# Debian's unit deliberately skips the overlay-based Live session; the
# enabled sysinit link is carried into the installed target extracted by Calamares.
chroot "$LIVE_ROOT" /usr/bin/systemctl --root=/ enable apparmor.service
APPARMOR_LINK_TARGET="$(readlink -- "$LIVE_APPARMOR_WANTS" 2>/dev/null || true)"
case "$APPARMOR_LINK_TARGET" in
    /usr/lib/systemd/system/apparmor.service | /lib/systemd/system/apparmor.service) ;;
    *)
        echo "ERRO: AppArmor não ficou habilitado em sysinit.target: ${APPARMOR_LINK_TARGET:-link ausente}." >&2
        exit 1
        ;;
esac
if [[ ! -L "$LIVE_APPARMOR_WANTS" ]] ||
    ! chroot "$LIVE_ROOT" /usr/bin/systemctl --root=/ is-enabled apparmor.service >/dev/null; then
    echo "ERRO: apparmor.service não ficou habilitado no snapshot destinado ao sistema instalado." >&2
    exit 1
fi
echo "AppArmor Debian confirmado: serviço habilitado para o sistema instalado e protegido contra execução na sessão Live."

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

    CALAMARES_BOOTLOADER_HELPER="/usr/share/calamares/helpers/calamares-bootloader-config"
    CALAMARES_BOOTLOADER_DISTRIBUTION="${CALAMARES_BOOTLOADER_HELPER}.debian"
    echo "Preparando a cadeia UEFI assinada Debian durante a instalação pelo Calamares..."
    if [[ ! -x "$LIVE_ROOT$CALAMARES_BOOTLOADER_HELPER" ]] ||
        [[ -e "$LIVE_ROOT$CALAMARES_BOOTLOADER_DISTRIBUTION" ]]; then
        echo "ERRO: helper Debian de bootloader ausente ou já possui uma diversion inesperada." >&2
        exit 1
    fi
    chroot "$LIVE_ROOT" /usr/bin/dpkg-divert --local --add --rename \
        --divert "$CALAMARES_BOOTLOADER_DISTRIBUTION" "$CALAMARES_BOOTLOADER_HELPER"
    install -D -m 0755 "$ROOT/build/installer/calamares-bootloader-config" \
        "$LIVE_ROOT$CALAMARES_BOOTLOADER_HELPER"
    if [[ ! -x "$LIVE_ROOT$CALAMARES_BOOTLOADER_HELPER" ]] ||
        [[ ! -s "$LIVE_ROOT$CALAMARES_BOOTLOADER_DISTRIBUTION" ]] ||
        ! chroot "$LIVE_ROOT" /usr/bin/dpkg-divert --list "$CALAMARES_BOOTLOADER_HELPER" |
        grep -Fq "$CALAMARES_BOOTLOADER_DISTRIBUTION"; then
        echo "ERRO: o override do helper de bootloader do Calamares não foi validado." >&2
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

# The Debian amd64 kernel metapackage is the sole kernel provider.
# Keep the live GRUB default bound to the exact signed Debian image and initramfs.
echo "Configurando GRUB para usar somente o kernel oficial Debian amd64..."
lb config noauto --ignore-system-defaults \
    --bootloaders "grub-pc grub-efi" \
    --uefi-secure-boot enable \
    --linux-packages linux-image \
    --linux-flavours amd64
if ! grep -Fqx 'LB_LINUX_FLAVOURS_WITH_ARCH="amd64"' config/chroot; then
    echo "ERRO: o GRUB não foi configurado para usar o kernel Debian amd64." >&2
    grep -F 'LB_LINUX_FLAVOURS_WITH_ARCH=' config/chroot >&2 || true
    exit 1
fi
echo "A sessão Live usará exclusivamente o kernel Debian assinado."

echo "Gerando a imagem a partir do snapshot já conferido..."
lb binary

echo "Imagem gerada. A inspeção do conteúdo final da ISO permanece uma etapa manual."

BUILD_DEBIAN_KERNEL_RELEASE="$LIVE_DEBIAN_KERNEL_RELEASE"
echo "Conferindo a entrada padrão do GRUB para o kernel Debian assinado..."
GRUB_CONFIG_DIR="$WORK/binary/boot/grub"
GRUB_DEFAULT_ENTRY_FILE=""
if [[ -d "$GRUB_CONFIG_DIR" ]]; then
    GRUB_DEFAULT_ENTRY_FILE="$(grep -lF 'menuentry "Live system (amd64)"' "$GRUB_CONFIG_DIR"/*.cfg 2>/dev/null | head -n 1 || true)"
fi
if [[ -z "$GRUB_DEFAULT_ENTRY_FILE" ||
    ! -s "$WORK/binary/live/vmlinuz-$BUILD_DEBIAN_KERNEL_RELEASE" ||
    ! -s "$WORK/binary/live/initrd.img-$BUILD_DEBIAN_KERNEL_RELEASE" ]]; then
    echo "ERRO: a mídia não contém o kernel Debian/initramfs ou a entrada GRUB esperada." >&2
    find "$WORK/binary/boot/grub" "$WORK/binary/live" -maxdepth 2 -type f -print 2>/dev/null | sort | tail -n 100 >&2 || true
    exit 1
fi
GRUB_DEFAULT_ENTRY_TITLE='menuentry "Live system (amd64)"'
GRUB_DEFAULT_ENTRY="$(awk -v title="$GRUB_DEFAULT_ENTRY_TITLE" 'index($0, title) { in_entry=1 } in_entry { print } in_entry && /^[[:space:]]*}/ { exit }' "$GRUB_DEFAULT_ENTRY_FILE")"
if ! brasil_grub_entry_references_path "$GRUB_DEFAULT_ENTRY" linux "/live/vmlinuz-$BUILD_DEBIAN_KERNEL_RELEASE" ||
    ! brasil_grub_entry_references_path "$GRUB_DEFAULT_ENTRY" initrd "/live/initrd.img-$BUILD_DEBIAN_KERNEL_RELEASE"; then
    echo "ERRO: a entrada padrão do GRUB não aponta para o kernel Debian assinado $BUILD_DEBIAN_KERNEL_RELEASE." >&2
    printf '%s\n' "$GRUB_DEFAULT_ENTRY" >&2
    exit 1
fi
echo "Entrada Live padrão confirmada: kernel Debian /live/vmlinuz-$BUILD_DEBIAN_KERNEL_RELEASE."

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
