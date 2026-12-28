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

if ! grep -Fqx 'flatpak' "$MANIFEST"; then
    fail "Flatpak deve permanecer no perfil KDE."
fi
if ! grep -Fqx 'plasma-discover-backend-flatpak' "$MANIFEST"; then
    fail "O backend Flatpak do KDE Discover deve permanecer no manifesto KDE."
fi
for guard in \
    'FLATHUB_REPO_FILE_URL="https://dl.flathub.org/repo/flathub.flatpakrepo"' \
    'REMOTE_RELATIVE="/usr/share/flatpak/remotes.d/flathub.flatpakrepo"' \
    'curl --fail --location --silent --show-error' \
    'python3 - "$HOST_TEMP_FILE"' \
    'Title' \
    'Url' \
    'GPGKey' \
    'parsed.scheme != "https"' \
    'base64.b64decode(encoded_key, validate=True)' \
    "--proto '=https'" \
    "--proto-redir '=https'"; do
    grep -Fq -- "$guard" "$CONFIGURE" || fail "Configuração segura do Flathub incompleta: $guard"
done

grep -Fq 'O pacote Flatpak precisa estar instalado no destino' "$CONFIGURE" ||
    fail "Configuração Flathub deve exigir apenas o pacote base Flatpak no destino."
grep -Fq 'Perfil sem KDE Discover; configurando o remoto Flatpak sem adicionar uma loja gráfica.' "$CONFIGURE" ||
    fail "O helper Flathub deve aceitar o perfil Xfce sem Discover."
grep -Fq 'curl --fail --location --silent --show-error' "$CONFIGURE" ||
    fail "O descriptor Flathub deve ser obtido pelo host, não pelo DNS do chroot."
if grep -Fq 'chroot "$TARGET_ROOT" /usr/bin/curl' "$CONFIGURE"; then
    fail "A transferência do descriptor não pode depender do DNS dentro do chroot."
fi

for insecure in "--no-gpg-verify" "--no-gpg-verify-summary" "--no-check-certificate" "--insecure"; do
    if grep -Fq -- "$insecure" "$CONFIGURE"; then
        fail "Verificação de segurança do Flatpak foi desativada: $insecure"
    fi
done

grep -Fq 'bash "$ROOT/scripts/configure-flathub-remote.sh" "$BUILD_ROOT"' "$BUILD_SCRIPT" ||
    fail "A build principal não instala o Flathub na raiz usada pelo live-build."
grep -Fq 'BUILD_FLATHUB_REPO_FILE="$BUILD_ROOT/usr/share/flatpak/remotes.d/flathub.flatpakrepo"' "$BUILD_SCRIPT" ||
    fail "O arquivo oficial do Flathub não é validado na raiz do build."
grep -Fq 'LIVE_FLATHUB_REPO_FILE="$LIVE_ROOT/usr/share/flatpak/remotes.d/flathub.flatpakrepo"' "$BUILD_SCRIPT" ||
    fail "O snapshot final da ISO não confere o arquivo Flathub."
grep -Fq 'BUILD_FLATHUB_REPO_SHA256="$(sha256sum' "$BUILD_SCRIPT" ||
    fail "O SHA-256 do descriptor Flathub não é calculado antes do snapshot."
grep -Fq 'LIVE_FLATHUB_REPO_SHA256="$(sha256sum' "$BUILD_SCRIPT" ||
    fail "O SHA-256 do descriptor Flathub não é calculado no snapshot final."
grep -Fq '"$LIVE_FLATHUB_REPO_SHA256" != "$BUILD_FLATHUB_REPO_SHA256"' "$BUILD_SCRIPT" ||
    fail "O snapshot final não compara o descriptor com o SHA-256 previamente validado."
snapshot_line="$(grep -nFx 'lb binary_chroot' "$BUILD_SCRIPT" | cut -d: -f1)"
digest_line="$(grep -nF 'BUILD_FLATHUB_REPO_SHA256="$(sha256sum' "$BUILD_SCRIPT" | cut -d: -f1)"
[[ -n "$snapshot_line" && -n "$digest_line" && "$digest_line" -lt "$snapshot_line" ]] ||
    fail "O SHA-256 do descriptor deve ser salvo antes de lb binary_chroot mover o rootfs."
if grep -Eq 'flatpak[[:space:]]+(remote-add|remotes)' "$BUILD_SCRIPT" "$CONFIGURE"; then
    fail "O build não deve inicializar nem consultar o repositório OSTree dentro do chroot."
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

echo "Flatpak, backend do KDE Discover e remoto estático oficial do Flathub aprovados."
