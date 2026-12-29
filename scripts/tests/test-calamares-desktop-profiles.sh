#!/usr/bin/env bash
set -Eeuo pipefail

trap 'status=$?; echo "ERRO: test-calamares-desktop-profiles.sh falhou na linha ${LINENO}: ${BASH_COMMAND} (status ${status})." >&2; exit "$status"' ERR

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

fail() {
    echo "ERRO: $*" >&2
    exit 1
}

for command in bash python3 grep find sha256sum; do
    command -v "$command" >/dev/null 2>&1 || fail "Comando ausente para testar perfis Calamares: $command"
done

ROOTFS="$TMP/rootfs"
MODULES="$ROOTFS/etc/calamares/modules"
MODULES_LIB="$ROOTFS/usr/lib/x86_64-linux-gnu/calamares/modules"
CONFIG_DIR="$ROOT/build/installer"
mkdir -p "$MODULES" "$MODULES_LIB"/{packagechooser,shellprocess,unpackfs,packages}

for module in packagechooser shellprocess unpackfs packages; do
    : >"$MODULES_LIB/$module/module.desc"
done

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

BEFORE_SETTINGS="$(sha256sum "$ROOTFS/etc/calamares/settings.conf" "$MODULES/packages.conf" | sha256sum | awk '{print $1}')"
bash "$ROOT/scripts/configure-calamares-desktop-profiles.sh" "$ROOTFS" "$CONFIG_DIR"
AFTER_SETTINGS="$(sha256sum "$ROOTFS/etc/calamares/settings.conf" "$MODULES/packages.conf" | sha256sum | awk '{print $1}')"
[[ "$BEFORE_SETTINGS" == "$AFTER_SETTINGS" ]] ||
    fail "A configuração Calamares não é idempotente."

SETTINGS="$ROOTFS/etc/calamares/settings.conf"
PACKAGES_CONF="$MODULES/packages.conf"

grep -Fqx 'modules-search: [ local, /usr/lib/calamares/modules ]' "$SETTINGS" ||
    fail "O caminho explícito de módulos fornecido pelo Debian não foi preservado."

# Also accept Calamares' shorter local-only form without changing its contents.
LOCAL_ONLY_ROOTFS="$TMP/rootfs-local-only"
cp -a "$ROOTFS" "$LOCAL_ONLY_ROOTFS"
sed -i 's|^modules-search: [[] local, /usr/lib/calamares/modules []]$|modules-search: [ local ]|' \
    "$LOCAL_ONLY_ROOTFS/etc/calamares/settings.conf"
bash "$ROOT/scripts/configure-calamares-desktop-profiles.sh" "$LOCAL_ONLY_ROOTFS" "$CONFIG_DIR"
grep -Fqx 'modules-search: [ local ]' "$LOCAL_ONLY_ROOTFS/etc/calamares/settings.conf" ||
    fail "O formato modules-search local-only não foi preservado."

# Fail closed when the vendor configuration omits the required local lookup.
INVALID_ROOTFS="$TMP/rootfs-invalid-modules-search"
cp -a "$ROOTFS" "$INVALID_ROOTFS"
sed -i 's|^modules-search: [[] local, /usr/lib/calamares/modules []]$|modules-search: [ /usr/lib/calamares/modules ]|' \
    "$INVALID_ROOTFS/etc/calamares/settings.conf"
if bash "$ROOT/scripts/configure-calamares-desktop-profiles.sh" "$INVALID_ROOTFS" "$CONFIG_DIR" \
    >"$TMP/invalid-modules-search.log" 2>&1; then
    fail "Uma configuração modules-search sem a entrada local foi aceita."
fi
grep -Fq 'deve preservar a entrada local' "$TMP/invalid-modules-search.log" ||
    fail "A rejeição de modules-search inválido não explicou a entrada local ausente."
PROFILE_CONF="$MODULES/brasil-profile.conf"
PREPARE_CONF="$MODULES/prepare-target.conf"
UNPACK_CONF="$MODULES/unpackfs.conf"

for file in "$SETTINGS" "$PACKAGES_CONF" "$PROFILE_CONF" "$PREPARE_CONF" "$UNPACK_CONF"; do
    [[ -s "$file" ]] || fail "Configuração obrigatória ausente: $file"
