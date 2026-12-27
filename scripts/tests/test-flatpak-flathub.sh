#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
MANIFEST="$ROOT/build/packages/desktop.list.chroot"
BUILD_SCRIPT="$ROOT/scripts/build-base-iso.sh"
FLATHUB_REPO_FILE_URL="https://dl.flathub.org/repo/flathub.flatpakrepo"
FLATHUB_REMOTE_URL="https://dl.flathub.org/repo/"

required=(
    flatpak
    plasma-discover-backend-flatpak
)

packages=()
while IFS= read -r line; do
    [[ -n "$line" ]] || continue
    [[ "$line" =~ ^[[:space:]]*# ]] && continue
    packages+=("${line%%[[:space:]]*}")
done <"$MANIFEST"

for package in "${required[@]}"; do
    found=false
    for listed in "${packages[@]}"; do
        if [[ "$listed" == "$package" ]]; then
            found=true
            break
        fi
    done
    if [[ "$found" != true ]]; then
        echo "Flatpak package missing from the KDE desktop manifest: $package" >&2
        exit 1
    fi
done

duplicates="$(printf '%s\\n' "${packages[@]}" | LC_ALL=C sort | uniq -d)"
if [[ -n "$duplicates" ]]; then
    echo "Duplicate packages in the desktop manifest:" >&2
    printf '%s\\n' "$duplicates" >&2
    exit 1
fi

grep -Fqx "FLATHUB_REPO_FILE_URL=\"$FLATHUB_REPO_FILE_URL\"" "$BUILD_SCRIPT" || {
    echo "A URL oficial do arquivo .flatpakrepo do Flathub mudou ou está ausente." >&2
    exit 1
}
grep -Fq 'chroot "$BUILD_ROOT" /usr/bin/flatpak remote-add --system --if-not-exists flathub "$FLATHUB_REPO_FILE_URL"' "$BUILD_SCRIPT" || {
    echo "O build não adiciona Flathub como remoto de sistema com verificação GPG padrão." >&2
    exit 1
}
grep -Fq 'chroot "$BUILD_ROOT" /usr/bin/flatpak remotes --system --columns=name,url' "$BUILD_SCRIPT" || {
    echo "O build não valida o remoto Flathub na raiz instalada." >&2
    exit 1
}
grep -Fq 'chroot "$LIVE_ROOT" /usr/bin/flatpak remotes --system --columns=name,url' "$BUILD_SCRIPT" || {
    echo "O snapshot final da ISO não valida a preservação do remoto Flathub." >&2
    exit 1
}
grep -Fq 'plasma-discover-backend-flatpak' "$BUILD_SCRIPT" || {
    echo "O backend Flatpak do KDE Discover não é validado no build." >&2
    exit 1
}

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

echo "Flatpak, KDE Discover Flatpak backend and official Flathub system remote are configured."
