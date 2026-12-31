#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
DESKTOP="$ROOT/build/packages/desktop.list.chroot"
TARGET="$ROOT/build/packages/target-common.list"
BRANDED_ENTRY="$ROOT/build/includes.chroot/usr/local/share/applications/synaptic.desktop"

fail() {
    echo "ERRO: $*" >&2
    exit 1
}

for manifest in "$DESKTOP" "$TARGET"; do
    grep -Fqx 'synaptic' "$manifest" || fail "Synaptic ausente de $manifest"
    if grep -Eq '^(gnome-software|gnome-software-plugin-|gnome-packagekit|plasma-discover|packagekit)$' "$manifest"; then
        fail "Uma loja mais pesada/segunda pilha gráfica foi adicionada a $manifest"
    fi
done

for forbidden in gnome-software gnome-software-plugin-deb gnome-software-plugin-flatpak gnome-software-plugin-fwupd gnome-packagekit plasma-discover-backend-flatpak plasma-discover-backend-fwupd plasma-workspace; do
    if grep -Eq "^[[:space:]]*${forbidden}([[:space:]]|$)" "$DESKTOP" "$TARGET"; then
        fail "Dependência de outra loja/desktop detectada: $forbidden"
    fi
done

[[ -s "$BRANDED_ENTRY" ]] || fail "Lançador BRASIL da loja ausente"
grep -Fqx 'Name=Loja de aplicativos' "$BRANDED_ENTRY"
grep -Fqx 'Name[pt_BR]=Loja de aplicativos' "$BRANDED_ENTRY"
grep -Fqx 'Exec=/usr/bin/synaptic-pkexec' "$BRANDED_ENTRY"
grep -Fqx 'TryExec=/usr/bin/synaptic-pkexec' "$BRANDED_ENTRY"
grep -Fqx 'Icon=synaptic' "$BRANDED_ENTRY"
grep -Fqx 'Terminal=false' "$BRANDED_ENTRY"

if [[ "${1:-}" == "--apt-simulate" ]]; then
    [[ $EUID -eq 0 ]] || fail "A simulação APT deve rodar como root no container Debian Trixie."
    command -v apt-get >/dev/null || fail "apt-get ausente."
    apt-get install --simulate --no-install-recommends synaptic
elif [[ $# -gt 0 ]]; then
    echo "Uso: $0 [--apt-simulate]" >&2
    exit 2
fi

echo "Loja leve Synaptic: manifestos, lançador e dependências Debian aprovados."
