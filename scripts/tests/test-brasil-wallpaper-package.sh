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
WALLPAPER_DEPENDS="$(dpkg-deb -f "$PACKAGE" Depends)"
[[ "$WALLPAPER_DEPENDS" == *"desktop-base"* ]]
[[ "$WALLPAPER_DEPENDS" == *"python3"* ]]
if [[ "$WALLPAPER_DEPENDS" == *"plasma-workspace"* ]]; then
    echo "O pacote de wallpaper compartilhado não pode depender do KDE Plasma." >&2
    exit 1
fi
SHARED_WALLPAPER_DIR="$PACKAGE_ROOT/usr/share/backgrounds/brasil-linux"
[[ -s "$SHARED_WALLPAPER_DIR/brasil-wallpaper-claro.jpg" ]]
[[ -s "$SHARED_WALLPAPER_DIR/brasil-wallpaper-escuro.jpg" ]]
[[ -s "$SHARED_WALLPAPER_DIR/brasil-wallpaper-claro-1366x768.jpg" ]]
[[ -s "$SHARED_WALLPAPER_DIR/brasil-wallpaper-escuro-1366x768.jpg" ]]

python3 - "$PACKAGE_ROOT/usr/share/desktop-base/brasil-theme/wallpaper/metadata.json" \
    "$PACKAGE_ROOT/usr/share/desktop-base/brasil-theme/wallpaper/contents/images" \
    "$PACKAGE_ROOT/usr/share/wallpapers/BRASIL-Linux-Dark/metadata.json" \
    "$PACKAGE_ROOT/usr/share/wallpapers/BRASIL-Linux-Dark/contents/images" <<'PY'
import json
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

def jpeg_dimensions(path):
    data = path.read_bytes()
    if not data.startswith(b"\xff\xd8"):
        raise SystemExit(f"Arquivo não é JPEG válido: {path}")
    sof_markers = {0xC0, 0xC1, 0xC2, 0xC3, 0xC5, 0xC6, 0xC7, 0xC9, 0xCA, 0xCB, 0xCD, 0xCE, 0xCF}
    offset = 2
    while offset < len(data):
        if data[offset] != 0xFF:
            offset += 1
            continue
        while offset < len(data) and data[offset] == 0xFF:
            offset += 1
        if offset >= len(data):
            break
        marker = data[offset]
        offset += 1
        if marker in {0xD8, 0xD9, 0x01, *range(0xD0, 0xD8)}:
            continue
        if offset + 2 > len(data):
            break
        segment_length = int.from_bytes(data[offset:offset + 2], "big")
        if marker in sof_markers:
            height = int.from_bytes(data[offset + 3:offset + 5], "big")
            width = int.from_bytes(data[offset + 5:offset + 7], "big")
            return width, height
        if segment_length < 2:
            break
        offset += segment_length
    raise SystemExit(f"Dimensões JPEG não encontradas: {path}")

for theme_name, images in (("claro", Path(sys.argv[2])), ("escuro", Path(sys.argv[4]))):
    expected = {"1920x1080.jpg": (1920, 1080), "1366x768.jpg": (1366, 768)}
    for filename, dimensions in expected.items():
        image = images / filename
        if not image.is_file() or jpeg_dimensions(image) != dimensions:
            raise SystemExit(f"Wallpaper fotográfico {theme_name}/{filename} ausente ou com dimensão incorreta.")
    default = images / "default-wallpaper"
    if not default.is_symlink() or default.resolve() != images / "1920x1080.jpg":
        raise SystemExit(f"default-wallpaper inválido no tema {theme_name}.")
    shipped_images = {path.name for path in images.iterdir() if path.suffix.lower() in {".jpg", ".jpeg", ".png", ".svg"}}
    if shipped_images != set(expected):
        raise SystemExit(f"O tema {theme_name} não contém exatamente as duas resoluções esperadas.")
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
    (directory / "1920x1080.jpg").write_bytes(b"\xff\xd8test\xff\xd9")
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

set_settings("BreezeDark", light / "1920x1080.jpg")
result = run()
expected_dark = (dark / "1920x1080.jpg").as_uri()
if result["dark_scheme"] is not True:
    raise SystemExit("O esquema de cores escuro não foi detectado.")
if result["changes"].get((light / "1920x1080.jpg").as_uri()) != expected_dark:
    raise SystemExit("O wallpaper BRASIL não foi alterado de claro para escuro.")

set_settings("BreezeLight", dark / "1920x1080.jpg")
result = run()
expected_light = (light / "1920x1080.jpg").as_uri()
if result["dark_scheme"] is not False:
    raise SystemExit("O esquema de cores claro não foi detectado.")
if result["changes"].get((dark / "1920x1080.jpg").as_uri()) != expected_light:
    raise SystemExit("O wallpaper BRASIL não foi alterado de escuro para claro.")

set_settings("BreezeLight", light / "3840x2160.svg")
result = run()
expected_light = (light / "1920x1080.jpg").as_uri()
if result["changes"].get((light / "3840x2160.svg").as_uri()) != expected_light:
    raise SystemExit("O wallpaper SVG legado não foi migrado para o JPEG claro.")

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
