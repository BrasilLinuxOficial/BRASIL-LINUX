#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

for command in dpkg-deb python3; do
    command -v "$command" >/dev/null || {
        echo "Dependência ausente para testar o papel de parede BRASIL: $command" >&2
        exit 1
    }
done

PACKAGE_OUTPUT="$TMP/packages"
bash "$ROOT/scripts/build-brasil-packages.sh" "$PACKAGE_OUTPUT" >/dev/null
PACKAGE="$(find "$PACKAGE_OUTPUT" -maxdepth 1 -type f -name 'brasil-wallpaper_*.deb' -print -quit)"
[[ -n "$PACKAGE" ]] || {
    echo "Pacote brasil-wallpaper não foi produzido pelo construtor compartilhado." >&2
    exit 1
}
PACKAGE_ROOT="$TMP/package"
dpkg-deb --raw-extract "$PACKAGE" "$PACKAGE_ROOT"

[[ "$(dpkg-deb -f "$PACKAGE" Package)" == "brasil-wallpaper" ]]
[[ "$(dpkg-deb -f "$PACKAGE" Architecture)" == "all" ]]
WALLPAPER_DEPENDS="$(dpkg-deb -f "$PACKAGE" Depends)"
[[ -z "$WALLPAPER_DEPENDS" ]]
if [[ "$WALLPAPER_DEPENDS" == *"plasma-workspace"* ]]; then
    echo "O pacote de wallpaper compartilhado não pode depender do KDE Plasma." >&2
    exit 1
fi
SHARED_WALLPAPER_DIR="$PACKAGE_ROOT/usr/share/backgrounds/brasil-linux"
[[ -s "$SHARED_WALLPAPER_DIR/brasil-wallpaper-claro.jpg" ]]
[[ -s "$SHARED_WALLPAPER_DIR/brasil-wallpaper-escuro.jpg" ]]
[[ -s "$SHARED_WALLPAPER_DIR/brasil-wallpaper-claro-1366x768.jpg" ]]
[[ -s "$SHARED_WALLPAPER_DIR/brasil-wallpaper-escuro-1366x768.jpg" ]]

python3 - "$SHARED_WALLPAPER_DIR" <<'PY'
from pathlib import Path
import sys

root = Path(sys.argv[1])
for name in (
    "brasil-wallpaper-claro.jpg",
    "brasil-wallpaper-escuro.jpg",
    "brasil-wallpaper-claro-1366x768.jpg",
    "brasil-wallpaper-escuro-1366x768.jpg",
):
    data = (root / name).read_bytes()
    if not data.startswith(b"\xff\xd8") or len(data) < 10000:
        raise SystemExit(f"Imagem JPEG ausente ou inválida: {name}")
print("Quatro wallpapers compartilhados verificados.")
PY

[[ ! -e "$PACKAGE_ROOT/usr/share/desktop-base" ]]
[[ ! -e "$PACKAGE_ROOT/usr/share/wallpapers" ]]
[[ ! -e "$PACKAGE_ROOT/usr/libexec/brasil-wallpaper-sync" ]]
[[ ! -e "$PACKAGE_ROOT/etc/xdg/autostart/brasil-wallpaper-sync.desktop" ]]
[[ ! -e "$PACKAGE_ROOT/DEBIAN/postinst" && ! -e "$PACKAGE_ROOT/DEBIAN/postrm" ]]

echo "Pacote de wallpaper BRASIL: imagens compartilhadas Xfce sem dependências ou integração KDE."
