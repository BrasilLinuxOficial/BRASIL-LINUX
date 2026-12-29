#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$ROOT"

LIVE_MANIFEST="build/packages/base-live.list.chroot"
TARGET_MANIFEST="build/packages/target-common.list"
AMD_MANIFEST="build/packages/amd.list.chroot"

required=(
    mesa-va-drivers
    intel-media-va-driver
    i965-va-driver
    vdpau-driver-all
    gstreamer1.0-vaapi
    vainfo
    vdpauinfo
)
optional_not_default=(
    intel-media-va-driver-non-free
    i965-va-driver-shaders
    nvidia-vdpau-driver
    nvidia-vaapi-driver
)

read_manifest() {
    local manifest="$1"
    local -n destination="$2"
    local line package
    destination=()
    while IFS= read -r line || [[ -n "$line" ]]; do
        line="${line%%#*}"
        [[ "$line" =~ ^[[:space:]]*$ ]] && continue
        read -r package _ <<<"$line"
        [[ -n "$package" ]] || continue
        destination+=("$package")
    done <"$manifest"
}

contains_package() {
    local wanted="$1"
    shift
    local package
    for package in "$@"; do
        [[ "$package" == "$wanted" ]] && return 0
    done
    return 1
}

contains_exactly_once() {
    local wanted="$1"
    shift
    local count=0 package
    for package in "$@"; do
        if [[ "$package" == "$wanted" ]]; then
            count=$((count + 1))
        fi
    done
    [[ "$count" -eq 1 ]]
}

declare -a live_packages target_packages amd_packages packages
read_manifest "$LIVE_MANIFEST" live_packages
read_manifest "$TARGET_MANIFEST" target_packages
read_manifest "$AMD_MANIFEST" amd_packages

for manifest in "$LIVE_MANIFEST" "$TARGET_MANIFEST"; do
    if [[ "$manifest" == "$LIVE_MANIFEST" ]]; then
        packages=("${live_packages[@]}")
    else
        packages=("${target_packages[@]}")
    fi
    for package in "${required[@]}"; do
        contains_exactly_once "$package" "${packages[@]}" || {
            echo "Pacote de aceleração de vídeo ausente ou duplicado em $manifest: $package" >&2
            exit 1
        }
    done
    for package in "${optional_not_default[@]}"; do
        if contains_package "$package" "${packages[@]}"; then
            echo "Driver Intel alternativo/NVIDIA proprietário não deve ser instalado por padrão: $package ($manifest)" >&2
            exit 1
        fi
    done
done

for package in "${required[@]}"; do
    if ! contains_exactly_once "$package" "${live_packages[@]}" ||
        ! contains_exactly_once "$package" "${target_packages[@]}"; then
        echo "Os ambientes KDE e Xfce devem receber a mesma camada de vídeo: $package" >&2
        exit 1
    fi
done

if contains_package mesa-va-drivers "${amd_packages[@]}"; then
    echo "mesa-va-drivers deve pertencer à base multi-vendor, não apenas ao manifesto AMD." >&2
    exit 1
fi

declare -A seen_live=()
for package in "${live_packages[@]}"; do
    if [[ -n "${seen_live[$package]+present}" ]]; then
        echo "Pacote duplicado no manifesto Live: $package" >&2
        exit 1
    fi
    seen_live["$package"]=present
done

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

    apt-get -o APT::Update::Error-Mode=any -o Acquire::Retries=5 update
    apt-get install --simulate --no-install-recommends "${required[@]}"
elif [[ $# -gt 0 ]]; then
    echo "Usage: $0 [--apt-simulate]" >&2
    exit 2
fi

echo "VA-API/VDPAU manifest: AMD, Intel, GStreamer and diagnostic packages are shared by KDE and Xfce."
