#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
DESKTOP="$ROOT/build/packages/desktop.list.chroot"
TARGET="$ROOT/build/packages/target-common.list"
BRANDING_CONTROL="$ROOT/build/brasil-xfce-branding/control"

fail() {
    echo "ERRO: $*" >&2
    exit 1
}

required=(gnome-software gnome-software-plugin-deb gnome-software-plugin-flatpak gnome-software-plugin-fwupd)
for manifest in "$DESKTOP" "$TARGET"; do
    for package in "${required[@]}"; do
        grep -Fqx "$package" "$manifest" || fail "$package ausente de $manifest"
    done
done

for forbidden in synaptic plasma-discover-backend-flatpak plasma-discover-backend-fwupd plasma-workspace gnome-shell gnome-session gdm3 task-gnome-desktop nautilus gnome-control-center; do
    if grep -Eq "^[[:space:]]*${forbidden}([[:space:]]|$)" "$DESKTOP" "$TARGET"; then
        fail "A loja não deve instalar outra sessão gráfica nem uma segunda loja: $forbidden"
    fi
done

for package in "${required[@]}"; do
    grep -Fq "$package" "$BRANDING_CONTROL" ||
        fail "O pacote brasil-xfce-branding não instala a loja em sistemas já existentes: $package"
done

if [[ "${1:-}" == "--apt-simulate" ]]; then
    [[ $EUID -eq 0 ]] || fail "A simulação APT deve rodar como root no container Debian Trixie."
    command -v apt-get >/dev/null || fail "apt-get ausente."
    plan="$(apt-get install --simulate --no-install-recommends "${required[@]}" 2>&1)" || {
        printf '%s\n' "$plan" >&2
        fail "Dependências da Loja de aplicativos não resolvem no Debian Trixie."
    }
    printf '%s\n' "$plan"
    for forbidden in gnome-shell gnome-session gdm3 task-gnome-desktop nautilus gnome-control-center; do
        if grep -Eq "^Inst ${forbidden}([[:space:]]|$)" <<<"$plan"; then
            fail "A simulação APT tentou instalar uma sessão GNOME completa: $forbidden"
        fi
    done
    grep -Eq '^Inst packagekit([[:space:]]|$)' <<<"$plan" ||
        fail "O backend PackageKit Debian não foi incluído para a integração APT."
elif [[ $# -gt 0 ]]; then
    echo "Uso: $0 [--apt-simulate]" >&2
    exit 2
fi

echo "GNOME Software: loja APT/Flatpak/fwupd integrada também às atualizações APT de instalações existentes, sem GNOME Shell."
