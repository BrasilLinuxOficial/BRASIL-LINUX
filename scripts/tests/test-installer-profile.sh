#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$ROOT"

fail() {
    echo "ERRO: $*" >&2
    exit 1
}

base_manifests=(
    "build/packages/base-live.list.chroot"
    "build/packages/desktop.list.chroot"
    "build/packages/amd.list.chroot"
)
for manifest in "${base_manifests[@]}"; do
    if grep -Eq '^[[:space:]]*(calamares|calamares-settings-debian|x11-xserver-utils)[[:space:]]*$' "$manifest"; then
        fail "Dependência do instalador foi misturada ao manifesto base: $manifest"
    fi
done

installer_manifest="build/packages/installer-calamares.list.chroot"
for package in calamares calamares-settings-debian x11-xserver-utils squashfs-tools; do
    grep -Eq "^[[:space:]]*${package}[[:space:]]*$" "$installer_manifest" ||
        fail "Pacote obrigatório ausente do manifesto Calamares: $package"
done

desktop="build/packages/desktop.list.chroot"
for package in xfce4 xfce4-terminal lightdm lightdm-gtk-greeter thunar network-manager-gnome flatpak fwupd; do
    grep -Eq "^[[:space:]]*${package}[[:space:]]*$" "$desktop" ||
        fail "Pacote XFCE ausente da sessão Live: $package"
done
for package in task-kde-desktop task-brazilian-portuguese-kde-desktop plasma-workspace plasma-desktop sddm kdialog plasma-discover-backend-flatpak plasma-welcome brasil-t495-power-kde; do
    if grep -Eq "^[[:space:]]*${package}[[:space:]]*$" "$desktop"; then
        fail "A única sessão Live não pode instalar componente KDE: $package"
    fi
done

build_script="scripts/build-base-iso.sh"
for guard in 'INSTALLER_PROFILE="calamares"' 'brasil-t495-power-kde' 'BRASIL_LIVE_PACKAGE_FILES=()' 'if [[ "$package_name" == "brasil-t495-power-kde" ]]; then' 'XFCE' '99brasil-live-disable-apt-periodic' 'prepare-calamares-target.sh' 'cleanup-calamares-target.sh' 'configure-calamares-desktop-profiles.sh' 'configure-security-updates' 'BRASIL_PACKAGE_FILES' 'brasil-xfce-branding'; do
    grep -Fq "$guard" "$build_script" || fail "Build principal sem configuração XFCE obrigatória: $guard"
done
if grep -Eq 'plasma-welcome|plasma-discover|plasma-workspace|plasma-desktop|task-kde-desktop|sddm|kdialog' build/packages/desktop.list.chroot; then
    fail "O manifesto do Live não pode instalar pacotes KDE."
fi
if grep -Eq 'plasma-welcome|plasma-discover|plasma-workspace|plasma-desktop|task-kde-desktop|sddm|kdialog' build/packages/target-common.list; then
    fail "O sistema instalado não pode depender de componentes KDE."
fi
if grep -Fq 'XFCE_ROOTFS_VERSION_FILE="$BUILD_ROOT/var/lib/brasil-linux/xfce-rootfs-version"' "$build_script"; then
    fail "A ISO nova não deve fixar uma segunda imagem Xfce baixada pela rede."
fi

workflow=".github/workflows/iso-base.yml"
for guard in 'name: brasil-linux-calamares-amd64-experimental' 'path: build-output-calamares' 'workflow_run:' 'Publish BRASIL Linux APT repository' 'needs: route' 'boot_test uefi' 'BLACKSTAR_QEMU_XFCE_SESSION_READY'; do
    grep -Fq "$guard" "$workflow" || fail "Workflow principal sem requisito: $guard"
done
if grep -Fq 'BLACKSTAR_QEMU_PLASMA_SESSION_READY' "$workflow"; then
    fail "O smoke QEMU ainda exige marcador Plasma."
fi

secure_boot_helper="build/installer/calamares-bootloader-config"
secure_boot_config="build/installer/calamares-bootloader.conf"
[[ -s "$secure_boot_helper" && -s "$secure_boot_config" ]] || fail "Integração Secure Boot/Calamares ausente."
grep -Fq 'shim-signed grub-efi-amd64-signed' "$secure_boot_helper" ||
    fail "O helper Calamares não instala shim e GRUB EFI assinados."
grep -Fq 'efiBootloaderId: "debian"' "$secure_boot_config" ||
    fail "ID EFI deve permanecer Debian para compatibilidade do GRUB assinado."

