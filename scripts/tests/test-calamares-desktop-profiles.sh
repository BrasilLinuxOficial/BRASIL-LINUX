#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

fail() {
    echo "ERRO: $*" >&2
    exit 1
}
for command in bash python3 grep find sha256sum; do
    command -v "$command" >/dev/null 2>&1 || fail "Comando ausente: $command"
done

ROOTFS="$TMP/rootfs"
MODULES="$ROOTFS/etc/calamares/modules"
MODULES_LIB="$ROOTFS/usr/lib/x86_64-linux-gnu/calamares/modules"
CONFIG_DIR="$ROOT/build/installer"
mkdir -p "$MODULES" "$MODULES_LIB"/{shellprocess,unpackfs,packages}
for module in shellprocess unpackfs packages; do : >"$MODULES_LIB/$module/module.desc"; done

cat >"$ROOTFS/etc/calamares/settings.conf" <<'EOF'
---
modules-search: [ local, /usr/lib/calamares/modules ]
sequence:
- show:
  - welcome
  - locale
  - keyboard
  - partition
  - users
  - summary
- exec:
  - partition
  - mount
  - unpackfs
  - machineid
  - locale
  - keyboard
  - localecfg
  - fstab
  - initcpiocfg
  - initcpio
  - users
  - displaymanager
  - networkcfg
  - hwclock
  - services-systemd
  - initramfs
  - bootloader
  - umount
- show:
  - finished
dont-chroot: false
oem-setup: false
EOF

cat >"$MODULES/packages.conf" <<'EOF'
backend: apt
operations:
  - remove:
      - live-boot
      - live-config
      - calamares
      - calamares-settings-debian
EOF

bash "$ROOT/scripts/configure-calamares-desktop-profiles.sh" "$ROOTFS" "$CONFIG_DIR"
BEFORE="$(sha256sum "$ROOTFS/etc/calamares/settings.conf" "$MODULES/packages.conf" | sha256sum | awk '{print $1}')"
bash "$ROOT/scripts/configure-calamares-desktop-profiles.sh" "$ROOTFS" "$CONFIG_DIR"
AFTER="$(sha256sum "$ROOTFS/etc/calamares/settings.conf" "$MODULES/packages.conf" | sha256sum | awk '{print $1}')"
[[ "$BEFORE" == "$AFTER" ]] || fail "Configuração Calamares não idempotente."

SETTINGS="$ROOTFS/etc/calamares/settings.conf"
PACKAGES_CONF="$MODULES/packages.conf"
PREPARE_CONF="$MODULES/prepare-target.conf"
CLEANUP_CONF="$MODULES/cleanup-target.conf"
SECURITY_CONF="$MODULES/security-updates.conf"
UNPACK_CONF="$MODULES/unpackfs.conf"
for file in "$SETTINGS" "$PACKAGES_CONF" "$PREPARE_CONF" "$CLEANUP_CONF" "$SECURITY_CONF" "$UNPACK_CONF"; do
    [[ -s "$file" ]] || fail "Configuração obrigatória ausente: $file"
done

grep -Fqx 'modules-search: [ local, /usr/lib/calamares/modules ]' "$SETTINGS" ||
    fail "modules-search do Debian não foi preservado."
if grep -Eiq 'packagechooser|brasil-profile|KDE Plasma|brasil-xfce-rootfs|apt-get|curl' "$SETTINGS" "$PREPARE_CONF" "$CLEANUP_CONF" "$UNPACK_CONF"; then
    fail "O fluxo ainda contém seletor de desktop, dependência KDE ou download de imagem."
fi
for step in 'shellprocess@prepare-target' '  - unpackfs' 'shellprocess@cleanup-target' 'shellprocess@configure-security-updates' '  - bootloader' '  - packages' '  - umount'; do
    grep -Fq "$step" "$SETTINGS" || fail "Etapa Calamares ausente: $step"
done
python3 - "$SETTINGS" <<'PY'
import sys
from pathlib import Path
text=Path(sys.argv[1]).read_text()
steps=("  - shellprocess@prepare-target\n","  - unpackfs\n","  - shellprocess@cleanup-target\n","  - shellprocess@configure-security-updates\n","  - bootloader\n","  - packages\n","  - umount\n")
positions=[text.find(step) for step in steps]
if any(position < 0 for position in positions) or positions != sorted(positions):
    raise SystemExit("Ordem Calamares offline incorreta.")
for step in steps:
    if text.count(step) != 1:
        raise SystemExit(f"Etapa duplicada no settings.conf: {step.strip()}")
PY
grep -Fq 'prepare-calamares-target "${ROOT}"' "$PREPARE_CONF" ||
    fail "O helper deve receber apenas a raiz do destino."
