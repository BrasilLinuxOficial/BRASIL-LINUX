#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
MANIFEST="$ROOT/build/packages/desktop.list.chroot"
CONFIGURE="$ROOT/scripts/configure-flathub-remote.sh"
BUILD_SCRIPT="$ROOT/scripts/build-base-iso.sh"

fail() {
    echo "ERRO: $*" >&2
    exit 1
}

required=(flatpak plasma-discover-backend-flatpak)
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
    [[ "$found" == true ]] || fail "Pacote ausente do manifesto do Plasma: $package"
done

duplicates="$(printf '%s\n' "${packages[@]}" | LC_ALL=C sort | uniq -d)"
[[ -z "$duplicates" ]] || fail "Pacotes duplicados no manifesto: $duplicates"

for guard in \
    'FLATHUB_REPO_URL="https://dl.flathub.org/repo/flathub.flatpakrepo"' \
    'REMOTE_RELATIVE="/etc/flatpak/remotes.d/flathub.flatpakrepo"' \
    'GPGKey' \
    'flatpak remotes --system --columns=name,url' \
    "--proto '=https'" \
    "--proto-redir '=https'"; do
    grep -Fq -- "$guard" "$CONFIGURE" || fail "Configuração system-wide do Flathub incompleta: $guard"
done

for insecure in "--no-gpg-verify" "--no-gpg-verify-summary" "--no-check-certificate" "--insecure"; do
    if grep -Fq -- "$insecure" "$CONFIGURE"; then
        fail "Verificação de segurança do Flatpak foi desativada: $insecure"
    fi
done

grep -Fq 'bash "$ROOT/scripts/configure-flathub-remote.sh" "$LIVE_ROOT"' "$BUILD_SCRIPT" ||
    fail "A build principal não instala o repositório Flathub no snapshot final."
if ! grep -Fq 'LIVE_ROOT="$WORK/chroot/chroot"' "$BUILD_SCRIPT" ||
    ! grep -Fq 'bash "$ROOT/scripts/configure-flathub-remote.sh" "$LIVE_ROOT"' "$BUILD_SCRIPT" ||
    ! grep -Fq 'lb binary' "$BUILD_SCRIPT"; then
    fail "A configuração Flathub precisa ser aplicada ao snapshot final antes de gerar a ISO."
fi

if [[ "${1:-}" == "--apt-simulate" ]]; then
    if [[ $EUID -ne 0 ]] || ! command -v apt-get >/dev/null 2>&1; then
        fail "A simulação APT deve rodar como root dentro do Debian Trixie."
    fi

    shopt -s nullglob
    sources=(/etc/apt/sources.list.d/*.sources)
    (("${#sources[@]}" > 0)) || fail "Fontes APT Deb822 do Debian não encontradas."
    for source in "${sources[@]}"; do
        sed -i -E 's/^Components:.*/Components: main contrib non-free non-free-firmware/' "$source"
    done
    apt-get update
    apt-get install --simulate --no-install-recommends "${required[@]}"
elif [[ $# -gt 0 ]]; then
    echo "Uso: $0 [--apt-simulate]" >&2
    exit 2
fi

echo "Pacotes Flatpak, backend do Discover e configuração system-wide do Flathub aprovados."
