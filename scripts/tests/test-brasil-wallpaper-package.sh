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

python3 - "$PACKAGE_ROOT/usr/share/desktop-base/brasil-theme/wallpaper/metadata.json" \
    "$PACKAGE_ROOT/usr/share/desktop-base/brasil-theme/wallpaper/contents/images" \
    "$PACKAGE_ROOT/usr/share/wallpapers/BRASIL-Linux-Dark/metadata.json" \
    "$PACKAGE_ROOT/usr/share/wallpapers/BRASIL-Linux-Dark/contents/images" <<'PY'
import json
import sys
import xml.etree.ElementTree as ET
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

expected_sizes = {
    "1920x1080": (1920, 1080),
    "2560x1440": (2560, 1440),
    "3840x2160": (3840, 2160),
    "7680x4320": (7680, 4320),
    "3840x2400": (3840, 2400),
    "3840x2560": (3840, 2560),
    "3840x2880": (3840, 2880),
    "5120x2160": (5120, 2160),
    "7680x2160": (7680, 2160),
    "2160x3840": (2160, 3840),
}
required_ids = {
    "brasil-linux-mark", "penguin-mascot", "penguin-body", "penguin-belly",
    "penguin-flipper-left", "penguin-flipper-right", "penguin-eye-left",
    "penguin-eye-right", "penguin-beak", "penguin-foot-left", "penguin-foot-right",
}
for theme_name, images, dark in (
    ("claro", Path(sys.argv[2]), False),
    ("escuro", Path(sys.argv[4]), True),
):
    for stem, size in expected_sizes.items():
        path = images / f"{stem}.svg"
        if not path.is_file():
            raise SystemExit(f"Variante {theme_name} ausente: {path.name}")
        text = path.read_text()
        root = ET.fromstring(text)
        if root.attrib.get("viewBox") != f"0 0 {size[0]} {size[1]}":
            raise SystemExit(f"ViewBox incompatível em {theme_name}/{path.name}")
        if root.attrib.get("width") != str(size[0]) or root.attrib.get("height") != str(size[1]):
            raise SystemExit(f"Dimensão incompatível em {theme_name}/{path.name}")
        if "BRASIL Linux" not in text or "SISTEMA OPERACIONAL LIVRE" not in text:
            raise SystemExit(f"Identidade visual ausente em {theme_name}/{path.name}")
        ids = {node.attrib.get("id") for node in root.iter()}
        if not required_ids.issubset(ids):
            raise SystemExit(f"Mascote pinguim incompleto em {theme_name}/{path.name}")
        if dark and 'stop-color="#071421"' not in text:
            raise SystemExit(f"Paleta escura ausente em {path.name}")
        if not dark and 'stop-color="#f5f7f0"' not in text:
            raise SystemExit(f"Paleta clara ausente em {path.name}")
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
    (directory / "1920x1080.svg").write_text("<svg/>")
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

set_settings("BreezeDark", light / "1920x1080.svg")
result = run()
expected_dark = (dark / "1920x1080.svg").as_uri()
if result["dark_scheme"] is not True:
    raise SystemExit("O esquema de cores escuro não foi detectado.")
if result["changes"].get((light / "1920x1080.svg").as_uri()) != expected_dark:
    raise SystemExit("O wallpaper BRASIL não foi alterado de claro para escuro.")

set_settings("BreezeLight", dark / "1920x1080.svg")
result = run()
expected_light = (light / "1920x1080.svg").as_uri()
if result["dark_scheme"] is not False:
    raise SystemExit("O esquema de cores claro não foi detectado.")
if result["changes"].get((dark / "1920x1080.svg").as_uri()) != expected_light:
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