grep -Fq 'cleanup-calamares-target "${ROOT}"' "$CLEANUP_CONF" ||
    fail "O helper de limpeza deve receber apenas a raiz do destino."
grep -Fq 'configure-security-auto-updates "${ROOT}"' "$SECURITY_CONF" ||
    fail "O helper de atualização deve receber apenas a raiz do destino."
grep -Fq '/run/calamares/selected-rootfs.squashfs' "$UNPACK_CONF" ||
    fail "unpackfs não utiliza o SquashFS local."
grep -Fq 'sourcefs: squashfs' "$UNPACK_CONF" ||
    fail "unpackfs precisa extrair SquashFS."
for helper in prepare-calamares-target cleanup-calamares-target configure-ptbr-defaults configure-flathub-remote blackstar-qemu-mark-xfce-session blackstar-qemu-emit-xfce-session; do
    grep -Fq "$helper" "$UNPACK_CONF" || fail "Helper exclusivo do Live não excluído do destino: $helper"
done
if grep -Fq 'usr/libexec/brasil-linux/configure-security-auto-updates' "$UNPACK_CONF"; then
    fail "O helper do pacote brasil-security-updates precisa permanecer no destino instalado."
fi
for live_only_path in \
    "etc/skel/Desktop/calamares-install-debian.desktop" \
    "usr/share/applications/calamares-install-debian.desktop" \
    "etc/calamares/modules/security-updates.conf" \
    "etc/apt/apt.conf.d/99brasil-live-disable-apt-periodic" \
    "usr/lib/systemd/system/blackstar-qemu-xfce-readiness.service" \
    "usr/lib/systemd/system/blackstar-qemu-diagnostics.service" \
    "usr/lib/systemd/system/blackstar-qemu-diagnostics.timer" \
    "usr/lib/systemd/system/blackstar-qemu-xfce-readiness.path" \
    "usr/lib/tmpfiles.d/blackstar-qemu-readiness.conf" \
    "etc/xdg/autostart/blackstar-qemu-xfce-readiness.desktop" \
    "etc/systemd/system/graphical.target.wants/blackstar-qemu-xfce-readiness.path" \
    "etc/systemd/system/timers.target.wants/blackstar-qemu-diagnostics.timer"; do
    grep -Fq "$live_only_path" "$UNPACK_CONF" || fail "Instrumentação QEMU do Live não excluída: $live_only_path"
done
grep -Fq 'update_db: false' "$PACKAGES_CONF" || fail "A limpeza não pode atualizar APT/rede."
grep -Fq 'skip_if_no_internet: false' "$PACKAGES_CONF" || fail "A limpeza local não pode ser ignorada."
grep -Fq 'try_remove:' "$PACKAGES_CONF" || fail "Pacotes Live devem usar try_remove."
for package in live-boot live-config calamares calamares-settings-debian squashfs-tools; do
    grep -Eq "^[[:space:]]*-[[:space:]]*'?${package}'?[[:space:]]*$" "$PACKAGES_CONF" ||
        fail "Pacote Live não listado para remoção: $package"
done
for protected in linux-image-amd64 linux-brasil-6.18 brasil-linux-kernel-mok; do
    if grep -Fq "'$protected'" "$PACKAGES_CONF"; then fail "Pacote de boot/Secure Boot não pode ser removido: $protected"; fi
done

HELPER="$ROOT/scripts/prepare-calamares-target.sh"
CLEANUP="$ROOT/scripts/cleanup-calamares-target.sh"
for guard in 'filesystem.squashfs' 'mountpoint -q "$TARGET_ROOT"' 'ln -s "$SOURCE_IMAGE"' '/run/live/medium' '/lib/live/mount/medium'; do
    grep -Fq "$guard" "$HELPER" || fail "Preparação offline incompleta: $guard"
done
if grep -Eiq 'apt-get|apt-cache|curl|debootstrap|rsync|unsquashfs|brasil-xfce-rootfs' "$HELPER"; then
    fail "O instalador não pode baixar ou reconstruir a imagem no computador do usuário."
fi
grep -Fq 'case "$SELECTED_TARGET" in' "$CLEANUP" ||
    fail "A limpeza deve validar o alvo do link antes de removê-lo."
grep -Fq 'rm -f -- "$SELECTED_IMAGE"' "$CLEANUP" ||
    fail "A limpeza do link temporário não foi implementada."

# Repeated invocation must remain safe and preserve Debian's module search path.
grep -Fq 'No profile chooser' "$PREPARE_CONF"
grep -Fq 'try_remove:' "$PACKAGES_CONF"
echo "Calamares XFCE único: SquashFS local/offline, sequência idempotente e remoção limitada de pacotes Live aprovados."
