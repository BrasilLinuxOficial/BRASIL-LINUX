#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

for command in dpkg-deb update-alternatives python3; do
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
dpkg-deb -f "$PACKAGE" Depends | grep -Fq "desktop-base"
dpkg-deb -f "$PACKAGE" Depends | grep -Fq "plasma-workspace"
dpkg-deb -f "$PACKAGE" Depends | grep -Fq "python3"

python3 - "$PACKAGE_ROOT/usr/share/desktop-base/brasil-theme/wallpaper/metadata.json" \\
    "$PACKAGE_ROOT/usr/share/desktop-base/brasil-theme/wallpaper/contents/images" \\
    "$PACKAGE_ROOT/usr/share/wallpapers/BRASIL-Linux-Dark/metadata.json" \\
    "$PACKAGE_ROOT/usr/share/wallpapers/BRASIL-Linux-Dark/contents/images" <<'PY'
import hashlib
import json
import struct
import sys
from pathlib import Path

light_plugin = json.loads(Path(sys.argv[1]).read_text())["KPlugin"]
dark_plugin = json.loads(Path(sys.argv[3]).read_text())["KPlugin"]
if light_plugin.get("Name") != "BRASIL Linux" or light_plugin.get("Id") != "BrasilLinux":
    raise SystemExit("Metadados do wallpaper claro inválidos.")
if dark_plugin.get("Name") != "BRASIL Linux — Escuro" or dark_plugin.get("Id") != "BrasilLinuxDark":
    raise SystemExit("Metadados do wallpaper escuro inválidos.")
for plugin in (light_plugin, dark_plugin):
    if plugin.get("License") != "LicenseRef-BRASIL-Linux-Artwork":
        raise SystemExit("Licença do wallpaper ausente ou inesperada.")

def jpeg_dimensions(path: Path) -> tuple[int, int]:
    sof_markers = {
        0xC0, 0xC1, 0xC2, 0xC3, 0xC5, 0xC6, 0xC7,
        0xC9, 0xCA, 0xCB, 0xCD, 0xCE, 0xCF,
    }
    with path.open("rb") as stream:
        if stream.read(2) != bytes((0xFF, 0xD8)):
            raise SystemExit(f"Arquivo não é JPEG: {path.name}")
        while True:
            byte = stream.read(1)
            if not byte:
                break
            if byte[0] != 0xFF:
                continue
            marker_data = stream.read(1)
            while marker_data == bytes((0xFF,)):
                marker_data = stream.read(1)
            if not marker_data:
                break
            marker = marker_data[0]
            if marker in (0xD8, 0xD9) or 0xD0 <= marker <= 0xD7 or marker == 0x01:
                continue
            length_data = stream.read(2)
            if len(length_data) != 2:
                break
            segment_length = struct.unpack(">H", length_data)[0]
            if segment_length < 2:
                break
            if marker in sof_markers:
                segment = stream.read(segment_length - 2)
                if len(segment) < 5:
                    break
                height, width = struct.unpack(">HH", segment[1:5])
                return width, height
            if marker == 0xDA:
                break
            stream.seek(segment_length - 2, 1)
    raise SystemExit(f"Não foi possível validar as dimensões JPEG: {path.name}")

light_images = Path(sys.argv[2])
dark_images = Path(sys.argv[4])
for theme_name, images in (("claro", light_images), ("escuro", dark_images)):
    files = sorted(path.name for path in images.iterdir() if path.is_file())
    if files != ["3840x2160.jpg"]:
        raise SystemExit(f"O tema {theme_name} deve conter somente o wallpaper fotográfico 4K: {files}")
    image = images / "3840x2160.jpg"
    if jpeg_dimensions(image) != (3840, 2160):
        raise SystemExit(f"Wallpaper {theme_name} não tem resolução 3840x2160.")
    if image.is_symlink() or image.stat().st_size < 100_000:
        raise SystemExit(f"Wallpaper {theme_name} está vazio, pequeno demais ou é link simbólico.")