done

grep -Fq 'packagechooser@brasil-profile' "$SETTINGS" ||
    fail "O seletor obrigatório dos dois perfis não foi adicionado."
grep -Fq 'shellprocess@prepare-target' "$SETTINGS" ||
    fail "A preparação do destino não aparece na sequência exec."
grep -Fq '  - unpackfs' "$SETTINGS" ||
    fail "O unpackfs não foi mantido."
grep -Fq '  - packages' "$SETTINGS" ||
    fail "A limpeza dos pacotes exclusivos do Live não foi configurada."
if ! grep -Fq 'update_db: false' "$PACKAGES_CONF"; then
    fail "A limpeza local do KDE não pode exigir atualização APT/rede."
fi

# The KDE path must return with the complete Live SquashFS before any Xfce-only
# prerequisites are checked. It must not access APT, debootstrap, or the network.
KDE_HELPER="$PREPARE_HELPER"
python3 - "$KDE_HELPER" <<'PY'
import sys
from pathlib import Path

text = Path(sys.argv[1]).read_text(encoding="utf-8")
kde_start = text.find('if [[ "$PROFILE" == kde ]]; then')
if kde_start < 0:
    raise SystemExit("O helper não possui um ramo explícito para o perfil KDE.")
kde_end = text.find("\nfi", kde_start)
if kde_end < 0:
    raise SystemExit("O ramo KDE do helper não possui um encerramento verificável.")
kde_end += len("\nfi")

prefix = text[:kde_start]
kde_branch = text[kde_start:kde_end]
media_start = text.find('MEDIA_ROOT=""')
media_end = text.find('install -d -m 0700 /run/calamares', media_start)
if media_start < 0 or media_end < 0:
    raise SystemExit("A busca pela mídia Live não está antes da seleção de perfil.")
media_lookup = text[media_start:media_end]
if "filesystem.squashfs" not in media_lookup:
    raise SystemExit("A busca da mídia não localiza a imagem KDE.")
if "brasil-xfce-empty.squashfs" in media_lookup:
    raise SystemExit("A localização da mídia KDE ainda depende do SquashFS auxiliar Xfce.")

for forbidden in ("debootstrap", "apt-get", "curl", "rsync", "findmnt"):
    if forbidden in prefix or forbidden in kde_branch:
        raise SystemExit(f"O ramo KDE tem uma dependência exclusiva do Xfce/rede: {forbidden}.")
for prerequisite_check in (
    '[[ -s "$COMMON_PACKAGE_LIST"',
    '[[ -s "$BRASIL_KEYRING"',
    '[[ -s "$DEBIAN_KEYRING"',
):
    if prerequisite_check in prefix or prerequisite_check in kde_branch:
        raise SystemExit(f"O ramo KDE ainda valida um pré-requisito exclusivo do Xfce: {prerequisite_check}.")

for required_after_kde in (
    'command -v debootstrap',
    'command -v rsync',
    'brasil-xfce-empty.squashfs',
    'COMMON_PACKAGE_LIST',
    'BRASIL_KEYRING',
):
    position = text.find(required_after_kde, kde_end)
    if position < 0:
        raise SystemExit(f"Pré-requisito Xfce ausente após o ramo KDE: {required_after_kde}.")
PY
if ! grep -Fq 'skip_if_no_internet: false' "$PACKAGES_CONF"; then
    fail "O módulo packages deve executar a limpeza local mesmo sem internet."
fi
if grep -Eiq 'netinstall|contextualprocess@|install-xfce-profile|select-rootfs' "$SETTINGS"; then
    fail "O fluxo antigo de instalação pós-purge/netinstall permaneceu no Calamares."
fi

python3 - "$SETTINGS" <<'PY'
import sys
from pathlib import Path
content = Path(sys.argv[1]).read_text()
prepare = content.index("  - shellprocess@prepare-target\n")
unpack = content.index("  - unpackfs\n")
bootloader = content.index("  - bootloader\n")
packages = content.index("  - packages\n")
umount = content.index("  - umount\n")
if not prepare < unpack < bootloader < packages < umount:
    raise SystemExit("Ordem incorreta: prepare-target, unpackfs, bootloader, packages e umount.")
