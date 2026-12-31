#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
MANIFEST="$ROOT/build/packages/desktop.list.chroot"

required=(fwupd fwupd-amd64-signed gnome-software-plugin-fwupd)
packages=()
while IFS= read -r line; do
    [[ -n "$line" ]] || continue
    [[ "$line" =~ ^[[:space:]]*# ]] && continue
    packages+=("${line%%[[:space:]]*}")
done <"$MANIFEST"

for package in "${required[@]}"; do
    if ! printf '%s\n' "${packages[@]}" | grep -Fxq "$package"; then
        echo "Pacote de atualização de firmware ausente do desktop XFCE: $package" >&2
        exit 1
    fi
done

for forbidden in plasma-discover-backend-fwupd plasma-discover-backend-flatpak plasma-workspace; do
    if printf '%s\n' "${packages[@]}" | grep -Fxq "$forbidden"; then
        echo "A sessão XFCE única não deve depender do KDE Discover: $forbidden" >&2
        exit 1
    fi
done

duplicates="$(printf '%s\n' "${packages[@]}" | LC_ALL=C sort | uniq -d)"
if [[ -n "$duplicates" ]]; then
    echo "Pacotes duplicados no manifesto de desktop:" >&2
    printf '%s\n' "$duplicates" >&2
    exit 1
fi

echo "XFCE: firmware updates are exposed through GNOME Software without installing a GNOME session."