if hashlib.sha256((light_images / "3840x2160.jpg").read_bytes()).digest() == hashlib.sha256((dark_images / "3840x2160.jpg").read_bytes()).digest():
    raise SystemExit("Os temas claro e escuro precisam usar imagens distintas.")
PY

TEST_ROOT="$TMP/root"
DEBIAN_WALLPAPER="$TEST_ROOT/usr/share/desktop-base/ceratopsian-theme/wallpaper"
BRASIL_WALLPAPER="$TEST_ROOT/usr/share/desktop-base/brasil-theme/wallpaper"
ALT_DIR="$TEST_ROOT/etc/alternatives"
ALT_ADMIN_DIR="$TEST_ROOT/var/lib/dpkg/alternatives"
mkdir -p "$DEBIAN_WALLPAPER" "$BRASIL_WALLPAPER" "$ALT_DIR" "$ALT_ADMIN_DIR" \
    "$TEST_ROOT/usr/share/wallpapers"
printf 'Debian wallpaper fixture\n' >"$DEBIAN_WALLPAPER/fixture"
printf 'BRASIL wallpaper fixture\n' >"$BRASIL_WALLPAPER/fixture"

alt() {
    update-alternatives --admindir "$ALT_ADMIN_DIR" --altdir "$ALT_DIR" "$@"
}

# Model the alternative registered by Debian desktop-base before this package.
alt --install "$TEST_ROOT/usr/share/wallpapers/DebianTheme" \
    desktop-plasma5-wallpaper "$DEBIAN_WALLPAPER" 50

# Configure registers BRASIL at priority 60 and makes it the automatic default.
DPKG_ROOT="$TEST_ROOT" sh "$ROOT/build/brasil-wallpaper/postinst" configure
CURRENT="$(alt --query desktop-plasma5-wallpaper | sed -n 's/^Value: //p')"
[[ "$CURRENT" == "$BRASIL_WALLPAPER" ]]

# The dark wallpaper is installed as a separately selectable Plasma package directory.
[[ -s "$PACKAGE_ROOT/usr/share/wallpapers/BRASIL-Linux-Dark/metadata.json" ]]
[[ -d "$PACKAGE_ROOT/usr/share/wallpapers/BRASIL-Linux-Dark/contents/images" ]]
[[ ! -L "$PACKAGE_ROOT/usr/share/wallpapers/BRASIL-Linux-Dark" ]]

SYNC_SCRIPT="$PACKAGE_ROOT/usr/libexec/brasil-wallpaper-sync"
AUTOSTART_FILE="$PACKAGE_ROOT/etc/xdg/autostart/brasil-wallpaper-sync.desktop"
[[ -x "$SYNC_SCRIPT" ]]
[[ -s "$AUTOSTART_FILE" ]]
grep -Fqx 'Exec=/usr/libexec/brasil-wallpaper-sync' "$AUTOSTART_FILE"
grep -Fqx 'OnlyShowIn=KDE;' "$AUTOSTART_FILE"

python3 - "$SYNC_SCRIPT" "$TMP" <<'PY'
import json
import os
import subprocess
import sys
from pathlib import Path

script = Path(sys.argv[1])
work = Path(sys.argv[2]) / "wallpaper-sync-test"
home = work / "home"
config = home / ".config"
colors = home / ".local" / "share" / "color-schemes"
light = work / "light" / "contents" / "images"
dark = work / "dark" / "contents" / "images"
custom = work / "custom.svg"
for directory in (config, colors, light, dark):
    directory.mkdir(parents=True, exist_ok=True)
for directory in (light, dark):
    (directory / "3840x2160.jpg").write_text("<svg/>")
custom.write_text("<svg/>")

