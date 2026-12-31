#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

for script in scripts/*.sh scripts/tests/*.sh; do
    bash -n "$script"
done
python3 -m py_compile scripts/brasil-start-menu.py scripts/tests/test-brasil-start-menu.py scripts/generate-brasil-xfwm-theme.py scripts/tests/test-xfwm-theme-generator.py scripts/blackstar-redact.py scripts/blackstar-bug-report.py scripts/blackstar-nvidia-gpu-report.py scripts/blackstar-t495-power.py scripts/blackstar-t495-cpufreq-report.py scripts/qemu_live_menu_entry.py build/brasil-wallpaper/sync-wallpaper.py

python3 - <<'PY'
from pathlib import Path

required = [
    "README.md",
    "build/brasil-release/control",
    "build/brasil-release/brasil-kernel-transition-cleanup.service",
    "scripts/brasil-kernel-migrate.sh",
    "scripts/tests/test-kernel-migration.sh",
    "build/apt/brasil-linux-archive-keyring.gpg",
    "build/apt/brasil-linux-archive-keyring.fingerprint",
    "build/apt/brasil-binary-apt-policy.conf.binary",
    "scripts/cleanup-build-apt-diagnostics.sh",
    "scripts/tests/test-build-apt-diagnostics-cleanup.sh",
    "build/brasil-linux-archive-keyring/control",
    "build/brasil-security-updates/control",
    "build/brasil-security-updates/postinst",
    "build/brasil-security-updates/postrm",
    "build/includes.chroot/etc/apt/apt.conf.d/99brasil-live-disable-apt-periodic",
    "build/brasil-release/postinst",
    "build/hooks/9900-verify-brasil-xfce-apt-origin.hook.chroot",
    "wallpapers/brasil-wallpaper-claro.jpg",
    "wallpapers/brasil-wallpaper-escuro.jpg",
    "build/brasil-wallpaper/control",
    "build/brasil-wallpaper/postinst",
    "build/brasil-wallpaper/postrm",
    "build/brasil-wallpaper/copyright",
    "build/brasil-wallpaper/wallpaper/metadata.json",
    "build/brasil-wallpaper/sync-wallpaper.py",
    "build/brasil-wallpaper/brasil-wallpaper-sync.desktop",
    "build/brasil-xfce-branding/control",
    "build/brasil-xfce-branding/xfce-branding-migrate.desktop",
    "build/brasil-xfce-branding/brasil-theme-selector.desktop",
    "build/brasil-xfce-branding/brasil-start-menu.desktop",
    "build/brasil-xfce-branding/brasil-windows-run.desktop",
    "build/brasil-xfce-branding/mimeapps.list",
    "scripts/brasil-windows-run.sh",
    "scripts/brasil-install-wine-support.sh",
    "scripts/tests/test-brasil-windows-compat.sh",
    "docs/WINDOWS-COMPATIBILITY.md",
    "scripts/brasil-start-menu.py",
    "scripts/tests/test-brasil-start-menu.py",
    "scripts/brasil-theme-selector.sh",
    "scripts/tests/test-brasil-theme-selector.sh",
    "scripts/brasil-xfce-branding-migrate.sh",
    "scripts/tests/test-xfce-branding-migration.sh",
    "build/brasil-xfce-branding/copyright",
    "build/brasil-xfce-branding/xfce4-desktop.xml",
    "build/includes.chroot/etc/live/config.conf.d/10-brasil-linux-user.conf",
    "scripts/tests/test-live-user-branding.sh",
    "build/brasil-xfce-branding/xsettings.xml",
    "build/brasil-xfce-branding/xfwm4.xml",
    "build/brasil-xfce-branding/xfce4-panel.xml",
    "build/brasil-xfce-branding/whiskermenu-1.rc",
    "build/brasil-xfce-branding/themes/BRASIL-Classico/index.theme",
    "build/brasil-xfce-branding/themes/BRASIL-Classico/gtk-3.0/gtk.css",
    "build/brasil-xfce-branding/themes/BRASIL-Classico-Escuro/index.theme",
    "build/brasil-xfce-branding/themes/BRASIL-Classico-Escuro/gtk-3.0/gtk.css",
    "build/brasil-xfce-branding/themes/BRASIL-Classico/gtk-3.0/settings.ini",
    "build/brasil-xfce-branding/gtk-4.0/settings.ini",
    "build/brasil-xfce-branding/thunar.xml",
    "build/brasil-xfce-branding/icons/brasil-linux-menu.svg",
    "scripts/generate-brasil-xfwm-theme.py",
    "scripts/tests/test-xfwm-theme-generator.py",
    "docs/XFCE-CLASSIC-DESKTOP.md",
    "docs/XFCE-OFFLINE-INSTALL.md",
    "scripts/tests/test-xfce-offline-iso.py",
    "build/brasil-xfce-branding/lightdm.conf",
    "build/brasil-xfce-branding/lightdm-gtk-greeter.conf",
    "build/packages/target-common.list",
    "scripts/prepare-calamares-target.sh",
    "scripts/cleanup-calamares-target.sh",
    "scripts/configure-calamares-desktop-profiles.sh",
    "scripts/tests/test-calamares-desktop-profiles.sh",
    "build/installer/prepare-target.conf",
    "build/installer/cleanup-target.conf",
    "build/installer/unpackfs-profiles.conf",
    "build/brasil-t495-power-kde/control",
    "scripts/tests/test-xfce-branding-package.sh",
    "docs/DESKTOP-ENVIRONMENTS.md",
    "build/brasil-wallpaper/wallpaper/contents/images/1920x1080.svg",
    "build/brasil-wallpaper/wallpaper/contents/images/2560x1440.svg",
    "build/brasil-wallpaper/wallpaper/contents/images/3840x2160.svg",
    "build/brasil-wallpaper/wallpaper/contents/images/7680x4320.svg",
    "build/brasil-wallpaper/wallpaper/contents/images/3840x2400.svg",
    "build/brasil-wallpaper/wallpaper/contents/images/3840x2560.svg",
    "build/brasil-wallpaper/wallpaper/contents/images/3840x2880.svg",
    "build/brasil-wallpaper/wallpaper/contents/images/5120x2160.svg",
    "build/brasil-wallpaper/wallpaper/contents/images/7680x2160.svg",
    "build/brasil-wallpaper/wallpaper/contents/images/2160x3840.svg",
    "docs/BRANDING.md",
    "scripts/tests/test-brasil-wallpaper-package.sh",
    "scripts/build-brasil-packages.sh",
    "scripts/tests/test-build-brasil-packages.sh",
    "scripts/build-apt-repository.sh",
    ".github/workflows/publish-brasil-apt.yml",
    "scripts/tests/test-debian-kernel-policy.sh",
    "scripts/tests/test-build-apt-repository.sh",
    "scripts/grub-entry-validation.sh",
    "scripts/create-apt-signing-key.sh",
    "docs/APT-REPOSITORY.md",
    "docs/KERNEL.md",
    "build/brasil-release/os-release",
    "build/brasil-release/preinst",
    "build/brasil-release/postinst",
    "build/brasil-release/postrm",
    "scripts/tests/test-brasil-release-package.sh",
    "scripts/configure-brasil-live-os-release.sh",
    "ROADMAP.md",
    "docs/ARCHITECTURE.md",
    "docs/POWER-MANAGEMENT.md",
    "docs/BUILDING.md",
    "docs/SECURITY.md",
    "docs/UPDATE-POLICY.md",
    "scripts/configure-security-auto-updates.sh",
    "scripts/tests/test-security-auto-updates.sh",
    "build/installer/security-updates.conf",
    "docs/CHECKLISTS.md",
    "docs/HARDWARE-OPTIMIZATION.md",
    "docs/NVIDIA-GRAPHICS-DRIVERS.md",
    "scripts/blackstar-test.sh",
    "scripts/blackstar-nvidia-gpu-report.py",
    "scripts/blackstar-redact.py",
    "scripts/blackstar-bug-report.py",
    "scripts/tests/test-bug-report.sh",
    "scripts/tests/test-bug-report-zenity.py",
    "docs/BUG-REPORTING.md",
    ".github/ISSUE_TEMPLATE/bug_report.yml",
    "build/includes.chroot/usr/share/applications/blackstar-bug-report.desktop",
    "scripts/tests/test-privacy-redaction.sh",
    "scripts/blackstar-t495-audit.sh",
    "scripts/blackstar-t495-dolby-detect.sh",
    "scripts/blackstar-t495-power.py",
    "scripts/blackstar-t495-cpufreq-report.py",
    "scripts/tests/test-t495-cpufreq-report.py",
    "scripts/tests/test-t495-audit-privacy.sh",
    "scripts/tests/test-t495-dolby-detect.sh",
    "scripts/tests/test-t495-power.py",
    "build/brasil-t495-power/control",
    "build/brasil-t495-power/postinst",
    "build/brasil-t495-power/prerm",
    "build/brasil-t495-power/postrm",
    "build/brasil-t495-power/systemd/brasil-t495-amdgpu-dpm-default.service",
    "build/brasil-t495-power/desktop/blackstar-t495-power.desktop",
    "build/brasil-t495-power-kde/control",
    "build/brasil-bluez-obex-policy/control",
    "build/brasil-bluez-obex-policy/systemd/user/obex.service.d/10-brasil-bluez-obex-policy.conf",
    "build/brasil-bluez-obex-policy/brasil-bluez-obexd",
    "build/brasil-bluez-obex-policy/brasil-bluez-obex-policy-refresh",
    "build/brasil-bluez-obex-policy/brasil-bluez-obex-policy.desktop",
    "scripts/tests/test-t495-power-package.sh",
    "scripts/tests/test-bluez-obex-policy.sh",
    "docs/BLUEZ-OBEX.md",
    "docs/THINKPAD-T495-COMPATIBILITY.md",
    "docs/THINKPAD-T495-DOLBY-AUDIO.md",
    "scripts/blackstar-mr9a-audit.sh",
    "docs/MR9A-PRO.md",
    "build/includes.chroot/usr/share/applications/blackstar-mr9a-audit.desktop",
    "build/includes.chroot/usr/share/applications/blackstar-test.desktop",
    "build/packages/base-live.list.chroot",
    "build/packages/desktop.list.chroot",
    "build/packages/amd.list.chroot",
    "build/packages/installer-calamares.list.chroot",
    "build/includes.chroot/usr/share/applications/calamares-install-debian.desktop",
    "scripts/tests/test-installer-profile.sh",
    "scripts/tests/test-installer-apt-sources.sh",
    "scripts/tests/test-calamares-helper-diversion.sh",
    "build/installer/calamares-sources-final",
    "build/installer/calamares-bootloader-config",
    "build/installer/calamares-bootloader.conf",
    "scripts/tests/test-calamares-secure-boot.sh",
    "scripts/tests/test-system-defaults.sh",
    "scripts/tests/test-apparmor-policy.sh",
    "scripts/configure-qemu-diagnostic-readiness.sh",
    "scripts/tests/test-qemu-diagnostic-readiness.sh",
    "scripts/qemu_live_menu_entry.py",
    "scripts/tests/test-qemu-live-menu-entry.py",
    "scripts/tests/test-firmware-manifest.sh",
    "scripts/tests/test-video-acceleration-manifest.sh",
    "scripts/tests/test-xfce-apt-origin.sh",
    "scripts/tests/test-iso-after-apt-routing.sh",
    "docs/VIDEO-ACCELERATION.md",
    "scripts/tests/test-flatpak-flathub.sh",
    "scripts/tests/test-fwupd-package.sh",
    "scripts/tests/test-gnome-software-store.sh",
    "scripts/configure-flathub-remote.sh",
    "scripts/configure-ptbr-defaults.sh",
    "scripts/tests/test-ptbr-localization.sh",
    "docs/FLATPAK-FLATHUB.md",
    "docs/LOCALIZATION-PT-BR.md",
    "scripts/tests/test-nvidia-driver-policy.sh",
    "scripts/tests/test-nvidia-gpu-report.py",
    "docs/INSTALLER-PROTOTYPE.md",
    ".github/workflows/validate.yml",
    ".github/workflows/iso-base.yml",
]
missing = [path for path in required if not Path(path).is_file()]
if missing:
    raise SystemExit("Arquivos obrigatórios ausentes: " + ", ".join(missing))

def packages(path):
    return {
        line.strip()
        for line in Path(path).read_text().splitlines()
        if line.strip() and not line.lstrip().startswith("#")
    }

desktop = packages("build/packages/desktop.list.chroot")
expected_desktop = {
    "xfce4", "xfce4-terminal", "xfce4-appfinder", "xfce4-screenshooter",
    "xfce4-notifyd", "xfce4-power-manager", "xfce4-pulseaudio-plugin",
    "thunar", "thunar-volman", "thunar-archive-plugin", "gvfs", "gvfs-backends",
    "file-roller", "network-manager-gnome", "lightdm", "lightdm-gtk-greeter",
    "mate-polkit", "xserver-xorg", "xdg-utils", "flatpak", "gnome-software", "gnome-software-plugin-deb", "gnome-software-plugin-flatpak", "gnome-software-plugin-fwupd", "fwupd",
    "fwupd-amd64-signed", "task-brazilian-portuguese", "task-brazilian-portuguese-desktop",
}
missing_desktop = expected_desktop - desktop
if missing_desktop:
    raise SystemExit("Pacotes XFCE ausentes: " + ", ".join(sorted(missing_desktop)))
for forbidden_desktop in ("task-kde-desktop", "task-brazilian-portuguese-kde-desktop", "plasma-workspace", "plasma-desktop", "sddm", "kdialog", "plasma-discover-backend-flatpak", "plasma-welcome", "synaptic", "gnome-shell", "gnome-session", "gdm3", "task-gnome-desktop"):
    if forbidden_desktop in desktop:
        raise SystemExit(f"A ISO XFCE única não pode conter {forbidden_desktop}.")

base = packages("build/packages/base-live.list.chroot")
if "debian-archive-keyring" not in base:
    raise SystemExit("Chaveiro oficial Debian ausente do manifesto base.")
if "systemd-timesyncd" not in base:
    raise SystemExit("Cliente NTP oficial systemd-timesyncd ausente do manifesto base.")
if "apparmor" not in base:
    raise SystemExit("Pacote AppArmor oficial Debian ausente do manifesto Live.")
if {"apparmor-profiles", "apparmor-profiles-extra"} & base:
    raise SystemExit("Perfis AppArmor experimentais não devem ser instalados por padrão.")
expected_hardware = {
    "intel-microcode", "amd64-microcode", "mokutil", "firmware-iwlwifi", "firmware-realtek",
    "locales", "console-setup", "keyboard-configuration", "xkb-data",
    "zram-tools", "power-profiles-daemon", "pipewire-audio", "python3-minimal",
    "powermgmt-base", "unattended-upgrades",
    "alsa-utils", "pulseaudio-utils", "usbutils", "iputils-ping",
    "pciutils", "dmidecode", "mesa-utils", "vulkan-tools", "lm-sensors", "sysbench",
    "mesa-va-drivers", "intel-media-va-driver", "i965-va-driver", "vdpau-driver-all",
    "gstreamer1.0-vaapi", "vainfo", "vdpauinfo",
    "firmware-amd-graphics", "firmware-ipw2x00", "live-task-non-free-firmware-pc",
    "libgl1-mesa-dri", "mesa-vulkan-drivers",
}
missing_hardware = expected_hardware - base
if missing_hardware:
    raise SystemExit("Pacotes de hardware/diagnóstico ausentes: " + ", ".join(sorted(missing_hardware)))

amd = packages("build/packages/amd.list.chroot")
expected_amd = {"firmware-amd-graphics", "mesa-vulkan-drivers", "libgl1-mesa-dri"}
if expected_amd - amd:
    raise SystemExit("Manifesto AMD incompleto: " + ", ".join(sorted(expected_amd - amd)))

iso_workflow = Path(".github/workflows/iso-base.yml").read_text()
host_tools_block = iso_workflow.split("- name: Install host chroot tooling", 1)[1].split("- name:", 1)[0]
if "python3" not in host_tools_block:
    raise SystemExit("O host da ISO precisa de python3 para gerar os pacotes BRASIL.")
debootstrap_block = iso_workflow.split("sudo debootstrap", 1)[1].split("sudo mount", 1)[0]
if "python3" not in debootstrap_block:
    raise SystemExit("O chroot de build da ISO precisa conter python3.")
apt_install_start = "apt-get install -y --no-install-recommends " + chr(92)
apt_package_block_marker = apt_install_start + "\n              live-build"
if apt_package_block_marker not in iso_workflow:
    raise SystemExit("Comando de instalação do live-build não encontrado no workflow da ISO.")
apt_package_block = iso_workflow.split(apt_package_block_marker, 1)[1].split('echo "Toolchain Debian Trixie:"', 1)[0]
apt_package_lines = [line for line in apt_package_block.splitlines() if line.strip()]
if not apt_package_lines or apt_package_lines[-1].rstrip().endswith(chr(92)):
    raise SystemExit("O último pacote do bootstrap APT não pode continuar o comando até o próximo echo.")

installer = packages("build/packages/installer-calamares.list.chroot")
expected_installer = {"calamares", "calamares-settings-debian", "x11-xserver-utils", "squashfs-tools"}
if expected_installer - installer:
    raise SystemExit("Perfil Calamares incompleto: " + ", ".join(sorted(expected_installer - installer)))
if installer & (base | desktop | amd):
    raise SystemExit("Calamares deve permanecer fora dos manifestos padrão.")

xfce_branding = Path("build/brasil-xfce-branding/control").read_text()
for required_dependency in (
    "brasil-wallpaper",
    "xfce4",
    "xfce4-terminal",
    "lightdm",
    "lightdm-gtk-greeter",
    "zenity",
    "mate-polkit",
    "breeze-icon-theme",
    "xdg-desktop-portal",
    "xdg-desktop-portal-gtk",
    "gsettings-desktop-schemas",
    "dconf-gsettings-backend",
    "libglib2.0-bin",
    "desktop-file-utils",
    "pkexec",
):
    if required_dependency not in xfce_branding:
        raise SystemExit(f"O perfil Xfce não inclui uma dependência necessária: {required_dependency}.")
if "Suggests: wine" not in xfce_branding or "Recommends: wine" in xfce_branding:
    raise SystemExit("O perfil Xfce deve oferecer instalação sob demanda do Wine, sem instalar centenas de MB por padrão.")
for forbidden_dependency in ("sddm", "plasma-workspace", "kdialog", "task-xfce-desktop", "task-kde-desktop"):
    if forbidden_dependency in xfce_branding:
        raise SystemExit(f"O perfil Xfce não pode depender de: {forbidden_dependency}.")
t495_power = Path("build/brasil-t495-power/control").read_text()
if "plasma-workspace" in t495_power or "kdialog" in t495_power:
    raise SystemExit("O serviço de energia T495 compartilhado não pode depender do KDE.")
t495_kde = Path("build/brasil-t495-power-kde/control").read_text()
for dependency in ("brasil-t495-power", "plasma-workspace", "kdialog"):
    if dependency not in t495_kde:
        raise SystemExit(f"O lançador T495 do KDE está sem dependência: {dependency}.")
prepare_config = Path("build/installer/prepare-target.conf").read_text()
for prepare_guard in (
    "dontChroot: true",
    "prepare-calamares-target",
    "${ROOT}",
):
    if prepare_guard not in prepare_config:
        raise SystemExit(f"Preparação local do destino Calamares incompleta: {prepare_guard}.")
if "${gs[packagechooser_brasil-profile]}" in prepare_config or "timeout: 7200" in prepare_config:
    raise SystemExit("Calamares não pode selecionar perfil nem baixar uma segunda imagem.")
cleanup_config = Path("build/installer/cleanup-target.conf").read_text()
for cleanup_guard in ("dontChroot: true", "cleanup-calamares-target", "${ROOT}"):
    if cleanup_guard not in cleanup_config:
        raise SystemExit(f"Limpeza local do SquashFS temporário incompleta: {cleanup_guard}.")
if "${gs[packagechooser_brasil-profile]}" in cleanup_config:
    raise SystemExit("Calamares não pode passar uma escolha de desktop inexistente.")
unpack_config = Path("build/installer/unpackfs-profiles.conf").read_text()
if "/run/calamares/selected-rootfs.squashfs" not in unpack_config or "sourcefs: squashfs" not in unpack_config:
    raise SystemExit("unpackfs deve utilizar a imagem selecionada antes da instalação.")
for helper in ("prepare-calamares-target", "cleanup-calamares-target", "configure-ptbr-defaults", "configure-flathub-remote", "blackstar-qemu-mark-xfce-session", "blackstar-qemu-emit-xfce-session"):
    if helper not in unpack_config:
        raise SystemExit(f"Helper exclusivo do Live não está excluído do sistema instalado: {helper}.")
for live_only_path in (
    "usr/lib/systemd/system/blackstar-qemu-xfce-readiness.service",
    "usr/lib/systemd/system/blackstar-qemu-diagnostics.service",
    "usr/lib/systemd/system/blackstar-qemu-diagnostics.timer",
    "usr/lib/systemd/system/blackstar-qemu-xfce-readiness.path",
    "usr/lib/tmpfiles.d/blackstar-qemu-readiness.conf",
    "etc/xdg/autostart/blackstar-qemu-xfce-readiness.desktop",
    "etc/calamares/modules/security-updates.conf",
    "etc/apt/apt.conf.d/99brasil-live-disable-apt-periodic",
    "etc/systemd/system/graphical.target.wants/blackstar-qemu-xfce-readiness.path",
    "etc/systemd/system/timers.target.wants/blackstar-qemu-diagnostics.timer",
):
    if live_only_path not in unpack_config:
        raise SystemExit(f"Instrumentação de CI QEMU não deve chegar ao sistema instalado: {live_only_path}.")
if "usr/libexec/brasil-linux/configure-security-auto-updates" in unpack_config:
    raise SystemExit("O helper do pacote de atualizações de segurança precisa permanecer no sistema instalado.")
target_common = packages("build/packages/target-common.list")
for required_package in (
    "linux-image-amd64", "apparmor", "powermgmt-base", "unattended-upgrades",
    "brasil-release", "brasil-security-updates", "brasil-wallpaper", "brasil-t495-power",
    "brasil-bluez-obex-policy", "brasil-linux-archive-keyring",
    "mokutil", "bluez", "bluez-obexd", "flatpak", "gnome-software", "gnome-software-plugin-deb", "gnome-software-plugin-flatpak", "gnome-software-plugin-fwupd", "pipewire-audio",
    "power-profiles-daemon", "fwupd", "fwupd-amd64-signed",
):
    if required_package not in target_common:
        raise SystemExit(f"Pacote comum ausente do destino Xfce: {required_package}.")
security_package_control = Path("build/brasil-security-updates/control").read_text()
for dependency in ("unattended-upgrades (>= 2.12)", "powermgmt-base", "systemd"):
    if dependency not in security_package_control:
        raise SystemExit(f"O pacote de segurança precisa depender de {dependency}.")
if "brasil-security-updates (>= 1.0.0)" not in Path("build/brasil-release/control").read_text():
    raise SystemExit("brasil-release precisa migrar instalações existentes para brasil-security-updates.")
for forbidden_package in (
    "task-kde-desktop", "task-brazilian-portuguese-kde-desktop",
    "plasma-workspace", "plasma-desktop", "sddm", "kdialog",
    "plasma-discover-backend-flatpak", "plasma-discover-backend-fwupd", "synaptic", "gnome-shell", "gnome-session", "gdm3", "task-gnome-desktop",
    "brasil-t495-power-kde",
):
    if forbidden_package in target_common:
        raise SystemExit(f"O manifesto Xfce não pode instalar componentes KDE: {forbidden_package}.")
prepare_script = Path("scripts/prepare-calamares-target.sh").read_text()
for prepare_guard in (
    'mountpoint -q "$TARGET_ROOT"',
    'filesystem.squashfs',
    'ln -s "$SOURCE_IMAGE"',
    'selected-rootfs.squashfs',
    'sem download',
):
    if prepare_guard not in prepare_script:
        raise SystemExit(f"Instalação local/offline incompleta: {prepare_guard}.")
for forbidden_command in ("apt-get", "apt-cache", "curl", "debootstrap", "rsync", "unsquashfs", "brasil-xfce-rootfs"):
    if forbidden_command in prepare_script:
        raise SystemExit(f"Calamares não pode baixar/reconstruir o sistema: {forbidden_command}.")
cleanup_script = Path("scripts/cleanup-calamares-target.sh").read_text()
for cleanup_guard in ('case "$SELECTED_TARGET" in', 'rm -f -- "$SELECTED_IMAGE"'):
    if cleanup_guard not in cleanup_script:
        raise SystemExit(f"Limpeza segura do link offline incompleta: {cleanup_guard}.")
build_script = Path("scripts/build-base-iso.sh").read_text()
if "xfce4-whiskermenu-plugin" in build_script:
    raise SystemExit("A validação da ISO não pode exigir o antigo Whisker após a adoção do Menu BRASIL.")
for start_menu_guard in (
    'verify_brasil_start_menu "$BUILD_ROOT"',
    'verify_brasil_start_menu "$LIVE_ROOT"',
    'local menu_binary="$root/usr/libexec/brasil-linux/brasil-start-menu"',
    'local menu_desktop="$root/usr/share/applications/brasil-start-menu.desktop"',
    "Exec=/usr/libexec/brasil-linux/brasil-start-menu",
):
    if start_menu_guard not in build_script:
        raise SystemExit(f"A verificação da sessão Live deve validar o Menu BRASIL: {start_menu_guard}")
for required_helper in (
    'install -m 0755 "$ROOT/scripts/prepare-calamares-target.sh"',
    'install -m 0755 "$ROOT/scripts/cleanup-calamares-target.sh"',
    'install -m 0755 "$ROOT/scripts/configure-ptbr-defaults.sh"',
    'install -m 0755 "$ROOT/scripts/configure-flathub-remote.sh"',
    'brasil-xfce-branding',
):
    if required_helper not in build_script:
        raise SystemExit(f"Build da ISO sem componente obrigatório XFCE: {required_helper}.")
if "XFCE_ROOTFS_VERSION_FILE=" in build_script or "xfce-rootfs-version" in build_script:
    raise SystemExit("A nova ISO não deve depender de uma segunda imagem Xfce pela rede.")
if "brasil-xfce-empty.squashfs" in build_script or "EMPTY_XFCE_ROOT" in build_script:
    raise SystemExit("A ISO não deve incluir nem gerar um SquashFS auxiliar vazio para Xfce.")
if "brasil-xfce-base.squashfs" in build_script or "create-xfce-target-rootfs.sh" in build_script:
    raise SystemExit("A ISO não deve embutir uma segunda imagem completa Xfce.")

configurator = Path("scripts/configure-calamares-desktop-profiles.sh").read_text()
for config_guard in (
    "update_db: false",
    "skip_if_no_internet: false",
    "try_remove:",
    "shellprocess@cleanup-target",
    "live-boot",
    "calamares-settings-debian",
):
    if config_guard not in configurator:
        raise SystemExit(f"A limpeza Live offline ou pós-extração está incompleta: {config_guard}.")
for config_path in (
    "build/brasil-xfce-branding/xfce4-desktop.xml",
    "build/brasil-xfce-branding/xsettings.xml",
    "build/brasil-xfce-branding/xfwm4.xml",
):
    if not Path(config_path).is_file():
        raise SystemExit(f"Configuração Xfce compartilhada ausente: {config_path}")


for path in (
    "scripts/blackstar-hw-audit.sh",
    "scripts/blackstar-mr9a-audit.sh",
    "scripts/blackstar-apply-profile.sh",
    "scripts/blackstar-benchmark.sh",
    "scripts/blackstar-test.sh",
):
    if not Path(path).is_file():
        raise SystemExit(f"Script de hardware ausente: {path}")

mr9a_script = Path("scripts/blackstar-mr9a-audit.sh").read_text()
for feature in (
    "dmidecode --string",
    "/sys/bus/pci/devices",
    "current_link_speed",
    "/sys/kernel/iommu_groups",
    "/sys/devices/system/edac/mc",
    "/sys/class/hwmon/hwmon*",
    "journalctl -k -b",
):
    if feature not in mr9a_script:
        raise SystemExit(f"Auditoria MR9A incompleta: {feature}")
for forbidden in ("sensors-detect", "modprobe", "setpci", "devmem", "wrmsr"):
    if forbidden in mr9a_script:
        raise SystemExit(f"Operação proibida encontrada na auditoria MR9A: {forbidden}")

build_script = Path("scripts/build-base-iso.sh").read_text()
for live_xfce_guard in (
    'if [[ "$package_name" == "brasil-t495-power-kde" ]]; then',
    'BRASIL_LIVE_PACKAGE_FILES+=("$package_file")',
    'if [[ "${#BRASIL_LIVE_PACKAGE_FILES[@]}" -ne 7 ]]; then',
    'cp "${BRASIL_LIVE_PACKAGE_FILES[@]}" config/packages.chroot/',
    'BUILD_T495_KDE_STATUS',
    'BUILD_XFCE_BRANDING_STATUS',
    'Verificando os sete pacotes BRASIL da sessão XFCE',
):
    if live_xfce_guard not in build_script:
        raise SystemExit(f"O pacote de identidade XFCE deve ser incluído na sessão Live: {live_xfce_guard}")

xfce_apt_hook = Path("build/hooks/9900-verify-brasil-xfce-apt-origin.hook.chroot").read_text()
for optional_xfce_hook_guard in (
    'apt-cache policy brasil-xfce-branding',
    'xfce-branding-apt-policy.txt',
    'xfce-branding-expected-version',
    'Candidate:',
    'https://brasillinuxoficial.github.io/BRASIL-LINUX',
):
    if optional_xfce_hook_guard not in xfce_apt_hook:
        raise SystemExit(f"Validação APT assinada do Xfce ausente no hook 9900: {optional_xfce_hook_guard}")
if 'apt-cache policy brasil-xfce-branding' in build_script:
    raise SystemExit("O builder não pode consultar apt-cache depois que lb chroot limpa as fontes.")

if 'install -m 0644 "$ROOT/scripts/blackstar-nvidia-gpu-report.py" config/includes.chroot/usr/local/bin/blackstar-nvidia-gpu-report.py' not in build_script:
    raise SystemExit("Relatório NVIDIA somente de leitura não está integrado à ISO.")
if "blackstar-nvidia-gpu-report.py" not in Path("scripts/blackstar-test.sh").read_text():
    raise SystemExit("Teste automático não chama o diagnóstico NVIDIA.")
installer_apt_helper = Path("build/installer/calamares-sources-final").read_text()
for apt_source_script in (build_script, installer_apt_helper):
    if "debian-archive-keyring.pgp" not in apt_source_script:
        raise SystemExit("As fontes APT devem usar o caminho canônico debian-archive-keyring.pgp.")
    if "debian-archive-keyring.gpg" in apt_source_script:
        raise SystemExit("O caminho de compatibilidade debian-archive-keyring.gpg não deve ser usado.")
if 'LIVE_BOOT_APPEND="boot=live components locales=pt_BR.UTF-8 keyboard-model=pc105 keyboard-layouts=br keyboard-variants=abnt2"' not in build_script:
    raise SystemExit("O perfil de produção deve manter boot live com locale PT-BR e teclado ABNT2, sem parâmetros de diagnóstico.")
for debug_parameter in ("earlycon=", "systemd.show_status=1", "loglevel=7"):
    if debug_parameter in build_script:
        raise SystemExit(f"Parâmetro não autorizado no boot Live: {debug_parameter}")
if "console=ttyS0,115200" in build_script or "console=tty0" in build_script:
    raise SystemExit("A ISO principal não deve carregar consoles de diagnóstico no boot padrão.")
apt_diagnostics_cleanup = 'bash "$ROOT/scripts/cleanup-build-apt-diagnostics.sh" --live-root "$LIVE_ROOT"'
if build_script.count(apt_diagnostics_cleanup) != 1:
    raise SystemExit("Hook de diagnóstico APT não é removido do snapshot final da ISO.")
apt_diagnostics_cleanup_index = build_script.find(apt_diagnostics_cleanup)
binary_chroot_index = build_script.find("\nlb binary_chroot\n")
live_root_index = build_script.find('LIVE_ROOT="$WORK/chroot/chroot"')
binary_index = build_script.find("\nlb binary\n", live_root_index)
if not (
    0 <= binary_chroot_index
    < live_root_index
    < apt_diagnostics_cleanup_index
    < binary_index
):
    raise SystemExit("O hook APT deve ser removido depois das operações APT do binary_chroot e antes de gerar a ISO final.")
apt_cleanup_script = Path("scripts/cleanup-build-apt-diagnostics.sh").read_text()
for cleanup_guard in (
    "BRASIL_BINARY_APT_POLICY_BEGIN",
    "APT::Update::Post-Invoke-Success",
    "apt-get -s -V",
    'rm -f -- "$DIAGNOSTIC_FILE"',
    'grep -R -Fq -- "$MARKER" "$APT_CONFIG_ROOT"',
):
    if cleanup_guard not in apt_cleanup_script:
        raise SystemExit(f"Limpeza segura do hook APT incompleta: {cleanup_guard}")

readiness_install = 'bash "$ROOT/scripts/configure-qemu-diagnostic-readiness.sh" "$LIVE_ROOT"'
if build_script.count(readiness_install) != 1:
    raise SystemExit("O marcador de prontidão XFCE deve ser incorporado a toda ISO, uma única vez.")
readiness_install_index = build_script.find(readiness_install)
live_root_index = build_script.find('LIVE_ROOT="$WORK/chroot/chroot"')
binary_index = build_script.find("\nlb binary\n", live_root_index)
if live_root_index < 0 or binary_index < 0 or not live_root_index < readiness_install_index < binary_index:
    raise SystemExit("O marcador de prontidão deve ser instalado no snapshot live antes da montagem da ISO.")
readiness_helper = Path("scripts/configure-qemu-diagnostic-readiness.sh").read_text()
for readiness_guard in (
    'systemd-detect-virt --quiet --vm',
    '[ ! -c "$serial_device" ]',
    'ConditionVirtualization=vm',
    'ConditionPathExists=/dev/ttyS0',
    'Wants=blackstar-qemu-diagnostics.service',
    'After=blackstar-qemu-diagnostics.service',
    'ConditionPathExists=!/run/blackstar-qemu/xfce-session-ready',
    'RemainAfterExit=yes',
    'OnBootSec=120s',
    'PathExists=/run/blackstar-qemu/xfce-session-ready',
    'Unit=blackstar-qemu-xfce-readiness.service',
    'RemainAfterExit=yes',
    'WantedBy=graphical.target',
):
    if readiness_guard not in readiness_helper:
        raise SystemExit(f"Ativação segura do marcador XFCE incompleta: {readiness_guard}")
if 'ConditionKernelCommandLine=console=ttyS0,115200' in readiness_helper:
    raise SystemExit("Readiness QEMU não deve depender de parâmetros extras no boot padrão.")
if 'WantedBy=graphical.target' in readiness_helper.split('[Service]', 1)[1].split('EOF', 1)[0]:
    raise SystemExit("O serviço que emite a readiness serial não deve bloquear graphical.target.")
if 'INSTALLER_PROFILE="calamares"' not in build_script:
    raise SystemExit("O build único deve fixar Calamares como instalador.")
if "QEMU_DIAGNOSTIC" in build_script:
    raise SystemExit("O build único não deve conter seleção de modo de diagnóstico QEMU.")
if "BLACKSTAR_INSTALLER_PROFILE" in build_script or "BLACKSTAR_QEMU_DIAGNOSTIC" in build_script:
    raise SystemExit("O build único não deve aceitar seletores de variantes de ISO.")
for time_sync_guard in (
    'chroot "$LIVE_ROOT" /usr/bin/systemctl --root=/ enable systemd-timesyncd.service',
    'LIVE_SYSTEMCTL="$LIVE_ROOT/usr/bin/systemctl"',
    'LIVE_TIMESYNCD_WANTS="$LIVE_ROOT/etc/systemd/system/sysinit.target.wants/systemd-timesyncd.service"',
    'chroot "$LIVE_ROOT" /usr/bin/systemctl --root=/ is-enabled systemd-timesyncd.service',
):
    if time_sync_guard not in build_script:
        raise SystemExit(f"Sincronização automática NTP não integrada corretamente: {time_sync_guard}")
for apparmor_guard in (
    'LIVE_APPARMOR_WANTS="$LIVE_ROOT/etc/systemd/system/sysinit.target.wants/apparmor.service"',
    'chroot "$LIVE_ROOT" /usr/bin/systemctl --root=/ enable apparmor.service',
    'chroot "$LIVE_ROOT" /usr/bin/systemctl --root=/ is-enabled apparmor.service',
    "ConditionSecurity=apparmor",
    "ConditionPathExists=!/run/live/overlay/work",
    "for apparmor_profile_package in apparmor-profiles apparmor-profiles-extra; do",
):
    if apparmor_guard not in build_script:
        raise SystemExit(f"AppArmor Debian não está habilitado/verificado no rootfs: {apparmor_guard}")
if "apparmor=1" in build_script or "security=apparmor" in build_script:
    raise SystemExit("AppArmor Debian não deve exigir parâmetros personalizados no kernel/GRUB.")

for apt_installer_guard in (
    'CALAMARES_SOURCES_HELPER="/usr/share/calamares/helpers/calamares-sources-final"',
    'chroot "$LIVE_ROOT" /usr/bin/dpkg-divert --local --add --rename',
    'build/installer/calamares-sources-final',
):
    if apt_installer_guard not in build_script:
        raise SystemExit(f"Fontes APT do sistema instalado não são normalizadas pelo Calamares: {apt_installer_guard}")
for installer_guard in (
    'INSTALLER_PROFILE="calamares"',
    'WORK="$ROOT/.build-calamares-work"',
    'OUT="$ROOT/build-output-calamares"',
    'ISO_NAME="brasil-linux-calamares-amd64-experimental.iso"',
    'installer-calamares.list.chroot',
    'calamares-install-debian.desktop',
    '--debian-installer false',
    'installer_profile=calamares',
    'qemu_diagnostic=false',
):
    if installer_guard not in build_script:
        raise SystemExit(f"Build único Calamares ou proveniência incompleta: {installer_guard}")
package_builder = Path("scripts/build-brasil-packages.sh").read_text()
for reporter_guard in (
    '"$ROOT/scripts/blackstar-bug-report.py"',
    '"$ROOT/scripts/blackstar-redact.py"',
    '"$ROOT/build/includes.chroot/usr/share/applications/blackstar-bug-report.desktop"',
    '$XFCE_ROOT/usr/libexec/brasil-linux/blackstar-bug-report.py"',
    '$XFCE_ROOT/usr/libexec/brasil-linux/blackstar-redact.py"',
    '"$XFCE_ROOT/usr/bin/brasil-bug-report"',
):
    if reporter_guard not in package_builder:
        raise SystemExit(f"Relator de bugs não está integrado ao pacote APT XFCE: {reporter_guard}")
if 'install -m 0755 "$ROOT/scripts/blackstar-bug-report.py" config.includes.chroot/usr/local/bin/blackstar-bug-report' in build_script:
    raise SystemExit("O relator de bugs não deve ser copiado diretamente para /usr/local na ISO.")
if 'install -m 0755 "$ROOT/scripts/blackstar-mr9a-audit.sh" config/includes.chroot/usr/local/bin/blackstar-mr9a-audit' not in build_script:
    raise SystemExit("Auditoria MR9A não está integrada ao filesystem da ISO.")
if 'install -m 0755 "$ROOT/scripts/blackstar-hw-audit.sh" config/includes.chroot/usr/local/bin/blackstar-hw-audit' not in build_script:
    raise SystemExit("Auditoria geral de hardware não está integrada ao filesystem da ISO.")
workflow = Path(".github/workflows/iso-base.yml").read_text()
# A bootloader banner or screenshot alone is not readiness. Every built ISO
# must emit the in-session XFCE marker over a VM-only serial port.
for qemu_readiness_guard in (
    'if python3 "$GITHUB_WORKSPACE/build-output-calamares/qemu-validation-source/scripts/qemu_live_menu_entry.py" --menu-visible "$menu_ocr"; then',
    'elif python3 "$GITHUB_WORKSPACE/build-output-calamares/qemu-validation-source/scripts/qemu_live_menu_entry.py" --menu-visible "$final_ocr"; then',
    "grep -Fq 'BLACKSTAR_QEMU_XFCE_SESSION_READY' \"$serial_log\"",
    "capture_final_screen() {",
    "finish_confirmed_session() {",
    'local final_screenshot="$LOGDIR/qemu-${mode}.final-screen.ppm"',
    "XFCE_SESSION_MARKER_NO_VISIBLE_VGA",
    'finish_confirmed_session "XFCE session marker"',
    'finish_confirmed_session "XFCE session marker at final check"',
):
    if qemu_readiness_guard not in workflow:
        raise SystemExit(f"QEMU boot readiness guard missing: {qemu_readiness_guard}")
if "grep -Eqi 'Debian GNU/Linux|login:'" in workflow or "grep -Eqi 'login:'" in workflow:
    raise SystemExit("QEMU readiness must not confuse the bootloader banner or a getty prompt with a XFCE-session marker.")
capture_finish_start = workflow.find("finish_confirmed_session() {")
capture_finish_end = workflow.find("\n            }", capture_finish_start)
if capture_finish_start < 0 or capture_finish_end < 0:
    raise SystemExit("QEMU diagnostic success handler is missing or malformed.")
capture_finish_body = workflow[capture_finish_start:capture_finish_end]
capture_call = capture_finish_body.find("capture_final_screen")
stop_call = capture_finish_body.find('kill "$pid"')
if capture_call < 0 or stop_call < 0 or capture_call > stop_call:
    raise SystemExit("A successful XFCE marker must be captured on VGA before QEMU is stopped.")
for included_audit in ("scripts/blackstar-mr9a-audit.sh", "scripts/blackstar-hw-audit.sh"):
    if included_audit not in workflow:
        raise SystemExit(f"Workflow da ISO não aciona rebuild quando muda: {included_audit}")
if "scripts/blackstar-bug-report.py" not in workflow:
    raise SystemExit("Workflow da ISO não aciona rebuild quando o relator de bugs muda.")

mr9a_launcher = Path("build/includes.chroot/usr/share/applications/blackstar-mr9a-audit.desktop").read_text()
if "Exec=sudo /usr/local/bin/blackstar-mr9a-audit" not in mr9a_launcher or "Terminal=true" not in mr9a_launcher or "konsole" in mr9a_launcher.lower():
    raise SystemExit("Launcher da auditoria MR9A deve usar o terminal padrão, sem depender do Konsole.")
if "blackstar-mr9a-audit.desktop" not in build_script:
    raise SystemExit("Launcher gráfico da auditoria MR9A não está integrado à ISO.")

bug_report_launcher = Path("build/includes.chroot/usr/share/applications/blackstar-bug-report.desktop").read_text()
if "Exec=/usr/bin/brasil-bug-report" not in bug_report_launcher:
    raise SystemExit("Atalho gráfico do relator de bugs inválido.")
desktop_entry = Path("build/includes.chroot/usr/share/applications/blackstar-test.desktop").read_text()
if "Exec=/usr/local/bin/blackstar-test" not in desktop_entry or "Terminal=true" not in desktop_entry or "konsole" in desktop_entry.lower():
    raise SystemExit("Launcher gráfico do teste automático deve usar o terminal padrão, sem depender do Konsole.")
test_script = Path("scripts/blackstar-test.sh").read_text()
for diagnostic_script in (
    "scripts/blackstar-test.sh",
    "scripts/blackstar-mr9a-audit.sh",
    "scripts/blackstar-hw-audit.sh",
):
    diagnostic_text = Path(diagnostic_script).read_text()
    if "umask 077" not in diagnostic_text or "set -o noclobber" not in diagnostic_text or "REPORT_FD" not in diagnostic_text:
        raise SystemExit(f"Criação exclusiva e permissões restritivas ausentes: {diagnostic_script}")
    if "blackstar-redact.py" not in diagnostic_text:
        raise SystemExit(f"Redator de privacidade não integrado: {diagnostic_script}")
for forbidden in ("MOUNTPOINTS", "/proc/cmdline"):
    if forbidden in Path("scripts/blackstar-mr9a-audit.sh").read_text() + Path("scripts/blackstar-hw-audit.sh").read_text():
        raise SystemExit(f"Auditoria de hardware não deve expor: {forbidden}")
for privacy_guard in (
    'basename "$REPORT"',
    'lsblk -o NAME,TYPE,SIZE,ROTA,TRAN,FSTYPE',
    '[IP-REDACTED]',
    r's/[0-9]{1,3}(\.[0-9]{1,3}){3}/[IP-REDACTED]/g',
    r's#/home/[^/[:space:]]+#/home/[USER]#g',
):
    if privacy_guard not in test_script:
        raise SystemExit(f"Proteção de privacidade ausente: {privacy_guard}")
if "MOUNTPOINTS" in test_script:
    raise SystemExit("Relatório de hardware não deve expor caminhos de montagem.")
redactor_script = Path("scripts/blackstar-redact.py").read_text()
for redaction_guard in ("EMAIL", "SECRET_ASSIGNMENT", "SSID", "SERIAL", "HOSTNAME-REDACTED", "MACHINE-ID-REDACTED", "ROOT_PATH", "URL_CREDENTIALS", "[REDACTED-CREDENTIALS]"):
    if redaction_guard not in redactor_script:
        raise SystemExit(f"Redação de privacidade adicional ausente: {redaction_guard}")
if redactor_script.index("URL_CREDENTIALS.sub") > redactor_script.index("EMAIL.sub"):
    raise SystemExit("Credenciais em URLs devem ser mascaradas antes da redação de e-mails.")

bug_reporter_script = Path("scripts/blackstar-bug-report.py").read_text()
for reporter_guard in (
    'journalctl', '--priority=warning', '--lines=',
    '--dmesg', 'coredumpctl', 'systemctl", "--failed',
    'pkexec', 'tarfile.open', 'info.uname = ""',
    'info.gname = ""', 'os.chmod(archive, 0o600)',
    'ISSUE_TEMPLATE = "bug_report.yml"',
    'urllib.parse.urlencode', 'não envia este arquivo automaticamente',
):
    if reporter_guard not in bug_reporter_script:
        raise SystemExit(f"Coleta/privacidade do relator de bugs incompleta: {reporter_guard}")
for forbidden_network in ("urllib.request", "requests.", "urlopen(", "http.client", "socket.create_connection"):
    if forbidden_network in bug_reporter_script:
        raise SystemExit(f"Envio de rede direto não permitido no relator: {forbidden_network}")
installer_launcher = Path("build/includes.chroot/usr/share/applications/calamares-install-debian.desktop").read_text()
for launcher_guard in (
    "Name=Instalar BRASIL Linux",
    "Exec=calamares-install-debian",
    "TryExec=calamares-install-debian",
    "GenericName=Instalador do sistema",
    "Icon=install-debian",
    "disco de teste sem dados importantes",
):
    if launcher_guard not in installer_launcher:
        raise SystemExit(f"Launcher experimental do instalador inválido: {launcher_guard}")

issue_form = Path(".github/ISSUE_TEMPLATE/bug_report.yml").read_text()
for issue_field in ("id: component", "id: application", "id: timeframe", "id: description", "id: steps", "type: upload", "id: diagnostic", "id: screenshot"):
    if issue_field not in issue_form:
        raise SystemExit(f"Campo do formulário de bugs ausente: {issue_field}")

for diagnostic in (
    'VERSION="1.3"',
    'section "NVME TEMPERATURES"',
    '/sys/class/hwmon/hwmon*',
    'nvme smart-log',
    'readlink -f "$hwmon/device"',
    'Sensor auxiliar NVMe >= 85°C',
    'Nenhum erro não classificado no journal deste boot.',
    'obexd.*(Evolution Data Server|evolution-source-registry)',
    'journalctl -b -p err -o short-iso',
    '[MAC-REDACTED]',
    '[IP-REDACTED]',
    'NR <= 30',
):
    if diagnostic not in test_script:
        raise SystemExit(f"Diagnóstico automático ausente ou incompleto: {diagnostic}")

build_script = Path("scripts/build-base-iso.sh").read_text()
if '--apt-options "--yes -o APT::Update::Error-Mode=any -o Acquire::Retries=5 -o Acquire::https::Timeout=30 -o Acquire::https::CAInfo=/etc/ssl/certs/ca-certificates.crt"' not in build_script:
    raise SystemExit("Política APT estrita e bundle CAInfo explícito não estão aplicados ao live-build.")
for removed_iso_inspection in ("unsquashfs -no-progress -d", "APT_CHECK=", "filesystem.squashfs", "apt-sources-live"):
    if removed_iso_inspection in build_script:
        raise SystemExit(f"Inspeção automática pós-build da ISO deveria ser manual: {removed_iso_inspection}")
if "-o Acquire::https::CAInfo=/etc/ssl/certs/ca-certificates.crt" not in Path(".github/workflows/iso-base.yml").read_text():
    raise SystemExit("O bootstrap APT não aponta para o bundle de CAs atualizado.")
bootstrap_stage = build_script.find("lb bootstrap")
ca_copy_stage = build_script.find('install -D -m 0644 "$CA_BUNDLE" "$bootstrap_root/etc/ssl/certs/ca-certificates.crt"')
chroot_stage = build_script.find("lb chroot", ca_copy_stage)
if min(bootstrap_stage, ca_copy_stage, chroot_stage) < 0 or not bootstrap_stage < ca_copy_stage < chroot_stage:
    raise SystemExit("O bundle CA precisa ser copiado ao chroot/cache entre bootstrap e chroot.")
for stage in ("lb installer", "lb binary", "lb source"):
    if stage not in build_script:
        raise SystemExit(f"Etapa live-build ausente: {stage}")
if "cache/bootstrap" not in build_script or "cmp -s" not in build_script:
    raise SystemExit("O bundle CA precisa ser preparado/verificado também no cache bootstrap.")
if "https://cloudfront.debian.net/debian-security/" not in build_script:
    raise SystemExit("CDN HTTPS Debian para o arquivo de segurança não está configurado.")
resolver_backup_stage = build_script.find('cp -a "$BUILD_ROOT_RESOLV_CONF" "$BUILD_ROOT_RESOLV_BACKUP"')
resolver_install_stage = build_script.find('install -m 0644 /etc/resolv.conf "$BUILD_ROOT_RESOLV_CONF"')
resolver_dns_stage = build_script.find('chroot "$BUILD_ROOT" /usr/bin/getent ahostsv4 "$resolver_host"')
backports_update_stage = build_script.find("BACKPORTS_UPDATE_SUCCEEDED=false")
resolver_restore_stage = build_script.find("\nrestore_build_root_resolver\n", backports_update_stage)
if (
    min(resolver_backup_stage, resolver_install_stage, resolver_dns_stage, backports_update_stage, resolver_restore_stage) < 0
    or not resolver_backup_stage < resolver_install_stage < resolver_dns_stage < backports_update_stage < resolver_restore_stage
    or "trap restore_build_root_resolver EXIT" not in build_script
):
    raise SystemExit("O APT Backports precisa de resolver temporário validado dentro do chroot e restauração garantida.")
for deb822_guard in (
    "Types: deb deb-src",
    "URIs: https://deb.debian.org/debian/",
    "Suites: trixie trixie-updates",
    "URIs: https://cloudfront.debian.net/debian-security/",
    "Suites: trixie-security",
    "Signed-By: /usr/share/keyrings/debian-archive-keyring.pgp",
    "NAME=\"BRASIL Linux\"",
    "ID=brasil",
    "ID_LIKE=debian",
    "BRASIL_BASE_ID=debian",
    "BRASIL_BASE_VERSION=13",
    "BRASIL_BASE_CODENAME=trixie",
    "debian.sources",
    'LIVE_ROOT="$WORK/chroot/chroot"',
    'LIVE_ROOT_APT="$LIVE_ROOT/etc/apt"',
    'LIVE_APT_SOURCES_DIR="$LIVE_ROOT_APT/sources.list.d"',
    'LIVE_OS_RELEASE="$LIVE_ROOT/etc/os-release"',
    'LIVE_DEBIAN_VERSION_FILE="$LIVE_ROOT/etc/debian_version"',
    'debian_version=%s\\n',
    'cp -a "$LIVE_ROOT_APT" "$OUT/provenance/apt-sources-chroot"',
    'chroot "$LIVE_ROOT" /usr/bin/dpkg-query',
):
    if deb822_guard not in build_script:
        raise SystemExit(f"Fonte APT deb822 ou identidade Debian ausente: {deb822_guard}")
if "--linux-packages linux-image" not in build_script or "--linux-flavours amd64" not in build_script:
    raise SystemExit("A ISO deve selecionar somente o kernel Debian amd64 pelo live-build.")
for grub_guard in (
    'LB_LINUX_FLAVOURS_WITH_ARCH="amd64"',
    'GRUB_CONFIG_DIR="$WORK/binary/boot/grub"',
    'menuentry "Live system (amd64)"',
    'GRUB_DEFAULT_ENTRY_TITLE=',
    'BUILD_DEBIAN_KERNEL_RELEASE="$LIVE_DEBIAN_KERNEL_RELEASE"',
    'GRUB_DEFAULT_ENTRY="$(awk -v title="$GRUB_DEFAULT_ENTRY_TITLE"',
    'source "$ROOT/scripts/grub-entry-validation.sh"',
    'brasil_grub_entry_references_path "$GRUB_DEFAULT_ENTRY" linux "/live/vmlinuz-$BUILD_DEBIAN_KERNEL_RELEASE"',
    'brasil_grub_entry_references_path "$GRUB_DEFAULT_ENTRY" initrd "/live/initrd.img-$BUILD_DEBIAN_KERNEL_RELEASE"',
):
    if grub_guard not in build_script:
        raise SystemExit(f"Validação da entrada GRUB Debian ausente: {grub_guard}")
if "https://security.debian.org/debian-security/" in build_script or "https://deb.debian.org/debian-security/" in build_script:
    raise SystemExit("O mirror de segurança deve usar o endpoint CloudFront definido.")
for insecure in (
    'Acquire::https::Verify-Peer "false"',
    'Acquire::https::Verify-Host "false"',
    "trusted=yes",
    "--no-check-certificate",
):
    if insecure in build_script:
        raise SystemExit(f"Configuração APT/TLS insegura detectada: {insecure}")
if "blackstar-amd.list.chroot" not in build_script:
    raise SystemExit("Manifesto de pacotes AMD não está integrado ao build.")
release_metadata = Path("build/brasil-release/os-release").read_text()
release_control = Path("build/brasil-release/control").read_text()
if "Version: 1.0.4" not in release_control or "Depends: base-files, linux-image-amd64, brasil-security-updates (>= 1.0.0)" not in release_control or "Recommends: brasil-bluez-obex-policy" not in release_control:
    raise SystemExit("brasil-release deve recomendar OBEX e garantir o metapacote Debian usado para migrar instalações existentes.")

wallpaper_control = Path("build/brasil-wallpaper/control").read_text()
package_builder = Path("scripts/build-brasil-packages.sh").read_text()
apt_repository_builder = Path("scripts/build-apt-repository.sh").read_text()
apt_key_bootstrap = Path("scripts/create-apt-signing-key.sh").read_text()
keyring_control = Path("build/brasil-linux-archive-keyring/control").read_text()
keyring_fingerprint = Path("build/apt/brasil-linux-archive-keyring.fingerprint").read_text().strip()
package_builder_test = Path("scripts/tests/test-build-brasil-packages.sh").read_text()
apt_repository_test = Path("scripts/tests/test-build-apt-repository.sh").read_text()
wallpaper_test = Path("scripts/tests/test-brasil-wallpaper-package.sh").read_text()
if "Package: brasil-wallpaper" not in wallpaper_control or "Depends: desktop-base, python3" not in wallpaper_control:
    raise SystemExit("O pacote de papel de parede compartilhado deve depender apenas de desktop-base e python3.")
if "plasma-workspace" in wallpaper_control:
    raise SystemExit("O pacote de wallpaper compartilhado não pode puxar o KDE para o perfil Xfce.")
wallpaper_autostart = Path("build/brasil-wallpaper/brasil-wallpaper-sync.desktop").read_text()
if "OnlyShowIn=KDE;" not in wallpaper_autostart:
    raise SystemExit("A sincronização automática do wallpaper Plasma deve permanecer desativada no XFCE.")
if 'prepare_package brasil-wallpaper' not in package_builder or 'build_package "$WALLPAPER_ROOT" brasil-wallpaper' not in package_builder:
    raise SystemExit("O construtor compartilhado deve gerar brasil-wallpaper a partir de seu control Debian.")
for wallpaper_path in (
    'LIGHT_WALLPAPER_DEST="$WALLPAPER_ROOT/usr/share/desktop-base/brasil-theme/wallpaper"',
    '"$LIGHT_WALLPAPER_DEST/metadata.json"',
    '"$LIGHT_WALLPAPER_DEST/contents/images"',
):
    if wallpaper_path not in package_builder:
        raise SystemExit(f"Arquivo do tema claro BRASIL não integrado ao pacote: {wallpaper_path}")
for photo_wallpaper_guard in (
    '"$ROOT/wallpapers/brasil-wallpaper-claro.jpg"',
    '"$ROOT/wallpapers/brasil-wallpaper-escuro.jpg"',
    '"$LIGHT_WALLPAPER_IMAGES/1920x1080.jpg"',
    '"$DARK_WALLPAPER_IMAGES/1920x1080.jpg"',
    'ln -s 1920x1080.jpg "$LIGHT_WALLPAPER_IMAGES/default-wallpaper"',
    'ln -s 1920x1080.jpg "$DARK_WALLPAPER_IMAGES/default-wallpaper"',
):
    if photo_wallpaper_guard not in package_builder:
        raise SystemExit(f"Wallpaper fotográfico não está integrado ao pacote: {photo_wallpaper_guard}")
wallpaper_sync = Path("build/brasil-wallpaper/sync-wallpaper.py").read_text()
if "LEGACY_WALLPAPER_STEMS" not in wallpaper_sync or 'target_dir / "1920x1080.jpg"' not in wallpaper_sync:
    raise SystemExit("O sincronizador deve migrar os wallpapers vetoriais antigos para os JPEGs fotográficos.")
if "BRASIL-Linux-Dark" not in wallpaper_test or "BrasilLinuxDark" not in wallpaper_test:
    raise SystemExit("A versão escura precisa ser validada pelo teste de pacote.");
if "test-build-brasil-packages.sh" not in Path("scripts/validate.sh").read_text() or "--auto desktop-plasma5-wallpaper" not in wallpaper_test:
    raise SystemExit("O construtor compartilhado e o ciclo de preferência manual/reversão do wallpaper devem ser testados.")
for release_guard in (
    'NAME="BRASIL Linux"',
    'PRETTY_NAME="BRASIL Linux (based on Debian GNU/Linux 13 Trixie)"',
    "ID=brasil",
    "ID_LIKE=debian",
    "BRASIL_BASE_ID=debian",
    "BRASIL_BASE_VERSION=13",
    "BRASIL_BASE_CODENAME=trixie",
):
    if release_guard not in release_metadata:
        raise SystemExit(f"Metadado de identidade BRASIL ausente: {release_guard}")
if "VERSION_ID=" in release_metadata:
    raise SystemExit("Não invente uma versão BRASIL enquanto a política de versões não estiver definida.")
if 'bash "$ROOT/scripts/build-brasil-packages.sh" "$BRASIL_PACKAGE_OUTPUT"' not in build_script:
    raise SystemExit("A ISO deve usar o construtor compartilhado dos pacotes BRASIL.")
for package_guard in (
    'if [[ "$package_name" == "brasil-t495-power-kde" ]]; then',
    'BRASIL_LIVE_PACKAGE_FILES+=("$package_file")',
    'if [[ "${#BRASIL_LIVE_PACKAGE_FILES[@]}" -ne 7 ]]; then',
    'cp "${BRASIL_LIVE_PACKAGE_FILES[@]}" config/packages.chroot/',
):
    if package_guard not in build_script:
        raise SystemExit(f"Seleção de pacotes da sessão XFCE incompleta: {package_guard}.")
if 'LIVE_BRASIL_APT_KEYRING="$LIVE_ROOT/usr/share/keyrings/brasil-linux-archive-keyring.gpg"' not in build_script:
    raise SystemExit("A ISO deve verificar o caminho padrão do chaveiro público APT.")
if 'cmp -s "$ROOT/build/apt/brasil-linux-archive-keyring.gpg" "$LIVE_BRASIL_APT_KEYRING"' not in build_script:
    raise SystemExit("A ISO deve garantir que o chaveiro instalado corresponde ao arquivo público versionado.")
for live_build_apt_guard in (
    "config/archives/brasil-linux.list.chroot",
    "signed-by=/usr/share/keyrings/brasil-linux-archive-keyring.gpg",
    "https://brasillinuxoficial.github.io/BRASIL-LINUX/",
):
    if live_build_apt_guard not in build_script:
        raise SystemExit(f"A fonte BRASIL APT assinada precisa estar disponível para o live-build: {live_build_apt_guard}")
if "trusted=yes" in build_script or "allow-insecure" in build_script or "apt-key" in build_script:
    raise SystemExit("A fonte BRASIL APT não pode usar confiança global ou repositório inseguro.")
if "Package: brasil-linux-archive-keyring" not in keyring_control:
    raise SystemExit("O pacote Debian de chaveiro público APT está ausente.")
if len(keyring_fingerprint) != 40 or any(c not in "0123456789ABCDEF" for c in keyring_fingerprint):
    raise SystemExit("A fingerprint pública APT deve conter exatamente 40 caracteres hexadecimais maiúsculos.")
if 'prepare_package brasil-linux-archive-keyring' not in package_builder or 'build_package "$APT_KEYRING_ROOT" brasil-linux-archive-keyring' not in package_builder:
    raise SystemExit("O construtor compartilhado deve empacotar o chaveiro público APT.")
if 'EXPECTED_FINGERPRINT="$(tr -d \'[:space:]\' <"$FINGERPRINT_FILE")"' not in package_builder or 'gpg --batch --show-keys --with-colons "$PUBLIC_KEYRING"' not in package_builder:
    raise SystemExit("O construtor deve verificar a fingerprint fixada antes de empacotar a chave.")
if "brasil-linux-archive-keyring" not in apt_repository_builder:
    raise SystemExit("O repositório APT deve publicar o pacote de chaveiro público.")
if "brasil-linux-archive-keyring" not in package_builder_test or "brasil-linux-archive-keyring" not in apt_repository_test:
    raise SystemExit("Os testes dos pacotes e do repositório devem incluir o chaveiro público.")
if 'PUBLIC_FINGERPRINT_FILE="$PUBLIC_DIR/brasil-linux-archive-keyring.fingerprint"' not in apt_key_bootstrap:
    raise SystemExit("A criação da chave deve produzir também o arquivo público de fingerprint.")
if 'build_package "$RELEASE_ROOT" brasil-release' not in package_builder:
    raise SystemExit("O construtor compartilhado deve gerar o pacote de identidade brasil-release.")
for migration_guard in (
    'install -m 0755 "$ROOT/scripts/brasil-kernel-migrate.sh" "$RELEASE_ROOT/usr/sbin/brasil-kernel-migrate"',
    'brasil-kernel-transition-cleanup.service',
    'linux-image-amd64',
):
    if migration_guard not in package_builder and migration_guard not in release_control:
        raise SystemExit(f"Pacote brasil-release não inclui a migração do kernel Debian: {migration_guard}")
kernel_migration = Path("scripts/brasil-kernel-migrate.sh").read_text()
kernel_migration_postinst = Path("build/brasil-release/postinst").read_text()
kernel_migration_unit = Path("build/brasil-release/brasil-kernel-transition-cleanup.service").read_text()
kernel_migration_test = Path("scripts/tests/test-kernel-migration.sh").read_text()
for migration_guard in (
    'linux-image-amd64',
    'linux-brasil-6.18',
    'brasil-linux-kernel-mok',
    '/etc/initramfs/post-update.d/brasil-grub-default',
    'expected_top="/boot/vmlinuz-$release"',
    'GRUB_TOP_LEVEL=',
    'initrd.img-$release',
    'multi-user.target.wants/brasil-kernel-transition-cleanup.service',
    '--no-auto-remove --no-download purge',
    'RUNNING_RELEASE" != "$expected_release"',
    '--delete "$MOK_CERT"',
):
    if migration_guard not in kernel_migration:
        raise SystemExit(f"Salvaguarda da migração do kernel ausente: {migration_guard}")
if 'brasil-kernel-migrate --stage' not in kernel_migration_postinst or 'DPKG_ROOT" = "/"' not in kernel_migration_postinst:
    raise SystemExit("O postinst deve preparar a migração somente no sistema instalado, nunca no rootfs de build.")
if 'ExecStart=/usr/sbin/brasil-kernel-migrate --cleanup' not in kernel_migration_unit or 'ConditionPathExists=/var/lib/brasil-linux/kernel-transition/pending-reboot' not in kernel_migration_unit:
    raise SystemExit("A unidade de limpeza do kernel deve executar somente quando houver reinicialização pendente.")
for migration_test_guard in (
    'BRASIL_KERNEL_MIGRATION_RUNNING_RELEASE="6.18.71-brasil"',
    'BRASIL_KERNEL_MIGRATION_RUNNING_RELEASE="$KERNEL_RELEASE"',
    '--remove-mok-key',
    'linux-image-amd64',
):
    if migration_test_guard not in kernel_migration_test:
        raise SystemExit(f"O teste de migração não cobre a salvaguarda necessária: {migration_test_guard}")
if 'sh "$ROOT/scripts/configure-brasil-live-os-release.sh" "$LIVE_ROOT"' not in build_script:
    raise SystemExit("A identidade BRASIL precisa ser aplicada ao os-release específico da mídia live.")
for diversion_guard in (
    "--package brasil-release --quiet --add --rename",
    "--divert /usr/lib/os-release.debian /usr/lib/os-release",
):
    if diversion_guard not in Path("build/brasil-release/preinst").read_text():
        raise SystemExit(f"Diversion de os-release incompleta: {diversion_guard}")
if "--package brasil-release --quiet --remove --rename" not in Path("build/brasil-release/postrm").read_text():
    raise SystemExit("A remoção do pacote brasil-release deve restaurar a identidade Debian original.")
if 'diversion_owner="$(dpkg-divert --root="$DPKG_ROOT" --listpackage /usr/lib/os-release)"' not in Path("build/brasil-release/preinst").read_text():
    raise SystemExit("O preinst do brasil-release deve detectar diversions já registradas para ser idempotente em upgrades.")
if "brasil-release)" not in Path("build/brasil-release/preinst").read_text():
    raise SystemExit("O preinst do brasil-release deve aceitar a diversion já pertencente ao próprio pacote.")
if 'rm -rf "$OUT/provenance/apt-sources-chroot"' not in build_script:
    raise SystemExit("A proveniência APT anterior precisa ser removida antes de copiar os sources atuais.")

workflow_text = Path(".github/workflows/iso-base.yml").read_text()
if 'mkdir -p "$OUTPUT_DIR/provenance"' not in workflow_text:
    raise SystemExit("O diretório de proveniência precisa existir antes do registro da execução.")
if workflow_text.index('mkdir -p "$OUTPUT_DIR/provenance"') > workflow_text.index('> "$OUTPUT_DIR/provenance/source-revision.txt"'):
    raise SystemExit("O arquivo source-revision não pode ser escrito antes de criar o diretório provenance.")

iso_workflow = Path(".github/workflows/iso-base.yml").read_text()
if '      - "scripts/qemu-screen-check.py"' in iso_workflow:
    raise SystemExit("Mudanças apenas no verificador host QEMU não devem reconstruir a ISO.")
for tls_guard in (
    "update-ca-certificates --fresh",
    "https://cloudfront.debian.net/debian-security/dists/trixie-security/InRelease",
    "-connect cloudfront.debian.net:443",
    "-servername cloudfront.debian.net",
    "-verify_return_error -showcerts",
    "APT::Update::Error-Mode=any",
):
    if tls_guard not in iso_workflow:
        raise SystemExit(f"Proteção/diagnóstico TLS ausente no workflow ISO: {tls_guard}")
if "https://security.debian.org/debian-security/" in iso_workflow or "http://cloudfront.debian.net/debian-security/" in iso_workflow:
    raise SystemExit("O diagnóstico do mirror de segurança deve permanecer no CloudFront HTTPS.")

for workflow_path in (".github/workflows/validate.yml", ".github/workflows/iso-base.yml"):
    workflow_text = Path(workflow_path).read_text()
    for line in workflow_text.splitlines():
        if "uses:" in line and "@" in line and not __import__("re").search(r"@[0-9a-f]{40}$", line.strip()):
            raise SystemExit(f"Action não fixada por SHA completo em {workflow_path}: {line.strip()}")

t495_audit = Path("scripts/blackstar-t495-audit.sh").read_text()
t495_cpu_report = Path("scripts/blackstar-t495-cpufreq-report.py").read_text()
t495_power = Path("scripts/blackstar-t495-power.py").read_text()
t495_power_desktop = Path("build/brasil-t495-power/desktop/blackstar-t495-power.desktop").read_text()
if "blackstar-t495-cpufreq-report.py" not in t495_audit:
    raise SystemExit("Auditoria T495 não chama o diagnóstico CPUFreq somente de leitura.")
for cpu_report_guard in (
    'def render_report(sysfs_root: Path = Path("/sys"))',
    '"devices/system/cpu/cpufreq/boost"',
    '"devices/system/cpu/amd_pstate/status"',
    '"firmware/acpi/platform_profile"',
    '"scaling_max_freq"',
    '"scaling_cur_freq"',
    "not guaranteed to equal the instantaneous hardware clock",
):
    if cpu_report_guard not in t495_cpu_report:
        raise SystemExit(f"Diagnóstico CPUFreq T495 incompleto: {cpu_report_guard}")
for forbidden_cpu_write in (".write_text(", "os.open(", "subprocess.run(", "subprocess.Popen("):
    if forbidden_cpu_write in t495_cpu_report:
        raise SystemExit(f"Diagnóstico CPUFreq deve ser somente leitura: {forbidden_cpu_write}")

for power_guard in (
    'TARGET_PRODUCT = re.compile(r"^20N[JK]"',
    'GPU_VENDOR = "0x1002"',
    'GPU_DEVICE = "0x15d8"',
    'driver != "amdgpu"',
    '["list-actions"]',
    '["configure-action", PPD_ACTION, verb]',
    'Path("/sys")',
):
    if power_guard not in t495_power:
        raise SystemExit(f"Detecção/controle AMDGPU DPM do T495 incompleto: {power_guard}")
for forbidden_write in (".write_text(", "os.open(", "Path('/sys"):
    if forbidden_write in t495_power:
        raise SystemExit(f"O utilitário T495 não deve escrever diretamente no sysfs: {forbidden_write}")
if "Exec=/usr/libexec/brasil-t495-power" not in t495_power_desktop:
    raise SystemExit("Atalho de energia AMDGPU do T495 não está integrado corretamente.")
t495_power_service = Path("build/brasil-t495-power/systemd/brasil-t495-amdgpu-dpm-default.service").read_text()
for service_guard in (
    "Wants=power-profiles-daemon.service",
    "After=power-profiles-daemon.service",
    "ConditionPathExists=!/var/lib/brasil-linux/t495-amdgpu-dpm-default-applied",
    "ExecStart=/usr/libexec/brasil-t495-power --enable-default-if-eligible",
    "WantedBy=graphical.target",
):
    if service_guard not in t495_power_service:
        raise SystemExit(f"Serviço do padrão de energia T495 incompleto: {service_guard}")
if "WantedBy=multi-user.target" in t495_power_service:
    raise SystemExit("O serviço de energia T495 não pode ser habilitado em multi-user.target: isso cria ciclo com power-profiles-daemon.")
for firstboot_guard in (
    'def enable_default_if_eligible(',
    'marker = state_dir / "t495-amdgpu-dpm-default-applied"',
    'configure_action(True, runner=runner)',
    'result == "unsupported"',
    'result == "already-applied"',
    'live_marker: Path = Path("/run/live/medium")',
    'if live_marker.exists():',
    'return "live-session"',
):
    if firstboot_guard not in t495_power:
        raise SystemExit(f"Aplicação única do padrão Radeon T495 ausente: {firstboot_guard}")
if 'build_package "$T495_ROOT" brasil-t495-power' not in package_builder:
    raise SystemExit("O construtor compartilhado não gera o pacote Debian de energia AMDGPU do T495.")
for apt_repo_guard in (
    "apt-ftparchive packages pool/main",
    'apt-ftparchive -c "$RELEASE_CONFIG" release dists/trixie',
    "--clearsign --output",
    "--detach-sign --output",
    "gpgv --keyring",
    "SHA256SUMS",
    'Architectures "amd64";',
    'Components "main";',
    'Signed-By',
):
    if apt_repo_guard not in apt_repository_builder:
        raise SystemExit(f"Construtor do repositório APT incompleto: {apt_repo_guard}")
for key_guard in (
    "rsa3072 sign 3y",
    'BASE_DIR="${HOME:?HOME não definido}/.local/share/brasil-linux-apt-signing"',
    'chmod 0600 "$PRIVATE_EXPORT"',
    'chmod 0644 "$PUBLIC_KEY"',
):
    if key_guard not in apt_key_bootstrap:
        raise SystemExit(f"Inicialização segura da chave APT incompleta: {key_guard}")
for t495_package_guard in (
    '"$ROOT/build/brasil-t495-power/control"',
    '"$ROOT/build/brasil-t495-power/postinst"',
    '"$ROOT/build/brasil-t495-power/prerm"',
    '"$ROOT/build/brasil-t495-power/postrm"',
    '"$ROOT/scripts/blackstar-t495-power.py"',
    '"$ROOT/build/brasil-t495-power/systemd/brasil-t495-amdgpu-dpm-default.service"',
    '"$ROOT/build/brasil-t495-power/desktop/blackstar-t495-power.desktop"',
):
    if t495_package_guard not in package_builder:
        raise SystemExit(f"Pacote T495 não inclui componente obrigatório: {t495_package_guard}")

bluez_obex_control = Path("build/brasil-bluez-obex-policy/control").read_text()
bluez_obex_wrapper = Path("build/brasil-bluez-obex-policy/brasil-bluez-obexd").read_text()
bluez_obex_refresh = Path("build/brasil-bluez-obex-policy/brasil-bluez-obex-policy-refresh").read_text()
bluez_obex_dropin = Path("build/brasil-bluez-obex-policy/systemd/user/obex.service.d/10-brasil-bluez-obex-policy.conf").read_text()
bluez_obex_desktop = Path("build/brasil-bluez-obex-policy/brasil-bluez-obex-policy.desktop").read_text()
bluez_obex_doc = Path("docs/BLUEZ-OBEX.md").read_text()
for guard in (
    "Package: brasil-bluez-obex-policy",
    "Version: 1.0.0",
    "Architecture: all",
    "Depends: bluez-obexd (>= 5.82), systemd",
):
    if guard not in bluez_obex_control:
        raise SystemExit(f"Metadado do pacote de compatibilidade OBEX ausente: {guard}")
bluez_obex_dependencies = next(
    (line.partition(":")[2].strip() for line in bluez_obex_control.splitlines() if line.startswith("Depends:")),
    "",
)
if not bluez_obex_dependencies or any(
    term in bluez_obex_dependencies.casefold()
    for term in ("evolution-data-server", "gnome", "blueman")
):
    raise SystemExit("O pacote de compatibilidade OBEX não pode introduzir dependências GNOME/Evolution.")
for wrapper_guard in (
    'OBEXD="/usr/libexec/bluetooth/obexd"',
    'dpkg --compare-versions "$BLUEZ_VERSION" ge "5.88"',
    'exec "$OBEXD" -P pbap,irmc "$@"',
    'exec "$OBEXD" "$@"',
):
    if wrapper_guard not in bluez_obex_wrapper:
        raise SystemExit(f"Fallback version-aware BlueZ OBEX incompleto: {wrapper_guard}")
for dropin_guard in (
    "ExecStart=",
    "ExecStart=/usr/libexec/brasil-bluez-obexd",
):
    if dropin_guard not in bluez_obex_dropin:
        raise SystemExit(f"Drop-in do serviço OBEX incompleto: {dropin_guard}")
for refresh_guard in (
    "systemctl --user daemon-reload",
    "systemctl --user is-active --quiet obex.service",
    "systemctl --user try-restart obex.service",
    "bluez-obex-policy-version",
):
    if refresh_guard not in bluez_obex_refresh:
        raise SystemExit(f"Refresh seguro da unidade OBEX de usuário incompleto: {refresh_guard}")
if "OnlyShowIn=XFCE;" not in bluez_obex_desktop or "NoDisplay=true" not in bluez_obex_desktop:
    raise SystemExit("O refresh OBEX deve permanecer oculto e restrito à sessão XFCE.")
if "brasil-bluez-obex-policy" not in package_builder or "brasil-bluez-obex-policy" not in apt_repository_builder:
    raise SystemExit("O pacote OBEX precisa ser gerado e publicado no repositório APT.")
if "brasil-bluez-obex-policy" not in package_builder_test or "brasil-bluez-obex-policy" not in apt_repository_test:
    raise SystemExit("Os testes de pacotes e do repositório APT devem incluir o pacote OBEX.")
if "PBAP phonebook" not in bluez_obex_doc or "Evolution" not in bluez_obex_doc:
    raise SystemExit("A documentação OBEX precisa declarar a limitação de agenda/contatos e a ausência de Evolution.")
if 'build_package "$OBEX_ROOT" brasil-bluez-obex-policy' not in package_builder:
    raise SystemExit("O construtor compartilhado deve gerar o pacote de política OBEX Bluetooth.")

for required_guard in (
    "umask 077",
    "set -o noclobber",
    '[[ -L "$REPORT" ]]',
    "blackstar-redact.py",
    'tee "/proc/$BASHPID/fd/$REPORT_FD"',
    'basename "$REPORT"',
    'BLACKSTAR_REDACT_HOSTNAME',
):
    if required_guard not in t495_audit:
        raise SystemExit(f"Proteção de privacidade T495 ausente: {required_guard}")
for unsafe in ('exec > >(tee "$REPORT")', 'touch "$REPORT"', 'REPORT="/tmp/'):
    if unsafe in t495_audit:
        raise SystemExit(f"Escrita insegura de relatório T495 detectada: {unsafe}")
iso_workflow = Path(".github/workflows/iso-base.yml").read_text()
for installer_workflow_guard in (
    "reuse_iso_run_id:",
    "name: brasil-linux-calamares-amd64-experimental",
    "path: build-output-calamares",
    "installer_profile=calamares",
    "qemu_diagnostic=false",
    "boot_test uefi",
):
    if installer_workflow_guard not in iso_workflow:
        raise SystemExit(f"Build único com Calamares ou teste UEFI ausente: {installer_workflow_guard}")
for removed_iso_variant in (
    "installer_profile:",
    "qemu_diagnostic:",
    "BLACKSTAR_INSTALLER_PROFILE",
    "BLACKSTAR_QEMU_DIAGNOSTIC",
    "build-output-qemu-diagnostic",
    "calamares-qemu-diagnostic-amd64",
    "boot_test bios",
    "boot_test uefi-secure",
):
    if removed_iso_variant in iso_workflow:
        raise SystemExit(f"Workflow ainda possui variante/build paralela: {removed_iso_variant}")
if "pull_request:" in iso_workflow:
    raise SystemExit("Build privilegiado da ISO não pode executar em pull_request.")
menu_detection = 'if python3 "$GITHUB_WORKSPACE/build-output-calamares/qemu-validation-source/scripts/qemu_live_menu_entry.py" --menu-visible "$menu_ocr"; then'
menu_detection_index = iso_workflow.find(menu_detection)
menu_parser_index = iso_workflow.find('target_row="$(python3 "$GITHUB_WORKSPACE/build-output-calamares/qemu-validation-source/scripts/qemu_live_menu_entry.py" "$menu_ocr")"')
menu_key_index = iso_workflow.find("if ! send_menu_selection; then")
menu_sender_index = iso_workflow.find("send_menu_selection() {")
if 'if grep -Eqi \'l?ive system\' "$menu_ocr"; then' in iso_workflow:
    raise SystemExit("A confirmação do menu GRUB não pode depender de uma frase rígida do OCR.")
if menu_detection_index < 0 or menu_parser_index < menu_detection_index or menu_key_index < menu_parser_index:
    raise SystemExit("A entrada padrão Live do Debian deve ser identificada por OCR antes de enviar teclas ao menu.")
menu_visibility_guard = 'python3 "$GITHUB_WORKSPACE/build-output-calamares/qemu-validation-source/scripts/qemu_live_menu_entry.py" --menu-visible "$post_ocr"'
menu_visibility_index = iso_workflow.find(menu_visibility_guard)
if menu_visibility_index < menu_key_index:
    raise SystemExit("A saída do menu deve ser detectada pelas opções visíveis, depois do envio das teclas.")
if "if ! grep -Eqi 'enter: boot|cmd-line' \"$post_ocr\"; then" in iso_workflow:
    raise SystemExit("O rodapé de ajuda do GRUB não pode ser usado como prova de menu ativo.")
menu_sender_end = iso_workflow.find("\n              }", menu_sender_index)
menu_sender = iso_workflow[menu_sender_index:menu_sender_end]
if menu_sender.count("nc -U") != 1 or "sendkey home 250" not in menu_sender or "sendkey down 250" not in menu_sender or "sendkey ret 500" not in menu_sender:
    raise SystemExit("Home, Down e Enter devem ser enviados em uma única conexão persistente ao monitor QEMU.")
if "BLACKSTAR_QEMU_XFCE_SESSION_READY" not in iso_workflow:
    raise SystemExit("Readiness QEMU diagnóstico precisa do marcador de sessão XFCE via serial.")
if "visible" not in iso_workflow or "--minimum-visible-ratio 0.01" not in iso_workflow:
    raise SystemExit("A verificação de conteúdo VGA não pode ser relaxada.")
if "The standard production ISO is intentionally uninstrumented" in iso_workflow or "observational only" in iso_workflow:
    raise SystemExit("Nenhum boot QEMU sem marcador pode ser tratado como aprovação observacional.")
if "exit 0" in iso_workflow[iso_workflow.find("INCONCLUSIVE_NO_READINESS_MARKER"):iso_workflow.find("      - name: Upload boot-test logs")]:
    raise SystemExit("Um boot inconclusivo nunca pode terminar com sucesso no gate QEMU.")


vm_job_start = iso_workflow.find("\n  validate-vm:\n")
if vm_job_start < 0:
    raise SystemExit("QEMU validate-vm job is missing.")
vm_job = iso_workflow[vm_job_start:]
boot_policy_start = iso_workflow.find("          failures=0", vm_job_start)
boot_policy_end = iso_workflow.find("      - name: Upload boot-test logs", boot_policy_start)
if min(boot_policy_start, boot_policy_end) < 0:
    raise SystemExit("O bloco de política de boot QEMU está incompleto.")
single_boot = iso_workflow[boot_policy_start:boot_policy_end]
if single_boot.count("boot_test uefi ") != 1 or "boot_test bios" in single_boot or "boot_test uefi-secure" in single_boot:
    raise SystemExit("O workflow deve executar exatamente um único boot UEFI da ISO Calamares.")

helper_verification_step = vm_job.find("      - name: Verify source-matched QEMU validation helpers\\n")
reuse_validation_step = vm_job.find("      - name: Validate optional existing ISO run selection\\n")
download_step = vm_job.find("      - name: Download ISO artifact from build job\\n")
reuse_download_step = vm_job.find("      - name: Download previously built Calamares ISO without rebuilding\\n")
if min(helper_verification_step, reuse_validation_step, download_step, reuse_download_step) < 0 or not reuse_validation_step < download_step < reuse_download_step < helper_verification_step:
    raise SystemExit("QEMU must validate the optional run ID, download exactly one ISO artifact, then verify its bundled QEMU helpers.")
if "actions/checkout@" in vm_job or "Checkout QEMU validation source" in vm_job:
    raise SystemExit("The privileged QEMU job must not checkout a ref supplied by a workflow_run event.")
if "if: env.REUSE_ISO_RUN_ID == ''" not in vm_job[download_step:reuse_download_step]:
    raise SystemExit("The normal same-run ISO download must be skipped when reusing an existing artifact.")
reuse_download_block = vm_job[reuse_download_step:helper_verification_step]
for reuse_guard in (
    "if: env.REUSE_ISO_RUN_ID != ''",
    "name: brasil-linux-calamares-amd64-experimental",
    "repository: ${{ github.repository }}",
    "run-id: ${{ env.REUSE_ISO_RUN_ID }}",
    "github-token: ${{ secrets.GITHUB_TOKEN }}",
):
    if reuse_guard not in reuse_download_block:
        raise SystemExit(f"Existing ISO artifact reuse is incomplete: {reuse_guard}")
if "REUSE_ISO_RUN_ID:" not in vm_job or "actions: read" not in iso_workflow:
    raise SystemExit("Existing ISO reuse requires a workflow input and read-only Actions permission.")
if "reuse_iso_run_id:" not in iso_workflow or "github.event.inputs.reuse_iso_run_id" not in iso_workflow:
    raise SystemExit("Manual recheck input is not wired to the build/validation job conditions.")
if "brasil-linux-iso-${{ github.ref }}-${{ github.event.inputs.reuse_iso_run_id || 'build' }}" not in iso_workflow:
    raise SystemExit("Artifact rechecks must not cancel a normal ISO build through the concurrency group.")
helper_verify_block = vm_job[helper_verification_step:vm_job.find("      - name: Verify ISO checksum and artifact provenance\\n", helper_verification_step)]
for helper_guard in (
    'source_dir="build-output-calamares/qemu-validation-source"',
    'test -s "$source_dir/scripts/qemu-screen-check.py"',
    'test -s "$source_dir/scripts/qemu_live_menu_entry.py"',
    'sha256sum --check --strict SHA256SUMS',
    'helper_commit="$(sed -n \'s/^commit=//p\' "$source_dir/source-revision.txt")"',
    '[[ ! "$iso_commit" =~ ^[0-9a-f]{40}$ || "$helper_commit" != "$iso_commit" ]]',
):
    if helper_guard not in helper_verify_block:
        raise SystemExit(f"Source-matched QEMU helper integrity check is incomplete: {helper_guard}")
checksum_step = vm_job.find("      - name: Verify ISO checksum and artifact provenance\\n")
if checksum_step < helper_verification_step:
    raise SystemExit("Source-matched QEMU helpers must be verified after downloading the artifact.")
checksum_end_step = vm_job.find("      - name: Install only QEMU boot-test dependencies\\n", checksum_step)
if checksum_end_step < checksum_step:
    raise SystemExit("The ISO integrity check must precede QEMU dependency installation.")
checksum_block = vm_job[checksum_step:checksum_end_step]
if "        if: env.REUSE_ISO_RUN_ID != ''" in checksum_block:
    raise SystemExit("ISO checksum/provenance verification must run for both newly built and reused artifacts.")
for integrity_guard in (
    "sha256sum --check --strict SHA256SUMS",
    'grep -Fxq "run_id=$REUSE_ISO_RUN_ID" provenance/source-revision.txt',
    'grep -Fxq "run_id=$GITHUB_RUN_ID" provenance/source-revision.txt',
    'grep -Fxq "commit=$EXPECTED_SOURCE_SHA" provenance/source-revision.txt',
    "grep -Fxq 'ref=refs/heads/main' provenance/source-revision.txt",
    "grep -Fxq 'installer_profile=calamares' provenance/source-revision.txt',
    "grep -Fxq 'qemu_diagnostic=false' provenance/source-revision.txt",
):
    if integrity_guard not in checksum_block:
        raise SystemExit(f"ISO integrity/provenance validation is incomplete: {integrity_guard}")

screen_checker = Path("scripts/qemu-screen-check.py").read_text()
for screen_check_guard in ("P6", "minimum_visible_ratio", "minimum_center_visible_ratio", "center_visible_ratio", "visible_pixels", "visible_ratio"):
    if screen_check_guard not in screen_checker:
        raise SystemExit(f"QEMU visible-screen checker is incomplete: {screen_check_guard}")
for qemu_screen_guard in (
    "timeout-minutes: 25",
    "timeout-minutes: 35",
    "timeout 10s nc -U -w 5",
    "qemu-screen-check.py",
    "XFCE_SESSION_MARKER_NO_VISIBLE_VGA",
    "XFCE_SESSION_REACHED_SERIAL_VISIBLE_VGA",
    "for i in $(seq 1 48); do",
    "sendkey shift",
):
    if qemu_screen_guard not in iso_workflow:
        raise SystemExit(f"QEMU visible-screen/timeout guard missing: {qemu_screen_guard}")

for boot_guard in (
    "boot_test uefi ",
    "-machine q35,smm=on,accel=tcg",
    "-global driver=cfi.pflash01,property=secure,value=on",
    "OVMF_CODE_4M.secboot.fd",
    "OVMF_VARS_4M.ms.fd",
    "SecureBoot enabled",
    "-vga std",
    "select_debian_live_menu_entry",
    '--menu-visible "$menu_ocr"',
    '--menu-visible "$final_ocr"',
    "qemu_live_menu_entry.py",
    "send_menu_selection() {",
    "sendkey home 250",
    "sendkey down 250",
    "sendkey ret 500",
    'tee "$menu_key_input_log"',
    "timeout 15s nc -U -w 3",
    "LIVE_MENU_SELECTION_FAILED",
    "--menu-visible",
    "XFCE_SESSION_REACHED_SERIAL",
    "no Enter was sent",
):
    if boot_guard not in iso_workflow:
        raise SystemExit(f"Smoke test UEFI único ausente no workflow ISO: {boot_guard}")
for removed_iso_inspection in ("sbverify --list", "unsquashfs", "mtools"):
    if removed_iso_inspection in iso_workflow:
        raise SystemExit(f"Inspeção automatizada da ISO deveria ser manual: {removed_iso_inspection}")


iso_build_workflow = Path(".github/workflows/iso-base.yml").read_text()
iso_build_script = Path("scripts/build-base-iso.sh").read_text()
debian_kernel_test = Path("scripts/tests/test-debian-kernel-policy.sh").read_text()
apt_workflow = Path(".github/workflows/publish-brasil-apt.yml").read_text()
for package_manifest in ("build/packages/base-live.list.chroot", "build/packages/target-common.list"):
    manifest = Path(package_manifest).read_text()
    if "linux-image-amd64" not in manifest:
        raise SystemExit(f"O kernel Debian linux-image-amd64 precisa estar em {package_manifest}.")
    for obsolete_package in ("linux-brasil-6.18", "brasil-linux-kernel-mok"):
        if obsolete_package in manifest:
            raise SystemExit(f"Pacote obsoleto de kernel próprio presente em {package_manifest}: {obsolete_package}")
for old_kernel_reference in (
    "linux-brasil-6.18",
    "brasil-linux-kernel-mok",
    "KERNEL_MOK_SIGNING_PEM",
    "KERNEL_MOK_PASSPHRASE",
    "build-upstream-kernel-deb.sh",
    "publish-upstream-kernel-apt.yml",
):
    for path in (
        ".github/workflows/iso-base.yml",
        ".github/workflows/publish-brasil-apt.yml",
        "scripts/build-base-iso.sh",
        "scripts/build-apt-repository.sh",
        "build/packages/base-live.list.chroot",
        "build/packages/target-common.list",
    ):
        if old_kernel_reference in Path(path).read_text():
            raise SystemExit(f"Referência ao kernel próprio ainda ativa em {path}: {old_kernel_reference}")
for required_apt_guard in (
    "APT_REPO_SIGNING_PRIVATE_KEY",
    "APT_REPO_SIGNING_PASSPHRASE",
    "APT_REPO_SIGNING_FINGERPRINT",
    "scripts/build-brasil-packages.sh",
    "scripts/build-apt-repository.sh",
    "actions/upload-pages-artifact@",
    "actions/deploy-pages@",
    "pages: write",
    "id-token: write",
):
    if required_apt_guard not in apt_workflow:
        raise SystemExit(f"Publicação APT BRASIL incompleta: {required_apt_guard}")
for forbidden_apt_guard in ("KERNEL_MOK", "build-upstream-kernel-deb.sh", "kernel.org", "linux-brasil-6.18"):
    if forbidden_apt_guard in apt_workflow:
        raise SystemExit(f"Publicação APT ainda depende do kernel próprio: {forbidden_apt_guard}")
kernel_apt_origin_hook = Path("build/hooks/9900-verify-brasil-xfce-apt-origin.hook.chroot").read_text()
for kernel_origin_guard in (
    "apt-cache policy brasil-xfce-branding",
    "https://brasillinuxoficial.github.io/BRASIL-LINUX",
    'XFCE_POLICY_FILE="$POLICY_DIR/xfce-branding-apt-policy.txt"',
):
    if kernel_origin_guard not in kernel_apt_origin_hook:
        raise SystemExit(f"Hook de origem APT do branding XFCE incompleto: {kernel_origin_guard}")
if "linux-brasil-6.18" in kernel_apt_origin_hook or "brasil-linux-kernel-mok" in kernel_apt_origin_hook:
    raise SystemExit("O hook APT não deve consultar ou validar kernel próprio/MOK.")
hook_copy_position = iso_build_script.find('install -m 0755 "$ROOT/build/hooks/9900-verify-brasil-xfce-apt-origin.hook.chroot"')
first_live_chroot_position = iso_build_script.find("\nlb chroot")
if hook_copy_position < 0 or first_live_chroot_position < 0 or hook_copy_position > first_live_chroot_position:
    raise SystemExit("O hook APT do branding deve ser instalado antes da primeira fase chroot.")
if "linux-image-amd64" not in iso_build_script:
    raise SystemExit("O builder da ISO precisa conferir o metapacote de kernel Debian.")
if "BUILD_DEBIAN_KERNEL_INITRAMFS=" not in iso_build_script or "initrd.img-$BUILD_DEBIAN_KERNEL_RELEASE" not in iso_build_script:
    raise SystemExit("O builder deve exigir initramfs correspondente ao kernel Debian.")
if "BLACKSTAR_QEMU_XFCE_SESSION_READY kernel=%s" not in Path("scripts/configure-qemu-diagnostic-readiness.sh").read_text():
    raise SystemExit("O marcador de prontidão QEMU deve registrar o kernel realmente iniciado.")
if "BLACKSTAR_QEMU_XFCE_SESSION_READY kernel=[^[:space:]]+-amd64" not in iso_build_workflow or "WRONG_LIVE_KERNEL_BOOTED" not in iso_build_workflow:
    raise SystemExit("O smoke UEFI precisa confirmar que o kernel Debian foi iniciado.")
if "SECURE_BOOT_NOT_ACTIVE" not in iso_build_workflow or "SecureBoot enabled" not in iso_build_workflow:
    raise SystemExit("O smoke UEFI precisa falhar quando Secure Boot não estiver ativo.")
if "Publish BRASIL Linux APT repository" not in iso_build_workflow or "workflow_run:" not in iso_build_workflow:
    raise SystemExit("A ISO deve aguardar a publicação APT dos pacotes BRASIL quando necessário.")
if "linux-image-amd64" not in debian_kernel_test or "linux-brasil-6.18" not in debian_kernel_test:
    raise SystemExit("O teste de política Debian deve exigir o kernel oficial e rejeitar o kernel próprio.")
for obsolete_kernel_file in (
    ".github/workflows/publish-upstream-kernel-apt.yml",
    "scripts/build-upstream-kernel-deb.sh",
    "scripts/brasil-linux-kernel-mok-assistant.sh",
    "scripts/brasil-linux-kernel-mok-root.sh",
    "scripts/brasil-linux-kernel-grub-default.sh",
    "scripts/create-kernel-mok-key.sh",
    "scripts/tests/test-kernel-grub-default.sh",
    "scripts/tests/test-kernel-mok-assistant.sh",
    "scripts/tests/test-upstream-kernel-policy.sh",
    "docs/UPSTREAM-KERNEL.md",
):
    if Path(obsolete_kernel_file).exists():
        raise SystemExit(f"Arquivo obsoleto de kernel próprio ainda existe: {obsolete_kernel_file}")
for forbidden_zabbly_reference in ("zabbly", "ZABBLY", "kernel-artifacts", "prepare-signed-kernel"):
    if forbidden_zabbly_reference in iso_build_workflow:
        raise SystemExit(f"Obsolete Zabbly preparation remains in ISO workflow: {forbidden_zabbly_reference}")
    if forbidden_zabbly_reference in iso_build_script:
        raise SystemExit(f"Obsolete Zabbly bundle remains in ISO builder: {forbidden_zabbly_reference}")
if "linux-image-amd64" not in Path("build/packages/base-live.list.chroot").read_text():
    raise SystemExit("O kernel Debian oficial deve estar incluído na sessão Live.")
if "linux-image-amd64" not in Path("build/packages/target-common.list").read_text():
    raise SystemExit("O kernel Debian oficial deve estar incluído no sistema instalado.")
keyring_install_position = iso_build_script.find('install -D -m 0644 "$BRASIL_APT_KEYRING"')
first_live_chroot_apt_position = iso_build_script.find("\nlb chroot")
if keyring_install_position < 0 or first_live_chroot_apt_position < 0 or keyring_install_position > first_live_chroot_apt_position:
    raise SystemExit("O chaveiro APT BRASIL assinado precisa ser instalado antes da primeira atualização APT no chroot.")
if 'config/includes.chroot_before_packages/usr/share/keyrings/brasil-linux-archive-keyring.gpg' in iso_build_script:
    raise SystemExit("O chaveiro APT BRASIL não pode depender de includes.chroot_before_packages tardio.")
if "BLACKSTAR_QEMU_XFCE_SESSION_READY kernel=%s" not in Path("scripts/configure-qemu-diagnostic-readiness.sh").read_text():
    raise SystemExit("O marcador de prontidão QEMU deve registrar o kernel realmente iniciado.")
if "BLACKSTAR_QEMU_XFCE_SESSION_READY kernel=[^[:space:]]+-amd64" not in iso_build_workflow or "WRONG_LIVE_KERNEL_BOOTED" not in iso_build_workflow:
    raise SystemExit("O smoke UEFI deve verificar que o kernel Debian foi iniciado.")
if "SECURE_BOOT_NOT_ACTIVE" not in iso_build_workflow or "SecureBoot enabled" not in iso_build_workflow:
    raise SystemExit("O smoke UEFI deve falhar quando Secure Boot não estiver ativo.")
if "brasil-linux.sources" not in iso_build_script or "debian.sources" not in iso_build_script:
    raise SystemExit("O sistema Live e o sistema instalado devem conter ambas as fontes APT assinadas.")
for obsolete_zabbly_path in (
    ".github/workflows/sign-zabbly-kernel.yml",
    "docs/ZABBLY-KERNEL.md",
    "scripts/sign-zabbly-kernel.sh",
    "scripts/prepare-zabbly-kernel-iso-bundle.sh",
    "scripts/tests/test-zabbly-iso-integration.sh",
):
    if Path(obsolete_zabbly_path).exists():
        raise SystemExit(f"Obsolete Zabbly file still exists: {obsolete_zabbly_path}")
if Path(".github/workflows/build-vanilla-kernel.yml").exists():
    raise SystemExit("O workflow vanilla removido ainda está presente.")
if Path("scripts/build-vanilla-kernel.sh").exists():
    raise SystemExit("O script de compilação vanilla removido ainda está presente.")
if Path("docs/VANILLA-KERNEL-BUILD.md").exists():
    raise SystemExit("A documentação do compilador vanilla removida ainda está presente.")

print("Validação estrutural, identidade BRASIL, privacidade, mirrors HTTPS, APT estrito, Actions fixadas, firmware multi-vendor, XFCE, auditorias e relator de bugs aprovados.")
PY

bash scripts/tests/test-brasil-release-package.sh
bash scripts/tests/test-kernel-migration.sh
bash scripts/tests/test-build-brasil-packages.sh
bash scripts/tests/test-bluez-obex-policy.sh
bash scripts/tests/test-build-apt-diagnostics-cleanup.sh
bash scripts/tests/test-build-apt-repository.sh
bash scripts/tests/test-brasil-wallpaper-package.sh
bash scripts/tests/test-xfce-branding-package.sh
bash scripts/tests/test-brasil-windows-compat.sh
python3 scripts/tests/test-brasil-start-menu.py
python3 scripts/tests/test-xfwm-theme-generator.py
bash scripts/tests/test-brasil-theme-selector.sh
bash scripts/tests/test-xfce-branding-migration.sh
bash scripts/tests/test-live-user-branding.sh
bash scripts/tests/test-calamares-desktop-profiles.sh
python3 scripts/tests/test-xfce-offline-iso.py
bash scripts/tests/test-privacy-redaction.sh
bash scripts/tests/test-t495-audit-privacy.sh
bash scripts/tests/test-t495-dolby-detect.sh
bash scripts/tests/test-bug-report.sh
python3 scripts/tests/test-bug-report-zenity.py
bash scripts/tests/test-installer-profile.sh
bash scripts/tests/test-system-defaults.sh
bash scripts/tests/test-apparmor-policy.sh
bash scripts/tests/test-installer-apt-sources.sh
bash scripts/tests/test-security-auto-updates.sh
bash scripts/tests/test-calamares-helper-diversion.sh
bash scripts/tests/test-calamares-secure-boot.sh
bash scripts/tests/test-qemu-diagnostic-readiness.sh
bash scripts/tests/test-firmware-manifest.sh
bash scripts/tests/test-video-acceleration-manifest.sh
bash scripts/tests/test-xfce-apt-origin.sh
bash scripts/tests/test-iso-after-apt-routing.sh
bash scripts/tests/test-flatpak-flathub.sh
bash scripts/tests/test-fwupd-package.sh
bash scripts/tests/test-gnome-software-store.sh
bash scripts/tests/test-ptbr-localization.sh
bash scripts/tests/test-nvidia-driver-policy.sh
bash scripts/tests/test-debian-kernel-policy.sh
python3 scripts/tests/test-nvidia-gpu-report.py
python3 scripts/tests/test-t495-power.py
python3 scripts/tests/test-t495-cpufreq-report.py
bash scripts/tests/test-t495-power-package.sh

python3 scripts/tests/test-qemu-screen-check.py
python3 scripts/tests/test-qemu-live-menu-entry.py
bash scripts/blackstar-apply-profile.sh universal
bash scripts/blackstar-apply-profile.sh performance