if content.count("  - shellprocess@prepare-target\n") != 1:
    raise SystemExit("A preparação online do destino deve aparecer uma única vez.")
if content.count("  - packages\n") != 1:
    raise SystemExit("A limpeza Live deve aparecer uma única vez.")
PY

grep -Fq 'mode: required' "$PROFILE_CONF" ||
    fail "A escolha entre KDE e Xfce deve ser obrigatória."
grep -Fq 'default: kde' "$PROFILE_CONF" ||
    fail "KDE deve ser o perfil padrão/offline."
grep -Fq 'id: kde' "$PROFILE_CONF"
grep -Fq 'id: xfce' "$PROFILE_CONF"
grep -Fq 'KDE Plasma' "$PROFILE_CONF"
grep -Fq 'BRASIL Linux Leve — Xfce' "$PROFILE_CONF"
grep -Fq 'prepare-calamares-target' "$PREPARE_CONF"
grep -Fq '${ROOT}' "$PREPARE_CONF"
grep -Fq '${gs[packagechooser_brasil-profile]}' "$PREPARE_CONF"

grep -Fq '/run/calamares/selected-rootfs.squashfs' "$UNPACK_CONF" ||
    fail "O unpackfs deve utilizar a imagem escolhida pelo perfil."
grep -Fq 'sourcefs: squashfs' "$UNPACK_CONF"
for excluded_helper in prepare-calamares-target configure-ptbr-defaults configure-flathub-remote; do
    grep -Fq "$excluded_helper" "$UNPACK_CONF" ||
        fail "Helper temporário ficou fora da lista de exclusões do target: $excluded_helper."
done

for package in debootstrap squashfs-tools rsync; do
    grep -Eq "^[[:space:]]*-[[:space:]]*['\"]?$package['\"]?[[:space:]]*$" "$PACKAGES_CONF" ||
        fail "Ferramenta exclusiva do Live não será removida do destino KDE: $package."
done
for protected in linux-image-amd64 linux-brasil-6.18 brasil-linux-kernel-mok; do
    if grep -Fq "'$protected'" "$PACKAGES_CONF" || grep -Fq "      - $protected" "$PACKAGES_CONF"; then
        fail "Pacote necessário ao boot/Secure Boot foi incluído na lista de remoção: $protected."
    fi
done

COMMON="$ROOT/build/packages/target-common.list"
BRANDING="$ROOT/build/brasil-xfce-branding/control"
PREPARE_HELPER="$ROOT/scripts/prepare-calamares-target.sh"
BUILD_SCRIPT="$ROOT/scripts/build-base-iso.sh"
DESKTOP_MANIFEST="$ROOT/build/packages/desktop.list.chroot"
[[ -s "$COMMON" && -s "$BRANDING" && -s "$PREPARE_HELPER" ]] ||
    fail "Manifesto comum, pacote de identidade Xfce ou helper de instalação ausente."

grep -Fq 'debootstrap' "$PREPARE_HELPER"
grep -Fq 'apt-get' "$PREPARE_HELPER"
grep -Fq 'install "${TARGET_PACKAGES[@]}" brasil-xfce-branding' "$PREPARE_HELPER"
grep -Fq 'linux-image-amd64' "$COMMON"
grep -Fq 'linux-brasil-6.18' "$COMMON"
grep -Fq 'brasil-linux-kernel-mok' "$COMMON"
grep -Fq 'brasil-bluez-obex-policy' "$COMMON"
grep -Fq 'brasil-wallpaper' "$COMMON"
grep -Fq 'flatpak' "$COMMON"
grep -Fq 'mokutil' "$COMMON"
grep -Fq 'bluez-obexd' "$COMMON"

if grep -Eiq 'apt-get[^\n]*(purge|remove)|aptitude[^\n]*(purge|remove)' "$PREPARE_HELPER"; then
    fail "O perfil Xfce não deve instalar e depois remover componentes KDE."
