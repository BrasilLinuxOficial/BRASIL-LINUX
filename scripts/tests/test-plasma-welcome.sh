#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
MANIFEST="$ROOT/build/packages/desktop.list.chroot"
INTRO="$ROOT/build/includes.chroot/usr/share/plasma/plasma-welcome/intro-customization.desktop"

fail() {
    echo "ERRO: $*" >&2
    exit 1
}

grep -Fxq "plasma-welcome" "$MANIFEST" ||
    fail "O pacote oficial plasma-welcome está ausente do manifesto KDE."

if [[ ! -s "$INTRO" || -L "$INTRO" ]]; then
    fail "A apresentação personalizada do Welcome Center está ausente, vazia ou é symlink."
fi

for required in \
    "[Desktop Entry]" \
    "Type=Application" \
    "Name=Welcome to BRASIL Linux!" \
    "Name[pt_BR]=Bem-vindo ao BRASIL Linux!" \
    "Comment=Explore the BRASIL Linux documentation" \
    "Comment[pt_BR]=Conheça a documentação do BRASIL Linux" \
    "URL=https://brasillinuxoficial.github.io/BRASIL-LINUX/"; do
    grep -Fq -- "$required" "$INTRO" ||
        fail "A apresentação PT-BR do Welcome Center não contém: $required"
done

if grep -Eq '^(Exec|TryExec|X-KDE-Kded-autoload|X-GNOME-Autostart-enabled)=' "$INTRO"; then
    fail "O arquivo de personalização não deve criar um autostart ou serviço adicional."
fi

if [[ "${1:-}" == "--apt-simulate" ]]; then
    if [[ $EUID -ne 0 ]] || ! command -v apt-get >/dev/null 2>&1; then
        fail "A simulação APT deve rodar como root dentro do Debian Trixie."
    fi
    apt-get update
    apt-get install --simulate --no-install-recommends plasma-welcome
elif [[ $# -gt 0 ]]; then
    echo "Uso: $0 [--apt-simulate]" >&2
    exit 2
fi

echo "KDE plasma-welcome, apresentação personalizada pt_BR e autostart KDED nativo aprovados."
