#!/usr/bin/env bash
set -Eeuo pipefail

if [[ $# -ne 2 || ! -d "$1" ]]; then
    echo "Uso: $0 ROOTFS_LIVE IMAGEM_SQUASHFS_SAIDA" >&2
    exit 2
fi

SOURCE_ROOT="$(realpath -- "$1")"
OUTPUT_IMAGE="$2"
OUTPUT_DIR="$(dirname "$OUTPUT_IMAGE")"
mkdir -p "$OUTPUT_DIR"

for command in cp chroot dpkg-query mksquashfs; do
    command -v "$command" >/dev/null || {
        echo "Dependência ausente para criar a base Xfce: $command" >&2
        exit 1
    }
done

[[ -s "$SOURCE_ROOT/var/lib/dpkg/status" ]] || {
    echo "ERRO: a raiz Live não possui banco de pacotes dpkg." >&2
    exit 1
}
[[ -x "$SOURCE_ROOT/usr/bin/apt-get" && -x "$SOURCE_ROOT/usr/bin/apt-mark" ]] || {
    echo "ERRO: APT não está disponível na raiz Live." >&2
    exit 1
}

WORK_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/brasil-xfce-rootfs.XXXXXX")"
ROOT_COPY="$WORK_ROOT/root"
TEMP_IMAGE="$OUTPUT_IMAGE.tmp"

cleanup() {
    rm -rf "$WORK_ROOT"
    rm -f "$TEMP_IMAGE"
}
trap cleanup EXIT HUP INT TERM

mkdir -p "$ROOT_COPY"
cp -a --reflink=auto "$SOURCE_ROOT/." "$ROOT_COPY/"

# Preserve the shared Debian and BRASIL Linux system components.
# KDE is removed only from this build-time clone. The original Live root,
# which is used for booting and for the KDE target profile, stays untouched.
for package in \
    linux-image-amd64 \
    linux-brasil-6.18 \
    brasil-linux-kernel-mok \
    brasil-release \
    brasil-wallpaper \
    brasil-bluez-obex-policy \
    brasil-linux-archive-keyring \
    brasil-t495-power \
    mokutil \
    bluez \
    bluez-obexd \
    network-manager \
    systemd-timesyncd \
    zram-tools \
    power-profiles-daemon \
    pipewire-audio \
    locales \
    console-setup \
    keyboard-configuration \
    task-brazilian-portuguese \
    task-brazilian-portuguese-desktop \
    live-task-non-free-firmware-pc \
    intel-microcode \
    amd64-microcode \
    fwupd \
    fwupd-amd64-signed \
    flatpak \
    xserver-xorg \
    xdg-utils; do
    if chroot "$ROOT_COPY" /usr/bin/dpkg-query -W -f='${db:Status-Abbrev}' "$package" 2>/dev/null | grep -q '^ii'; then
        chroot "$ROOT_COPY" /usr/bin/apt-mark manual "$package"
    fi
done

KDE_PACKAGES=(
    task-kde-desktop
    task-brazilian-portuguese-kde-desktop
    plasma-desktop
    plasma-workspace
    kwin-wayland
    plasma-welcome
    plasma-discover
    plasma-discover-backend-fwupd
    plasma-discover-backend-flatpak
    konsole
    kdialog
    sddm
    brasil-t495-power-kde
)
INSTALLED_KDE_PACKAGES=()
for package in "${KDE_PACKAGES[@]}"; do
    if chroot "$ROOT_COPY" /usr/bin/dpkg-query -W -f='${db:Status-Abbrev}' "$package" 2>/dev/null | grep -q '^ii'; then
        INSTALLED_KDE_PACKAGES+=("$package")
    fi
done

if [[ ${#INSTALLED_KDE_PACKAGES[@]} -gt 0 ]]; then
    echo "Preparando a imagem-base Xfce sem componentes KDE:"
    printf '  %s\n' "${INSTALLED_KDE_PACKAGES[@]}"
    chroot "$ROOT_COPY" /usr/bin/env DEBIAN_FRONTEND=noninteractive \
        /usr/bin/apt-get -y --no-install-recommends purge "${INSTALLED_KDE_PACKAGES[@]}"
fi

chroot "$ROOT_COPY" /usr/bin/env DEBIAN_FRONTEND=noninteractive \
    /usr/bin/apt-get -y --no-install-recommends autoremove --purge

# This hand-written onboarding entry belongs only to the KDE Live/KDE image.
rm -f "$ROOT_COPY/usr/share/plasma/plasma-welcome/intro-customization.desktop"

# Live-only scripts are used before unpackfs and must not be copied to target.
rm -f \
    "$ROOT_COPY/usr/local/libexec/brasil-linux/select-calamares-rootfs" \
    "$ROOT_COPY/usr/local/libexec/brasil-linux/install-xfce-profile"

for package in "${KDE_PACKAGES[@]}"; do
    if chroot "$ROOT_COPY" /usr/bin/dpkg-query -W -f='${db:Status-Abbrev}' "$package" 2>/dev/null | grep -q '^ii'; then
        echo "ERRO: a imagem-base Xfce ainda contém o pacote KDE $package." >&2
        exit 1
    fi
done

if chroot "$ROOT_COPY" /usr/bin/dpkg-query -W -f='${db:Status-Abbrev} ${binary:Package}\n' \
    'plasma-*' 'kwin-*' 'sddm' 'konsole' 'kdialog' 2>/dev/null |
    grep -E '^ii[[:space:]]'; then
    echo "ERRO: pacotes KDE adicionais permaneceram na imagem-base Xfce." >&2
    exit 1
fi

[[ ! -e "$ROOT_COPY/usr/share/plasma/plasma-welcome/intro-customization.desktop" ]] || {
    echo "ERRO: a apresentação do Welcome Center KDE permaneceu na imagem Xfce." >&2
    exit 1
}
[[ -s "$ROOT_COPY/usr/share/keyrings/brasil-linux-archive-keyring.gpg" ]] || {
    echo "ERRO: imagem-base Xfce perdeu o chaveiro APT assinado do BRASIL Linux." >&2
    exit 1
}
KERNEL_IMAGES=("$ROOT_COPY"/boot/vmlinuz-*)
if [[ "${#KERNEL_IMAGES[@]}" -lt 1 || ! -s "${KERNEL_IMAGES[0]}" ]]; then
    echo "ERRO: imagem-base Xfce perdeu as imagens de kernel." >&2
    exit 1
fi

mksquashfs "$ROOT_COPY" "$TEMP_IMAGE" -noappend -comp xz -b 1M -processors "${BRASIL_BUILD_JOBS:-2}"
[[ -s "$TEMP_IMAGE" ]] || {
    echo "ERRO: mksquashfs não gerou a imagem-base Xfce." >&2
    exit 1
}
mv -f "$TEMP_IMAGE" "$OUTPUT_IMAGE"
trap - EXIT HUP INT TERM
rm -rf "$WORK_ROOT"

echo "Imagem-base Xfce criada sem pacotes KDE: $OUTPUT_IMAGE"
