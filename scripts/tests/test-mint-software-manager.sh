#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
CONTROL="$ROOT/build/brasil-xfce-branding/control"
PANEL="$ROOT/build/brasil-xfce-branding/xfce4-panel.xml"
MENU="$ROOT/scripts/brasil-start-menu.py"
README="$ROOT/build/mint-27/README.md"

grep -Fq 'mint-meta-xfce' "$CONTROL"
grep -Fq 'mintinstall.desktop' "$PANEL"
grep -Fq 'mintinstall' "$MENU"
grep -Fq 'mintupdate-launcher' "$MENU"
grep -Fq 'mintinstall' "$README"
grep -Fq 'mintupdate' "$README"
if grep -Eiq 'gnome-software|gnome-software-plugin-(deb|flatpak|fwupd)|lightdm-gtk-greeter' "$CONTROL" "$PANEL" "$MENU"; then
    echo "A integração ainda depende de GNOME Software ou greeter incompatível." >&2
    exit 1
fi
echo "Mint Software Manager e Mint Update Manager integrados; GNOME Software não será instalado."