launcher="build/includes.chroot/usr/share/applications/calamares-install-debian.desktop"
grep -Fq 'Name=Instalar BRASIL Linux' "$launcher" || fail "Nome do atalho de instalação incorreto."
grep -Fq 'Exec=calamares-install-debian' "$launcher" || fail "Comando do atalho incorreto."
grep -Fq 'Versão experimental: use um disco de teste sem dados importantes.' "$launcher" || fail "Aviso do instalador ausente."
grep -Fq 'calamares-install-debian.desktop' "$build_script" || fail "O atalho Calamares não está no Live."
for live_only_launcher in \
    'etc/skel/Desktop/calamares-install-debian.desktop' \
    'usr/share/applications/calamares-install-debian.desktop'; do
    grep -Fq -- "$live_only_launcher" build/installer/unpackfs-profiles.conf ||
        fail "O instalador deve ser excluído da instalação, mas permanecer no Live: $live_only_launcher"
done
grep -Fq 'etc/skel/Desktop/calamares-install-debian.desktop' "$build_script" ||
    fail "O atalho precisa continuar no desktop Live da ISO."

for package in linux-image-amd64 unattended-upgrades powermgmt-base brasil-release brasil-security-updates brasil-wallpaper brasil-t495-power brasil-bluez-obex-policy brasil-linux-archive-keyring mokutil bluez bluez-obexd flatpak pipewire-audio; do
    grep -Fqx "$package" build/packages/target-common.list ||
        fail "Pacote compartilhado ausente do destino XFCE: $package"
done
for package in task-kde-desktop task-brazilian-portuguese-kde-desktop plasma-workspace plasma-desktop sddm kdialog plasma-discover-backend-flatpak brasil-t495-power-kde; do
    if grep -Eq "^[[:space:]]*${package}[[:space:]]*$" build/packages/target-common.list; then
        fail "O sistema instalado não pode depender do KDE: $package"
    fi
done
for package in 'brasil-xfce-branding' 'xfce4' 'python3-gi' 'gir1.2-gtk-3.0'; do
    grep -Fq "$package" build/brasil-xfce-branding/control || fail "Branding XFCE incompleto: $package"
done

for guard in 'mountpoint -q "$TARGET_ROOT"' 'casper/install-sources.yaml' 'minimal.squashfs' 'minimal.standard.squashfs' 'fsimage-layered' 'selected-base.squashfs' 'selected-desktop.squashfs'; do
    grep -Fq "$guard" scripts/prepare-calamares-target.sh || fail "Preparação Casper local/offline incompleta: $guard"
done
for guard in 'selected-base.squashfs' 'selected-desktop.squashfs' 'minimal.standard.live.squashfs'; do
    grep -Fq "$guard" build/installer/unpackfs-profiles.conf || fail "Configuração unpackfs não documenta a cadeia Casper: $guard"
done
if grep -Fq 'selected-rootfs.squashfs' build/installer/unpackfs-profiles.conf; then
    fail "A configuração unpackfs ainda usa a imagem única incompatível."
fi
for guard in 'selected-base.squashfs' 'selected-desktop.squashfs' 'minimal.standard.squashfs'; do
    grep -Fq "$guard" scripts/cleanup-calamares-target.sh || fail "Limpeza das camadas Casper incompleta: $guard"
done
bash -n scripts/prepare-calamares-target.sh
bash -n scripts/cleanup-calamares-target.sh
if grep -Eiq 'apt-get|apt-cache|curl|debootstrap|rsync|unsquashfs|brasil-xfce-rootfs' scripts/prepare-calamares-target.sh; then
    fail "Calamares não pode baixar, compilar ou instalar pacotes em massa no computador do usuário."
fi
for guard in 'update_db: false' 'skip_if_no_internet: false' 'try_remove:'; do
    grep -Fq "$guard" scripts/configure-calamares-desktop-profiles.sh || fail "Calamares não garante instalação offline: $guard"
done
grep -Fq 'shellprocess@cleanup-target' scripts/configure-calamares-desktop-profiles.sh ||
    fail "Calamares deve remover o link temporário depois de unpackfs."
grep -Fq 'shellprocess@configure-security-updates' scripts/configure-calamares-desktop-profiles.sh ||
    fail "Calamares deve configurar atualizações de segurança somente depois de unpackfs."
grep -Fq 'OnlyShowIn=XFCE;' build/brasil-bluez-obex-policy/brasil-bluez-obex-policy.desktop ||
    fail "Política OBEX deve ser executada exclusivamente na sessão XFCE."

echo "BRASIL Linux: única sessão XFCE, instalação local/offline pelo Calamares, Secure Boot preservado: aprovado estruturalmente."
