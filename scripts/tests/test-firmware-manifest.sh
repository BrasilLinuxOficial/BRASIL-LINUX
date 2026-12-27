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
    apt-get update
    apt-get install --simulate --no-install-recommends "${required[@]}"
elif [[ $# -gt 0 ]]; then
    echo "Usage: $0 [--apt-simulate]" >&2
    exit 2
fi

echo "Debian Trixie multi-vendor firmware manifest is complete."