fi
if grep -Eiq '^[[:space:]]*(task-kde-desktop|task-brazilian-portuguese-kde-desktop|plasma-[a-z0-9-]*|kwin-[a-z0-9-]*|sddm|kdialog|plasma-discover)' "$COMMON"; then
    fail "A lista de pacotes do destino Xfce contém componentes KDE."
fi
for forbidden in 'plasma-workspace' 'plasma-desktop' 'sddm' 'kdialog' 'plasma-discover'; do
    if grep -Fq "$forbidden" "$BRANDING"; then
        fail "O pacote Xfce contém dependência KDE: $forbidden."
    fi
done
for dependency in xfce4 xfce4-terminal xfce4-whiskermenu-plugin lightdm lightdm-gtk-greeter zenity breeze-gtk-theme breeze-icon-theme xfwm4-theme-breeze; do
    grep -Fq "$dependency" "$BRANDING" || fail "Dependência Xfce ausente do pacote BRASIL: $dependency."
done

# One ISO contains a Plasma Live filesystem and only a tiny empty helper for
# the online Xfce target; a second full root filesystem must not be embedded.
grep -Fq 'cp "$ROOT/build/packages/desktop.list.chroot" config/package-lists/blackstar-desktop.list.chroot' "$BUILD_SCRIPT"
grep -Fq 'config/includes.binary/live/brasil-xfce-empty.squashfs' "$BUILD_SCRIPT"
grep -Fq 'mksquashfs "$EMPTY_XFCE_ROOT"' "$BUILD_SCRIPT"
if grep -Eiq 'brasil-xfce-base.squashfs|create-xfce-target-rootfs' "$BUILD_SCRIPT"; then
    fail "O build ainda inclui uma segunda imagem completa Xfce dentro da ISO."
fi
grep -Fq 'prepare-calamares-target' "$BUILD_SCRIPT"
grep -Fq 'target-common.list' "$BUILD_SCRIPT"
grep -Fq 'configure-ptbr-defaults' "$BUILD_SCRIPT"
grep -Fq 'configure-flathub-remote' "$BUILD_SCRIPT"

