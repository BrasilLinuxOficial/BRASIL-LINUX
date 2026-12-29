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
for package in calamares calamares-settings-debian x11-xserver-utils; do
    if ! grep -Eq "^[[:space:]]*${package}[[:space:]]*$" "$installer_manifest"; then
        fail "Pacote obrigatório ausente da única ISO principal: $package"
    fi
done

build_script="scripts/build-base-iso.sh"
for build_guard in \
    'INSTALLER_PROFILE="calamares"' \
    'WORK="$ROOT/.build-calamares-work"' \
    'OUT="$ROOT/build-output-calamares"' \
    'ISO_NAME="brasil-linux-calamares-amd64-experimental.iso"' \
    'cp "$ROOT/build/packages/installer-calamares.list.chroot" config/package-lists/blackstar-installer.list.chroot' \
    'calamares-install-debian.desktop' \
    'installer_profile=calamares' \
    'qemu_diagnostic=false' \
    'scripts/prepare-calamares-target.sh' \
    'scripts/cleanup-calamares-target.sh' \
    'scripts/configure-calamares-desktop-profiles.sh' \
    'build/packages/target-common.list' \
    'XFCE_ROOTFS_VERSION_FILE="$BUILD_ROOT/var/lib/brasil-linux/xfce-rootfs-version"'; do
    grep -Fq "$build_guard" "$build_script" || fail "Build principal sem configuração obrigatória: $build_guard"
done
for removed_option in BLACKSTAR_INSTALLER_PROFILE BLACKSTAR_QEMU_DIAGNOSTIC QEMU_DIAGNOSTIC configure-qemu-diagnostic-bootloader; do
    if grep -Fq "$removed_option" "$build_script"; then
        fail "O build ainda permite/contém variantes separadas: $removed_option"
    fi
done

workflow=".github/workflows/iso-base.yml"
for workflow_guard in \
    'name: brasil-linux-calamares-amd64-experimental' \
    'path: build-output-calamares' \
    'reuse_iso_run_id:' \
    'workflow_run:' \
    'Publish upstream Linux 6.18 LTS APT repository' \
    'needs: route' \
    'needs.route.outputs.should_build' \
    'github.event.workflow_run.head_sha || github.sha' \
    'SOURCE_SHA="$(git rev-parse HEAD)"' \
    'PUBLISH_CONCLUSION' \
    'PUBLISH_EVENT' \
    'github.event.before' \
    'github.api_url' \
    'repos/$GITHUB_REPOSITORY/compare/' \
    '.files[]?.filename' \
    'Push payloads omit per-commit file lists' \
    'scripts/build-upstream-kernel-deb.sh' \
    'build/brasil-kernel-mok/*' \
    'installer_profile=calamares' \
    'qemu_diagnostic=false' \
    'boot_test uefi'; do
    grep -Fq "$workflow_guard" "$workflow" || fail "Workflow principal incompleto: $workflow_guard"
done
if [[ "$(grep -Fc 'ref: main' "$workflow")" -ne 2 ]]; then
    fail "A build e o smoke QEMU devem fazer checkout da branch confiável main."
fi
if grep -Fq 'ref: ${{ github.event.workflow_run.head_sha || github.sha }}' "$workflow"; then
    fail "O SHA recebido pelo evento workflow_run não pode ser usado diretamente como ref do checkout."
fi
if [[ "$(grep -Fc 'EXPECTED_SOURCE_SHA: ${{ github.event.workflow_run.head_sha || github.sha }}' "$workflow")" -ne 2 ]]; then
    fail "Os dois jobs devem comparar a revisão main com o SHA que publicou a ISO."
fi
if [[ "$(grep -Fc 'actual_source_sha="$(git rev-parse HEAD)"' "$workflow")" -ne 2 ]]; then
    fail "Os dois jobs devem verificar a revisão realmente baixada."
fi

for removed_input in 'installer_profile:' 'qemu_diagnostic:' 'BLACKSTAR_INSTALLER_PROFILE' 'BLACKSTAR_QEMU_DIAGNOSTIC' 'build-output-qemu-diagnostic' 'calamares-qemu-diagnostic-amd64' 'boot_test bios' 'boot_test uefi-secure'; do
    if grep -Fq "$removed_input" "$workflow"; then
        fail "Workflow ainda possui variante ou build paralela: $removed_input"
    fi
done

secure_boot_helper="build/installer/calamares-bootloader-config"
secure_boot_config="build/installer/calamares-bootloader.conf"
grep -Fq 'for protected_calamares_package in linux-brasil-6.18 brasil-linux-kernel-mok linux-image-amd64; do' "$build_script" ||
    fail "A ISO deve proteger kernel BRASIL, certificado MOK e fallback Debian contra a limpeza do Calamares."
[[ -s "$secure_boot_helper" ]] || fail "Helper assinado do bootloader Calamares ausente."
[[ -s "$secure_boot_config" ]] || fail "Configuração UEFI Debian do Calamares ausente."
grep -Fq 'shim-signed grub-efi-amd64-signed' "$secure_boot_helper" ||
    fail "O helper Calamares não instala shim e GRUB EFI assinados."
grep -Fq 'efiBootloaderId: "debian"' "$secure_boot_config" ||
    fail "O ID EFI deve permanecer Debian para a compatibilidade do GRUB assinado."
for grub_snapshot_guard in \
    '[[ -L "$LIVE_GRUB_DEFAULT" || (-e "$LIVE_GRUB_DEFAULT" && ! -f "$LIVE_GRUB_DEFAULT") ]]' \
    'install -D -m 0644 /dev/null "$LIVE_GRUB_DEFAULT"' \
    '[[ ! -f "$LIVE_GRUB_DEFAULT" || -L "$LIVE_GRUB_DEFAULT" ]]'; do
    grep -Fq "$grub_snapshot_guard" "$build_script" ||
        fail "Preparação segura do /etc/default/grub no snapshot ausente: $grub_snapshot_guard"
