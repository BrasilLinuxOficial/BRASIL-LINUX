#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
CONTROL="$ROOT/build/brasil-xfce-branding/control"
BUILDER="$ROOT/scripts/build-brasil-packages.sh"
README="$ROOT/build/mint-27/README.md"

grep -Fq 'flatpak' "$CONTROL" || { echo "Flatpak ausente do perfil Mint." >&2; exit 1; }
grep -Fq 'FLATHUB_REPO_FILE="$WORK/flathub.flatpakrepo"' "$BUILDER" ||
    { echo "Descriptor Flathub não é incorporado ao pacote." >&2; exit 1; }
grep -Fq 'https://dl.flathub.org/repo/flathub.flatpakrepo' "$BUILDER" ||
    { echo "Origem Flathub não oficial." >&2; exit 1; }
grep -Fq 'base64.b64decode(key, validate=True)' "$BUILDER" ||
    { echo "Chave GPG Flathub não é validada." >&2; exit 1; }
grep -Fq 'usr/share/flatpak/remotes.d/flathub.flatpakrepo' "$BUILDER" ||
    { echo "Descriptor não é instalado como remoto estático." >&2; exit 1; }
grep -Fq 'Flatpak já está instalado' "$README" ||
    { echo "A base Mint deve documentar Flatpak preinstalado." >&2; exit 1; }
if grep -Eiq 'gnome-software|gnome-software-plugin-flatpak' "$CONTROL"; then
    echo "Não instalar GNOME Software: Mint já fornece Mintinstall." >&2
    exit 1
fi
echo "Flatpak e Flathub: descriptor oficial com chave validada, sem GNOME Software."