if [[ "${1:-}" == "--apt-simulate" ]]; then
    [[ $EUID -eq 0 ]] || fail "A simulação APT precisa rodar como root em Debian Trixie."
    for command in apt-get apt-cache; do
        command -v "$command" >/dev/null || fail "Dependência ausente para a simulação: $command"
    done
    shopt -s nullglob
    sources=(/etc/apt/sources.list.d/*.sources)
    (("${#sources[@]}" > 0)) || fail "Fontes Deb822 do Debian não encontradas."
    for source in "${sources[@]}"; do
        sed -i -E 's/^Components:.*/Components: main contrib non-free non-free-firmware/' "$source"
    done
    apt-get update
    mapfile -t COMMON_DEBIAN_PACKAGES < <(
        sed -e 's/[[:space:]]*#.*$//' -e '/^[[:space:]]*$/d' "$COMMON" |
            grep -Ev '^(brasil-|linux-brasil-)'
    )
    apt-get install --simulate --no-install-recommends \
        "${COMMON_DEBIAN_PACKAGES[@]}" \
        xfce4 xfce4-terminal xfce4-whiskermenu-plugin xfce4-power-manager \
        xfce4-pulseaudio-plugin network-manager-gnome \
        breeze-gtk-theme breeze-icon-theme xfwm4-theme-breeze \
        lightdm lightdm-gtk-greeter zenity mate-polkit initramfs-tools mokutil openssl pkexec \
        grub2-common grub-efi-amd64-signed shim-signed
elif [[ $# -gt 0 ]]; then
    echo "Uso: $0 [--apt-simulate]" >&2
    exit 2
fi

echo "Calamares: KDE Live intacto; destino Xfce via debootstrap/APT sem KDE; limpeza Live offline depois do bootloader."
 "$PACKAGES_CONF"; then
    fail "O módulo packages não pode ser pulado offline: ele precisa remover os componentes Live localmente."
fi
if grep -Eiq 'netinstall|contextualprocess@|install-xfce-profile|select-rootfs' "$SETTINGS"; then
    fail "O fluxo antigo de instalação pós-purge/netinstall permaneceu no Calamares."
fi

python3 - "$SETTINGS" <<'PY'
import sys
from pathlib import Path
content = Path(sys.argv[1]).read_text()
prepare = content.index("  - shellprocess@prepare-target\n")
unpack = content.index("  - unpackfs\n")
bootloader = content.index("  - bootloader\n")
packages = content.index("  - packages\n")
umount = content.index("  - umount\n")
if not prepare < unpack < bootloader < packages < umount:
    raise SystemExit("Ordem incorreta: prepare-target, unpackfs, bootloader, packages e umount.")
if content.count("  - shellprocess@prepare-target\n") != 1:
    raise SystemExit("A preparação online do destino deve aparecer uma única vez.")
if content.count("  - packages\n") != 1:
    raise SystemExit("A limpeza Live deve aparecer uma única vez.")
PY

grep -Fq 'mode: required' "$PROFILE_CONF" ||
    fail "A escolha entre KDE e Xfce deve ser obrigatória."
grep -Fq 'default: kde' "$PROFILE_CONF" ||
    fail "KDE deve ser o perfil padrão/offline."
grep -Fq 'id: kde' "$PROFILE_CONF"
grep -Fq 'id: xfce' "$PROFILE_CONF"
grep -Fq 'KDE Plasma' "$PROFILE_CONF"
grep -Fq 'BRASIL Linux Leve — Xfce' "$PROFILE_CONF"
grep -Fq 'prepare-calamares-target' "$PREPARE_CONF"
grep -Fq '${ROOT}' "$PREPARE_CONF"
grep -Fq '${gs[packagechooser_brasil-profile]}' "$PREPARE_CONF"

grep -Fq '/run/calamares/selected-rootfs.squashfs' "$UNPACK_CONF" ||
    fail "O unpackfs deve utilizar a imagem escolhida pelo perfil."
grep -Fq 'sourcefs: squashfs' "$UNPACK_CONF"
for excluded_helper in prepare-calamares-target configure-ptbr-defaults configure-flathub-remote; do
    grep -Fq "$excluded_helper" "$UNPACK_CONF" ||
        fail "Helper temporário ficou fora da lista de exclusões do target: $excluded_helper."
done

for package in debootstrap squashfs-tools rsync; do
    grep -Eq "^[[:space:]]*-[[:space:]]*['\"]?$package['\"]?[[:space:]]*$" "$PACKAGES_CONF" ||
        fail "Ferramenta exclusiva do Live não será removida do destino KDE: $package."
done
for protected in linux-image-amd64 linux-brasil-6.18 brasil-linux-kernel-mok; do
    if grep -Fq "'$protected'" "$PACKAGES_CONF" || grep -Fq "      - $protected" "$PACKAGES_CONF"; then
        fail "Pacote necessário ao boot/Secure Boot foi incluído na lista de remoção: $protected."
    fi
done

COMMON="$ROOT/build/packages/target-common.list"
BRANDING="$ROOT/build/brasil-xfce-branding/control"
PREPARE_HELPER="$ROOT/scripts/prepare-calamares-target.sh"
BUILD_SCRIPT="$ROOT/scripts/build-base-iso.sh"
DESKTOP_MANIFEST="$ROOT/build/packages/desktop.list.chroot"
[[ -s "$COMMON" && -s "$BRANDING" && -s "$PREPARE_HELPER" ]] ||
    fail "Manifesto comum, pacote de identidade Xfce ou helper de instalação ausente."

grep -Fq 'debootstrap' "$PREPARE_HELPER"
grep -Fq 'apt-get' "$PREPARE_HELPER"
grep -Fq 'install "${TARGET_PACKAGES[@]}" brasil-xfce-branding' "$PREPARE_HELPER"
grep -Fq 'linux-image-amd64' "$COMMON"
grep -Fq 'linux-brasil-6.18' "$COMMON"
grep -Fq 'brasil-linux-kernel-mok' "$COMMON"
grep -Fq 'brasil-bluez-obex-policy' "$COMMON"
grep -Fq 'brasil-wallpaper' "$COMMON"
grep -Fq 'flatpak' "$COMMON"
grep -Fq 'mokutil' "$COMMON"
grep -Fq 'bluez-obexd' "$COMMON"

if grep -Eiq 'apt-get[^\n]*(purge|remove)|aptitude[^\n]*(purge|remove)' "$PREPARE_HELPER"; then
    fail "O perfil Xfce não deve instalar e depois remover componentes KDE."
fi
if grep -Eiq '^[[:space:]]*(task-kde-desktop|task-brazilian-portuguese-kde-desktop|plasma-[a-z0-9-]*|kwin-[a-z0-9-]*|sddm|kdialog|plasma-discover)' "$COMMON"; then
    fail "A lista de pacotes do destino Xfce contém componentes KDE."
fi
for forbidden in 'plasma-workspace' 'plasma-desktop' 'sddm' 'kdialog' 'plasma-discover'; do
    if grep -Fq "$forbidden" "$BRANDING"; then
        fail "O pacote Xfce contém dependência KDE: $forbidden."
    fi
done
for dependency in xfce4 xfce4-terminal xfce4-whiskermenu-plugin lightdm lightdm-gtk-greeter zenity breeze-gtk-theme breeze-icon-theme xfwm4-theme-breeze; do
    grep -Fq "$dependency" "$BRANDING" || fail "Dependência Xfce ausente do pacote BRASIL: $dependency."
done

# One ISO contains a Plasma Live filesystem and only a tiny empty helper for
# the online Xfce target; a second full root filesystem must not be embedded.
grep -Fq 'cp "$ROOT/build/packages/desktop.list.chroot" config/package-lists/blackstar-desktop.list.chroot' "$BUILD_SCRIPT"
grep -Fq 'config/includes.binary/live/brasil-xfce-empty.squashfs' "$BUILD_SCRIPT"
grep -Fq 'mksquashfs "$EMPTY_XFCE_ROOT"' "$BUILD_SCRIPT"
if grep -Eiq 'brasil-xfce-base.squashfs|create-xfce-target-rootfs' "$BUILD_SCRIPT"; then
    fail "O build ainda inclui uma segunda imagem completa Xfce dentro da ISO."
fi
grep -Fq 'prepare-calamares-target' "$BUILD_SCRIPT"
grep -Fq 'target-common.list' "$BUILD_SCRIPT"
grep -Fq 'configure-ptbr-defaults' "$BUILD_SCRIPT"
grep -Fq 'configure-flathub-remote' "$BUILD_SCRIPT"

if [[ "${1:-}" == "--apt-simulate" ]]; then
    [[ $EUID -eq 0 ]] || fail "A simulação APT precisa rodar como root em Debian Trixie."
    for command in apt-get apt-cache; do
        command -v "$command" >/dev/null || fail "Dependência ausente para a simulação: $command"
    done
    shopt -s nullglob
    sources=(/etc/apt/sources.list.d/*.sources)
    (("${#sources[@]}" > 0)) || fail "Fontes Deb822 do Debian não encontradas."
    for source in "${sources[@]}"; do
        sed -i -E 's/^Components:.*/Components: main contrib non-free non-free-firmware/' "$source"
    done
    apt-get update
    mapfile -t COMMON_DEBIAN_PACKAGES < <(
        sed -e 's/[[:space:]]*#.*$//' -e '/^[[:space:]]*$/d' "$COMMON" |
            grep -Ev '^(brasil-|linux-brasil-)'
    )
    apt-get install --simulate --no-install-recommends \
        "${COMMON_DEBIAN_PACKAGES[@]}" \
        xfce4 xfce4-terminal xfce4-whiskermenu-plugin xfce4-power-manager \
        xfce4-pulseaudio-plugin network-manager-gnome \
        breeze-gtk-theme breeze-icon-theme xfwm4-theme-breeze \
        lightdm lightdm-gtk-greeter zenity mate-polkit initramfs-tools mokutil openssl pkexec \
        grub2-common grub-efi-amd64-signed shim-signed
elif [[ $# -gt 0 ]]; then
    echo "Uso: $0 [--apt-simulate]" >&2
    exit 2
fi

echo "Calamares: KDE Live intacto; destino Xfce via debootstrap/APT sem KDE; limpeza Live offline depois do bootloader."
