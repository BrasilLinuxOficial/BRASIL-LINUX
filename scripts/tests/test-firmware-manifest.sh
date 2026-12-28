#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
MANIFEST="$ROOT/build/packages/base-live.list.chroot"

required=(
    live-task-non-free-firmware-pc
    bluez-firmware
    firmware-ipw2x00
    firmware-amd-graphics
    firmware-atheros
    firmware-brcm80211
    firmware-cirrus
    firmware-intel-graphics
    firmware-intel-misc
    firmware-intel-sound
    firmware-iwlwifi
    firmware-libertas
    firmware-linux
    firmware-mediatek
    firmware-nvidia-graphics
    firmware-realtek
    firmware-sof-signed
    firmware-ti-connectivity
)

packages=()
while IFS= read -r line; do
    [[ -n "$line" ]] || continue
    [[ "$line" =~ ^[[:space:]]*# ]] && continue
    packages+=("${line%%[[:space:]]*}")
done <"$MANIFEST"

BUILD_SCRIPT="$ROOT/scripts/build-base-iso.sh"
CALAMARES_SOURCES="$ROOT/build/installer/calamares-sources-final"
grep -Fq -- '--archive-areas "main contrib non-free non-free-firmware"' "$BUILD_SCRIPT" || {
    echo "O live-build não habilita o componente Debian non-free-firmware." >&2
    exit 1
}
for source_file in "$BUILD_SCRIPT" "$CALAMARES_SOURCES"; do
    if ! grep -Fq 'Components: main contrib non-free non-free-firmware' "$source_file"; then
        echo "O componente non-free-firmware não foi preservado em $source_file." >&2
        exit 1
    fi
done

for package in "${required[@]}"; do
    found=false
    for listed in "${packages[@]}"; do
        if [[ "$listed" == "$package" ]]; then
            found=true
            break
        fi
    done
    if [[ "$found" != true ]]; then
        echo "Firmware package missing from the live manifest: $package" >&2
        exit 1
    fi
done

duplicates="$(printf '%s\n' "${packages[@]}" | LC_ALL=C sort | uniq -d)"
if [[ -n "$duplicates" ]]; then
    echo "Duplicate packages in the live manifest:" >&2
    printf '%s\n' "$duplicates" >&2
    exit 1
fi

if [[ "${1:-}" == "--apt-simulate" ]]; then
    if [[ $EUID -ne 0 ]] || ! command -v apt-get >/dev/null 2>&1; then
        echo "APT simulation must run as root inside Debian Trixie CI." >&2
        exit 1
    fi

    shopt -s nullglob
    sources=(/etc/apt/sources.list.d/*.sources)
    if (("${#sources[@]}" == 0)); then
        echo "Debian Deb822 APT source configuration was not found." >&2
        exit 1
    fi
    for source in "${sources[@]}"; do
        sed -i -E 's/^Components:.*/Components: main contrib non-free non-free-firmware/' "$source"
    done
    apt-get -o Acquire::Retries=5 update
    apt-get install --simulate "${required[@]}"

    # Exercise the two files using Debian's signed Backports archive.
    BACKPORTS_SOURCE="$(mktemp /etc/apt/sources.list.d/brasil-firmware-backports.XXXXXX.sources)"
    DOWNLOAD_DIR="$(mktemp -d)"
    chmod 0755 "$DOWNLOAD_DIR"
    cleanup_backports_test() {
        rm -f "$BACKPORTS_SOURCE"
        rm -rf "$DOWNLOAD_DIR"
    }
    trap cleanup_backports_test EXIT
    cat >"$BACKPORTS_SOURCE" <<'EOF'
Types: deb
URIs: https://deb.debian.org/debian/
Suites: trixie-backports
Components: main non-free-firmware
Architectures: amd64
Signed-By: /usr/share/keyrings/debian-archive-keyring.pgp
EOF
    chmod 0644 "$BACKPORTS_SOURCE"
    apt-get -o Acquire::Retries=5 update
    apt-get install --simulate -t trixie-backports firmware-intel-graphics firmware-realtek
    (
        cd "$DOWNLOAD_DIR"
        apt-get download -t trixie-backports firmware-intel-graphics firmware-realtek
    )
    INTEL_DEB="$(find "$DOWNLOAD_DIR" -maxdepth 1 -type f -name 'firmware-intel-graphics_*.deb' -print -quit)"
    REALTEK_DEB="$(find "$DOWNLOAD_DIR" -maxdepth 1 -type f -name 'firmware-realtek_*.deb' -print -quit)"
    [[ -s "$INTEL_DEB" ]] || {
        echo "O pacote firmware-intel-graphics não foi baixado de Trixie Backports." >&2
        exit 1
    }
    [[ -s "$REALTEK_DEB" ]] || {
        echo "O pacote firmware-realtek não foi baixado de Trixie Backports." >&2
        exit 1
    }
    dpkg-deb --contents "$INTEL_DEB" | grep -F './usr/lib/firmware/i915/xe3lpd_3002_dmc.bin' >/dev/null || {
        echo "O pacote Backports Intel não contém xe3lpd_3002_dmc.bin." >&2
        exit 1
    }
    dpkg-deb --contents "$REALTEK_DEB" | grep -F './usr/lib/firmware/rtl_nic/rtl8127a-1.fw' >/dev/null || {
        echo "O pacote Backports Realtek não contém rtl8127a-1.fw." >&2
        exit 1
    }
    rm -f "$BACKPORTS_SOURCE"
    find /var/lib/apt/lists -type f -name '*trixie-backports*' -delete
    rm -rf "$DOWNLOAD_DIR"
    trap - EXIT
elif [[ $# -gt 0 ]]; then
    echo "Usage: $0 [--apt-simulate]" >&2
    exit 2
fi

for firmware_backports_guard in \
    'Suites: trixie-backports' \
    '-t trixie-backports' \
    'firmware-intel-graphics firmware-realtek' \
    'xe3lpd_3002_dmc.bin' \
    'rtl8127a-1.fw' \
    'BACKPORTS_UPDATE_SUCCEEDED=false' \
    'for attempt in 1 2 3; do' \
    'sleep 20' \
    'rm -f "$BUILD_FIRMWARE_BACKPORTS_SOURCE"' \
    "find \"\$BUILD_ROOT/var/lib/apt/lists\" -type f -name '*trixie-backports*' -delete" \
    'Firmware Intel Xe3 e Realtek RTL8127 presentes; fonte e índices Backports removidos'; do
    grep -Fq -- "$firmware_backports_guard" "$BUILD_SCRIPT" || {
        echo "A integração temporária de firmware Backports está incompleta: $firmware_backports_guard" >&2
        exit 1
    }
done

backports_cleanup_block="$(sed -n '/^echo "Removendo a fonte temporária Trixie Backports e seus índices antes do snapshot..."/,/^echo "Firmware Intel Xe3 e Realtek RTL8127 presentes/p' "$BUILD_SCRIPT")"
if grep -Fq 'apt-get' <<<"$backports_cleanup_block"; then
    echo "A limpeza da fonte Backports não deve depender de uma segunda atualização de rede." >&2
    exit 1
fi

echo "Debian Trixie multi-vendor firmware manifest and targeted temporary Backports refresh are complete."