(colors / "BreezeDark.colors").write_text(
    "[Colors:Window]\nBackgroundNormal=30,35,40\n"
)
(colors / "BreezeLight.colors").write_text(
    "[Colors:Window]\nBackgroundNormal=245,245,245\n"
)
env = os.environ.copy()
env.update({
    "HOME": str(home),
    "XDG_DATA_HOME": str(home / ".local" / "share"),
    "XDG_DATA_DIRS": str(work / "system-data"),
    "BRASIL_WALLPAPER_LIGHT_DIR": str(light),
    "BRASIL_WALLPAPER_DARK_DIR": str(dark),
})

def set_settings(scheme, image):
    (config / "kdeglobals").write_text(
        f"[General]\nColorScheme={scheme}\n"
    )
    (config / "plasma-org.kde.plasma.desktop-appletsrc").write_text(
        "[Containments][1]\nwallpaperplugin=org.kde.image\n"
        "[Containments][1][Wallpaper][org.kde.image][General]\n"
        f"Image={image.as_uri()}\n"
    )

def run():
    result = subprocess.run(
        [sys.executable, str(script), "--once", "--dry-run"],
        env=env,
        check=True,
        capture_output=True,
        text=True,
    )
    return json.loads(result.stdout)

set_settings("BreezeDark", light / "3840x2160.jpg")
result = run()
expected_dark = (dark / "3840x2160.jpg").as_uri()
if result["dark_scheme"] is not True:
    raise SystemExit("O esquema de cores escuro não foi detectado.")
if result["changes"].get((light / "3840x2160.jpg").as_uri()) != expected_dark:
    raise SystemExit("O wallpaper BRASIL não foi alterado de claro para escuro.")

set_settings("BreezeLight", dark / "3840x2160.jpg")
result = run()
expected_light = (light / "3840x2160.jpg").as_uri()
if result["dark_scheme"] is not False:
    raise SystemExit("O esquema de cores claro não foi detectado.")
if result["changes"].get((dark / "3840x2160.jpg").as_uri()) != expected_light:
    raise SystemExit("O wallpaper BRASIL não foi alterado de escuro para claro.")

set_settings("BreezeDark", custom)
result = run()
if result["changes"]:
    raise SystemExit("O sincronizador alteraria um wallpaper personalizado.")
PY
# The light default remains managed only through Debian's existing alternative.
[[ ! -e "$TEST_ROOT/usr/share/wallpapers/BRASIL" ]]
[[ ! -L "$TEST_ROOT/usr/share/wallpapers/BRASIL" ]]

# A manually selected wallpaper must not be overridden by package configuration.
alt --set desktop-plasma5-wallpaper "$DEBIAN_WALLPAPER"
DPKG_ROOT="$TEST_ROOT" sh "$ROOT/build/brasil-wallpaper/postinst" configure
CURRENT="$(alt --query desktop-plasma5-wallpaper | sed -n 's/^Value: //p')"
[[ "$CURRENT" == "$DEBIAN_WALLPAPER" ]]

# Returning to automatic mode restores the higher-priority BRASIL default.
alt --auto desktop-plasma5-wallpaper
CURRENT="$(alt --query desktop-plasma5-wallpaper | sed -n 's/^Value: //p')"
[[ "$CURRENT" == "$BRASIL_WALLPAPER" ]]

# Removing the package removes only its alternative and restores Debian.
DPKG_ROOT="$TEST_ROOT" sh "$ROOT/build/brasil-wallpaper/postrm" remove
CURRENT="$(alt --query desktop-plasma5-wallpaper | sed -n 's/^Value: //p')"
[[ "$CURRENT" == "$DEBIAN_WALLPAPER" ]]
if alt --query desktop-plasma5-wallpaper |
    grep -Fq "$BRASIL_WALLPAPER"; then
    echo "A alternativa BRASIL permaneceu registrada após remoção." >&2
    exit 1
fi

echo "Pacote de wallpaper BRASIL: instalação, prioridade, preferência manual e reversão aprovadas."