done

launcher="build/includes.chroot/usr/share/applications/calamares-install-debian.desktop"
grep -Fq 'Name=Instalar BRASIL Linux' "$launcher" || fail "Nome do atalho de instalação incorreto."
grep -Fq 'Exec=calamares-install-debian' "$launcher" || fail "Comando do atalho de instalação incorreto."
grep -Fq 'Versão experimental: use um disco de teste sem dados importantes.' "$launcher" || fail "Aviso de segurança do instalador ausente."
grep -Fq 'install -D -m 0755 "$ROOT/build/includes.chroot/usr/share/applications/calamares-install-debian.desktop" config/includes.chroot/etc/skel/Desktop/calamares-install-debian.desktop' "$build_script" || fail "O atalho Calamares não é instalado na Área de trabalho do usuário Live."
for launcher_guard in \
    "Exec=calamares-install-debian" \
    "TryExec=calamares-install-debian" \
    "Icon=install-debian"; do
    grep -Fq "$launcher_guard" "$launcher" || fail "Integração gráfica do Calamares incompleta: $launcher_guard"
done

for shared_package in linux-image-amd64 linux-brasil-6.18 brasil-linux-kernel-mok brasil-release brasil-wallpaper brasil-t495-power brasil-bluez-obex-policy brasil-linux-archive-keyring mokutil bluez bluez-obexd flatpak pipewire-audio; do
    grep -Fqx "$shared_package" build/packages/target-common.list ||
        fail "Pacote compartilhado ausente do alvo Xfce: $shared_package"
done
grep -Fq 'task-kde-desktop' build/packages/desktop.list.chroot ||
    fail "O KDE deve continuar instalado na sessão Live e no perfil KDE."
for kde_package in task-kde-desktop task-brazilian-portuguese-kde-desktop plasma-workspace plasma-desktop sddm kdialog plasma-discover-backend-flatpak; do
    if grep -Eq "^[[:space:]]*${kde_package}[[:space:]]*$" build/packages/target-common.list; then
        fail "O manifesto do destino Xfce não pode instalar pacotes KDE: ${kde_package}"
    fi
done
grep -Fqx "squashfs-tools" "$installer_manifest" ||
    fail "A ferramenta de extração SquashFS precisa permanecer na sessão Live."
for target_guard in \
    'mountpoint -q "$TARGET_ROOT"' \
    'apt-get "${APT_OPTIONS[@]}" update' \
    'apt-cache "${APT_OPTIONS[@]}" madison brasil-xfce-rootfs' \
    'download "brasil-xfce-rootfs=$EXPECTED_VERSION"' \
    'xfce-rootfs.manifest' \
    'curl --fail --location' \
    'sha256sum "$IMAGE_PART"' \
    'unsquashfs -s "$IMAGE_PART"' \
    'mv -- "$IMAGE_PART" "$FINAL_IMAGE"'; do
    grep -Fq "$target_guard" scripts/prepare-calamares-target.sh ||
        fail "Preparação do SquashFS Xfce incompleta: $target_guard"
done
if grep -Eq 'debootstrap|rsync|apt-get install|apt-get.*(purge|remove)' scripts/prepare-calamares-target.sh; then
    fail "O Calamares não pode construir, instalar ou remover pacotes em massa no computador do usuário."
fi
grep -Fq 'cleanup-calamares-target' build/installer/cleanup-target.conf ||
    fail "Calamares precisa remover o SquashFS temporário depois da extração."
grep -Fq 'shellprocess@cleanup-target' "$ROOT/scripts/configure-calamares-desktop-profiles.sh" ||
    fail "A etapa de limpeza do SquashFS precisa estar integrada à sequência Calamares."

grep -Fq 'mate-polkit' build/brasil-xfce-branding/control ||
    fail "O perfil Xfce deve ter agente gráfico PolicyKit para operações administrativas."
if grep -Fq 'mate-desktop-environment' build/brasil-xfce-branding/control; then
    fail "O agente PolicyKit não deve puxar o ambiente MATE."
fi
if grep -Eq 'apt-get.*(purge|remove)|aptitude.*(purge|remove)' scripts/prepare-calamares-target.sh; then
    fail "O destino Xfce não pode instalar KDE e removê-lo depois."
fi
if grep -Eq 'create-xfce-target-rootfs|brasil-xfce-base\\.squashfs|apt-get.*purge|EMPTY_XFCE_ROOT' "$build_script"; then
    fail "O build ainda cria imagens auxiliares/segundas ou remove KDE depois de instalar."
fi
for image_guard in \
    'install -m 0755 "$ROOT/scripts/cleanup-calamares-target.sh"' \
    'XFCE_ROOTFS_VERSION_FILE="$BUILD_ROOT/var/lib/brasil-linux/xfce-rootfs-version"' \
    'install -D -m 0644 "$XFCE_ROOTFS_VERSION_FILE"' \
    'xfce-rootfs-version'; do
    grep -Fq "$image_guard" "$build_script" ||
        fail "A ISO não fixa a imagem SquashFS Xfce publicada: $image_guard"
done
if grep -Fq 'brasil-xfce-empty.squashfs' "$build_script"; then
    fail "A ISO ainda inclui o antigo SquashFS vazio do Xfce."
fi

echo "Uma única build/ISO principal com Calamares e um smoke UEFI: aprovado estruturalmente."
