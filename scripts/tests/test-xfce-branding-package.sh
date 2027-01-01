#!/usr/bin/env bash
set -Eeuo pipefail

trap 'status=$?; echo "ERRO: test-xfce-branding-package.sh falhou na linha ${LINENO}: ${BASH_COMMAND} (status ${status})." >&2; exit "$status"' ERR

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

for command in dpkg-deb sha256sum bash grep python3; do
    command -v "$command" >/dev/null || {
        echo "Dependência ausente para testar a personalização Xfce: $command" >&2
        exit 1
    }
done

OUTPUT="$TMP/packages"
bash "$ROOT/scripts/build-brasil-packages.sh" "$OUTPUT" >/dev/null
WALLPAPER_PACKAGE="$(find "$OUTPUT" -maxdepth 1 -type f -name 'brasil-wallpaper_*.deb' -print -quit)"
XFCE_PACKAGE="$(find "$OUTPUT" -maxdepth 1 -type f -name 'brasil-xfce-branding_*.deb' -print -quit)"
[[ -s "$WALLPAPER_PACKAGE" && -s "$XFCE_PACKAGE" ]]

WALLPAPER_ROOT="$TMP/wallpaper"
XFCE_ROOT="$TMP/xfce"
dpkg-deb -x "$WALLPAPER_PACKAGE" "$WALLPAPER_ROOT"
dpkg-deb -x "$XFCE_PACKAGE" "$XFCE_ROOT"

# The signed APT package must carry the Flathub descriptor for upgrades on
# already-installed systems; postinst must not need network access.
FLATHUB_DESCRIPTOR="$XFCE_ROOT/usr/share/flatpak/remotes.d/flathub.flatpakrepo"
[[ -s "$FLATHUB_DESCRIPTOR" && ! -L "$FLATHUB_DESCRIPTOR" ]] || {
    echo "O pacote XFCE deve instalar o descriptor Flathub para sistemas existentes." >&2
    exit 1
}
python3 - "$FLATHUB_DESCRIPTOR" <<'PY'
import base64
import configparser
import sys
from urllib.parse import urlsplit

parser = configparser.ConfigParser(interpolation=None)
if not parser.read(sys.argv[1], encoding="utf-8") or not parser.has_section("Flatpak Repo"):
    raise SystemExit("Descriptor Flathub ausente ou inválido no pacote XFCE.")
section = parser["Flatpak Repo"]
url = urlsplit(section.get("Url", "").strip())
if section.get("Title", "").strip().casefold() != "flathub":
    raise SystemExit("O pacote XFCE contém um descriptor que não identifica Flathub.")
if url.scheme != "https" or url.netloc != "dl.flathub.org" or url.path.rstrip("/") != "/repo":
    raise SystemExit("O descriptor Flathub do pacote não usa o endpoint oficial HTTPS.")
key = "".join(section.get("GPGKey", "").split())
if not base64.b64decode(key, validate=True):
    raise SystemExit("O descriptor Flathub do pacote não contém chave GPG.")
PY

REPORTER="$XFCE_ROOT/usr/libexec/brasil-linux/blackstar-bug-report.py"
REDACTOR="$XFCE_ROOT/usr/libexec/brasil-linux/blackstar-redact.py"
BRASIL_COMMAND="$XFCE_ROOT/usr/bin/brasil-bug-report"
REPORTER_DESKTOP="$XFCE_ROOT/usr/share/applications/blackstar-bug-report.desktop"
[[ -x "$REPORTER" && -s "$REDACTOR" ]]
[[ -L "$BRASIL_COMMAND" && "$(readlink "$BRASIL_COMMAND")" == "../libexec/brasil-linux/blackstar-bug-report.py" ]]
[[ -x "$BRASIL_COMMAND" ]]
"$BRASIL_COMMAND" --help >/dev/null
cmp -s "$ROOT/scripts/blackstar-bug-report.py" "$REPORTER"
cmp -s "$ROOT/scripts/blackstar-redact.py" "$REDACTOR"
[[ -s "$REPORTER_DESKTOP" ]]
grep -Fqx "Exec=/usr/bin/brasil-bug-report" "$REPORTER_DESKTOP"
grep -Fqx "Name=BRASIL — Relatar um problema" "$REPORTER_DESKTOP"

# Run the full archive/privacy and legacy desktop-backend tests against the
# files extracted from the .deb, exercising the packaged redactor in place.
BLACKSTAR_BUG_REPORT="$REPORTER" bash "$ROOT/scripts/tests/test-bug-report.sh"

WALLPAPER_DEPENDS="$(dpkg-deb -f "$WALLPAPER_PACKAGE" Depends)"
[[ "$WALLPAPER_DEPENDS" == *"desktop-base"* && "$WALLPAPER_DEPENDS" == *"python3"* ]]
if printf '%s\n' "$WALLPAPER_DEPENDS" | grep -Fq "plasma-workspace"; then
    echo "O pacote de wallpapers compartilhados não pode depender do Plasma." >&2
    exit 1
fi

XFCE_DEPENDS="$(dpkg-deb -f "$XFCE_PACKAGE" Depends)"
for dependency in brasil-wallpaper xfce4 thunar-archive-plugin file-roller thunar-volman gvfs gvfs-backends xfce4-terminal python3 python3-gi gir1.2-gtk-3.0 xfce4-power-manager xfce4-pulseaudio-plugin network-manager-gnome lightdm lightdm-gtk-greeter zenity mate-polkit breeze-icon-theme xdg-desktop-portal xdg-desktop-portal-gtk gsettings-desktop-schemas dconf-gsettings-backend libglib2.0-bin desktop-file-utils pkexec system-config-printer blueman pavucontrol gnome-software gnome-software-plugin-deb gnome-software-plugin-flatpak gnome-software-plugin-fwupd flatpak fwupd fwupd-amd64-signed; do
    [[ "$XFCE_DEPENDS" == *"$dependency"* ]] || {
        echo "Dependência obrigatória ausente do perfil Xfce: $dependency" >&2
        exit 1
    }
done
XFCE_SUGGESTS="$(dpkg-deb -f "$XFCE_PACKAGE" Suggests)"
[[ "$XFCE_SUGGESTS" == *"wine"* ]] || {
    echo "O perfil Xfce deve informar Wine como componente opcional instalado sob demanda." >&2
    exit 1
}
if printf '%s\n' "$XFCE_DEPENDS" | grep -Eiq 'mate-desktop-environment|mate-session-manager|mate-panel'; then
    echo "O pacote Xfce pode usar mate-polkit, mas não deve instalar o ambiente MATE." >&2
    exit 1
fi
if printf '%s\n' "$XFCE_DEPENDS" | grep -Eiq 'task-xfce-desktop|sddm|plasma-workspace|kdialog|task-kde-desktop'; then
    echo "O perfil Xfce não pode depender de metatarefas KDE/SDDM nem de componentes Plasma." >&2
    exit 1
fi
EXPECTED_XFCE_VERSION="$(sed -n '/^Version: /s/^Version: //p' "$ROOT/build/brasil-xfce-branding/control")"
[[ -n "$EXPECTED_XFCE_VERSION" ]]
[[ "$(dpkg-deb -f "$XFCE_PACKAGE" Version)" == "$EXPECTED_XFCE_VERSION" ]]
# Notifications use the daemon already shipped in the single XFCE desktop profile.
grep -Fxq 'xfce4-notifyd' "$ROOT/build/packages/desktop.list.chroot"

if [[ "${1:-}" == "--apt-simulate" ]]; then
    apt-get install --simulate --no-install-recommends "$WALLPAPER_PACKAGE" "$XFCE_PACKAGE"
    apt-get install --simulate --no-install-recommends wine
elif [[ "$#" -gt 0 ]]; then
    echo "Uso: $0 [--apt-simulate]" >&2
    exit 2
fi

for image in \
    "$WALLPAPER_ROOT/usr/share/backgrounds/brasil-linux/brasil-wallpaper-claro.jpg" \
    "$WALLPAPER_ROOT/usr/share/backgrounds/brasil-linux/brasil-wallpaper-escuro.jpg"; do
    [[ -s "$image" ]] || {
        echo "Imagem de fundo compartilhada ausente: $image" >&2
        exit 1
    }
    head -c 2 "$image" | grep -q $'\xff\xd8' || {
        echo "Imagem de fundo compartilhada não é JPEG: $image" >&2
        exit 1
    }
done

DESKTOP_XML="$XFCE_ROOT/etc/skel/.config/xfce4/xfconf/xfce-perchannel-xml/xfce4-desktop.xml"
PANEL_XML="$XFCE_ROOT/etc/skel/.config/xfce4/xfconf/xfce-perchannel-xml/xfce4-panel.xml"
NM_APPLET_AUTOSTART="$XFCE_ROOT/etc/skel/.config/autostart/nm-applet.desktop"
GTK_SETTINGS="$XFCE_ROOT/etc/skel/.config/gtk-3.0/settings.ini"
GTK4_SETTINGS="$XFCE_ROOT/etc/skel/.config/gtk-4.0/settings.ini"
THUNAR_XML="$XFCE_ROOT/etc/skel/.config/xfce4/xfconf/xfce-perchannel-xml/thunar.xml"
THUNAR_VOLMAN_XML="$XFCE_ROOT/etc/skel/.config/xfce4/xfconf/xfce-perchannel-xml/thunar-volman.xml"
GTK_THEME="$XFCE_ROOT/usr/share/themes/BRASIL-Classico"
XFWM_THEME="$GTK_THEME/xfwm4"
DARK_THEME="$XFCE_ROOT/usr/share/themes/BRASIL-Classico-Escuro"
DARK_XFWM_THEME="$DARK_THEME/xfwm4"
MENU_ICON="$XFCE_ROOT/usr/share/icons/hicolor/scalable/apps/brasil-linux-menu.svg"

XSETTINGS_XML="$XFCE_ROOT/etc/skel/.config/xfce4/xfconf/xfce-perchannel-xml/xsettings.xml"
XFWM_XML="$XFCE_ROOT/etc/skel/.config/xfce4/xfconf/xfce-perchannel-xml/xfwm4.xml"
LIGHTDM_CONF="$XFCE_ROOT/etc/lightdm/lightdm.conf.d/50-brasil-linux.conf"
GREETER_CONF="$XFCE_ROOT/etc/xdg/lightdm/lightdm-gtk-greeter.conf.d/50-brasil-linux.conf"
for file in "$DESKTOP_XML" "$XSETTINGS_XML" "$XFWM_XML" "$THUNAR_XML" "$THUNAR_VOLMAN_XML" "$LIGHTDM_CONF" "$GREETER_CONF"; do
    [[ -s "$file" ]] || {
        echo "Configuração nativa Xfce/LightDM ausente no pacote: $file" >&2
        exit 1
    }
done

WINDOWS_RUN="$XFCE_ROOT/usr/libexec/brasil-linux/brasil-windows-run"
WINDOWS_INSTALL="$XFCE_ROOT/usr/libexec/brasil-linux/install-wine-support"
WINDOWS_DESKTOP="$XFCE_ROOT/usr/share/applications/brasil-windows-run.desktop"
MIMEAPPS="$XFCE_ROOT/usr/share/applications/mimeapps.list"
for file in "$WINDOWS_RUN" "$WINDOWS_INSTALL" "$WINDOWS_DESKTOP" "$MIMEAPPS"; do
    [[ -s "$file" ]] || {
        echo "Integração gráfica do Wine ausente do pacote: $file" >&2
        exit 1
    }
done
[[ -x "$WINDOWS_RUN" && -x "$WINDOWS_INSTALL" ]]
grep -Fq '/usr/bin/apt-get -o APT::Update::Error-Mode=any update' "$WINDOWS_INSTALL"
grep -Fq '/usr/bin/apt-get install --yes --no-install-recommends wine' "$WINDOWS_INSTALL"
grep -Fq 'EUID' "$WINDOWS_INSTALL"
grep -Fq 'Este instalador não aceita argumentos.' "$WINDOWS_INSTALL"
grep -Fq 'Exec=/usr/libexec/brasil-linux/brasil-windows-run %f' "$WINDOWS_DESKTOP"
grep -Fq 'Terminal=false' "$WINDOWS_DESKTOP"
grep -Fq 'application/x-ms-dos-executable' "$WINDOWS_DESKTOP"
grep -Fq 'application/x-msi' "$WINDOWS_DESKTOP"
grep -Fq 'application/x-ms-dos-executable=brasil-windows-run.desktop;' "$MIMEAPPS"
grep -Fq 'application/x-msi=brasil-windows-run.desktop;' "$MIMEAPPS"

START_MENU_APP="$XFCE_ROOT/usr/libexec/brasil-linux/brasil-start-menu"
grep -Fq 'Busque: internet, texto, Wi-Fi, tela...' "$START_MENU_APP"
grep -Fq 'value="/usr/share/applications/brasil-comecar.desktop"' "$PANEL_XML"
grep -Fq 'Resultados da pesquisa' "$START_MENU_APP"
grep -Fq 'Programas mais usados' "$START_MENU_APP"
grep -Fq 'Ver todos os programas' "$START_MENU_APP"
if grep -Fq '("terminal",)' "$START_MENU_APP"; then
    echo "O terminal não deve ser um programa de destaque para iniciantes." >&2
    exit 1
fi
START_MENU_APP="$XFCE_ROOT/usr/libexec/brasil-linux/brasil-start-menu"
START_MENU_DESKTOP="$XFCE_ROOT/usr/share/applications/brasil-start-menu.desktop"
for file in "$PANEL_XML" "$NM_APPLET_AUTOSTART" "$START_MENU_APP" "$START_MENU_DESKTOP" "$GTK_SETTINGS" "$GTK4_SETTINGS" "$GTK_THEME/index.theme" "$GTK_THEME/gtk-3.0/gtk.css" "$MENU_ICON"; do
    [[ -s "$file" ]] || {
        echo "Ativo BRASIL Clássico ausente no pacote: $file" >&2
        exit 1
    }
done
grep -Fqx 'Exec=/usr/bin/nm-applet --indicator' "$NM_APPLET_AUTOSTART"
grep -Fqx 'TryExec=/usr/bin/nm-applet' "$NM_APPLET_AUTOSTART"
grep -Fqx 'OnlyShowIn=XFCE;' "$NM_APPLET_AUTOSTART"
grep -Fqx 'NoDisplay=true' "$NM_APPLET_AUTOSTART"
[[ -x "$START_MENU_APP" ]] || {
    echo "O aplicativo do menu BRASIL precisa ser executável." >&2
    exit 1
}
for file in "$DARK_THEME/index.theme" "$DARK_THEME/gtk-3.0/gtk.css" "$DARK_XFWM_THEME/themerc" "$DARK_XFWM_THEME/README"; do
    [[ -s "$file" ]] || {
        echo "Ativo do tema escuro ausente no pacote: $file" >&2
        exit 1
    }
done
grep -Fq 'Name=BRASIL Clássico' "$GTK_THEME/index.theme"
grep -Fq 'GtkTheme=BRASIL-Classico' "$GTK_THEME/index.theme"
grep -Fq 'Name=BRASIL Clássico Escuro' "$DARK_THEME/index.theme"
grep -Fq 'GtkTheme=BRASIL-Classico-Escuro' "$DARK_THEME/index.theme"
grep -Fq 'IconTheme=BRASIL' "$GTK_THEME/index.theme"
grep -Fq 'IconTheme=BRASIL' "$DARK_THEME/index.theme"
grep -Fq 'gtk-icon-theme-name=BRASIL' "$GTK_SETTINGS"
grep -Fq 'gtk-icon-theme-name=BRASIL' "$GTK4_SETTINGS"
# Both appearance variants must expose a visible keyboard-focus treatment.
LIGHT_CSS="$GTK_THEME/gtk-3.0/gtk.css"
DARK_CSS="$DARK_THEME/gtk-3.0/gtk.css"
grep -Fq 'headerbar:backdrop label' "$LIGHT_CSS"
grep -Fq 'color: #17364b;' "$LIGHT_CSS"
for css in "$LIGHT_CSS" "$DARK_CSS"; do
    grep -Fq 'button:focus' "$css"
    grep -Fq 'menuitem:focus' "$css"
    grep -Fq 'check:focus' "$css"
    grep -Fq 'radio:focus' "$css"
    grep -Fq 'switch:focus' "$css"
    grep -Fq 'box-shadow: 0 0 0 2px' "$css"
done
python3 - "$LIGHT_CSS" "$DARK_CSS" <<'PY'
import re
import sys
from pathlib import Path


def rgb_luminance(color):
    values = [int(color[index : index + 2], 16) / 255 for index in (1, 3, 5)]
    linear = [
        value / 12.92 if value <= 0.04045 else ((value + 0.055) / 1.055) ** 2.4
        for value in values
    ]
    return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]


def contrast(foreground, background):
    a, b = rgb_luminance(foreground), rgb_luminance(background)
    return (max(a, b) + 0.05) / (min(a, b) + 0.05)


for path, expected_foreground in ((Path(sys.argv[1]), "#17364b"), (Path(sys.argv[2]), "#ffffff")):
    css = path.read_text(encoding="utf-8")
    header = re.search(r"headerbar,\s*\.titlebar\s*\{([^}]*)\}", css)
    labels = re.search(r"headerbar label,\s*\.titlebar label\s*\{([^}]*)\}", css)
    if header is None or labels is None:
        raise SystemExit(f"Regra de barra de título incompleta: {path}")
    foreground = re.search(r"color:\s*(#[0-9a-fA-F]{6})", labels.group(1))
    gradient = re.search(r"background-image:\s*linear-gradient\([^;]+", header.group(1))
    if foreground is None or gradient is None or foreground.group(1).lower() != expected_foreground:
        raise SystemExit(f"Paleta de barra de título incorreta: {path}")
    stops = re.findall(r"#[0-9a-fA-F]{6}", gradient.group(0))
    if not stops or min(contrast(foreground.group(1), color) for color in stops) < 4.5:
        raise SystemExit(f"Contraste WCAG AA insuficiente na barra de título GTK: {path}")
def extract_rule(css, selector_pattern, description):
    match = re.search(selector_pattern + r"\s*\{([^}]*)\}", css, flags=re.DOTALL)
    if match is None:
        raise SystemExit(f"Regra GTK ausente: {description}")
    return match.group(1)


def check_gradient_contrast(block, foreground, description):
    gradient = re.search(r"background-image:\s*linear-gradient\(([^;]+)\)", block)
    if gradient is None:
        raise SystemExit(f"Gradiente GTK ausente: {description}")
    stops = re.findall(r"#[0-9a-fA-F]{6}", gradient.group(1))
    if not stops or min(contrast(foreground, color) for color in stops) < 4.5:
        raise SystemExit(f"Contraste WCAG AA insuficiente: {description}")


for path, foreground, dark_mode in (
    (Path(sys.argv[1]), "#17364b", False),
    (Path(sys.argv[2]), "#ffffff", True),
):
    css = path.read_text(encoding="utf-8")
    active_header = extract_rule(css, r"headerbar,\s*\.titlebar", "barra de título ativa")
    active_labels = extract_rule(css, r"headerbar label,\s*\.titlebar label", "texto da barra de título ativa")
    if not re.search(r"color:\s*" + re.escape(foreground) + r"\b", active_labels):
        raise SystemExit(f"Cor do texto da barra de título incorreta: {path}")
    check_gradient_contrast(active_header, foreground, f"{path}: barra ativa")

    backdrop_header = extract_rule(css, r"headerbar:backdrop,\s*\.titlebar:backdrop", "barra inativa")
    if dark_mode:
        backdrop_labels = extract_rule(css, r"headerbar label,\s*\.titlebar label", "texto da barra inativa escura")
        backdrop_foreground = "#ffffff"
    else:
        backdrop_labels = extract_rule(css, r"headerbar:backdrop label,\s*\.titlebar:backdrop label", "texto da barra inativa clara")
        backdrop_foreground = "#17364b"
    if not re.search(r"color:\s*" + re.escape(backdrop_foreground) + r"\b", backdrop_labels):
        raise SystemExit(f"Cor do texto da barra inativa incorreta: {path}")
    check_gradient_contrast(backdrop_header, backdrop_foreground, f"{path}: barra inativa")

    titlebutton_rules = (
        (r"headerbar button\.titlebutton,\s*\.titlebar button\.titlebutton", foreground, "controle da barra"),
        (r"headerbar button\.titlebutton:hover,\s*\.titlebar button\.titlebutton:hover", foreground, "controle hover"),
        (r"headerbar button\.titlebutton:active,\s*\.titlebar button\.titlebutton:active", foreground, "controle pressionado"),
    )
    for selector, button_foreground, label in titlebutton_rules:
        block = extract_rule(css, selector, label)
        check_gradient_contrast(block, button_foreground, f"{path}: {label}")

    for selector, label in (
        (r"headerbar button\.titlebutton\.close,\s*\.titlebar button\.titlebutton\.close", "fechar"),
        (r"headerbar button\.titlebutton\.close:hover,\s*\.titlebar button\.titlebutton\.close:hover", "fechar hover"),
        (r"headerbar button\.titlebutton\.close:active,\s*\.titlebar button\.titlebutton\.close:active", "fechar pressionado"),
    ):
        block = extract_rule(css, selector, label)
        check_gradient_contrast(block, "#ffffff", f"{path}: {label}")

print("GTK3 BRASIL: contraste WCAG AA validado em barras ativas/inativas e controles CSD normais, hover, pressionados e fechar.")
PY
python3 - "$THUNAR_XML" <<'PY'
import sys
import xml.etree.ElementTree as ET

root = ET.parse(sys.argv[1]).getroot()
if root.tag != "channel" or root.get("name") != "thunar":
    raise SystemExit("Canal Xfconf do Thunar inválido.")

expected = {
    "last-view": ("string", "ThunarDetailsView"),
    "last-side-pane": ("string", "ThunarShortcutsPane"),
    "last-location-bar": ("string", "ThunarLocationButtons"),
    "last-details-view-column-order": ("string", "THUNAR_COLUMN_NAME,THUNAR_COLUMN_SIZE,THUNAR_COLUMN_TYPE,THUNAR_COLUMN_DATE_MODIFIED"),
    "last-details-view-visible-columns": ("string", "THUNAR_COLUMN_NAME,THUNAR_COLUMN_SIZE,THUNAR_COLUMN_TYPE,THUNAR_COLUMN_DATE_MODIFIED"),
    "last-menubar-visible": ("bool", "true"),
    "last-show-hidden": ("bool", "false"),
    "last-statusbar-visible": ("bool", "true"),
    "last-sort-column": ("string", "THUNAR_COLUMN_NAME"),
    "last-sort-order": ("string", "GTK_SORT_ASCENDING"),
    "last-window-maximized": ("bool", "true"),
    "misc-single-click": ("bool", "false"),
    "misc-confirm-move-to-trash": ("bool", "true"),
}
properties = {node.get("name"): node for node in root.findall("property")}
for name, (kind, value) in expected.items():
    node = properties.get(name)
    if node is None or node.get("type") != kind or node.get("value") != value:
        raise SystemExit(f"Preferência Thunar ausente ou incorreta: {name}")
print("Padrões do Thunar validados: detalhes, trilha de pastas, painel lateral e confirmação da lixeira.")
PY

python3 - "$THUNAR_VOLMAN_XML" <<'PY'
import sys
import xml.etree.ElementTree as ET

root = ET.parse(sys.argv[1]).getroot()
if root.tag != "channel" or root.get("name") != "thunar-volman":
    raise SystemExit("Canal Xfconf do gerenciador de mídias removíveis inválido.")

expected = {
    "automount-drives": "true",
    "automount-media": "true",
    "autobrowse": "true",
    "autoopen": "false",
    "autorun": "false",
}
for name, value in expected.items():
    group = root.find(f"property[@name='{name}']")
    enabled = group.find("property[@name='enabled']") if group is not None else None
    if group is None or group.get("type") != "empty" or enabled is None:
        raise SystemExit(f"Configuração de mídia removível ausente: {name}")
    if enabled.get("type") != "bool" or enabled.get("value") != value:
        raise SystemExit(f"Configuração de mídia removível insegura/incorreta: {name}")
print("USB e mídias removíveis: montagem e abertura no Thunar habilitadas; execução automática desabilitada.")
PY

BRASIL_ICON_THEME="$XFCE_ROOT/usr/share/icons/BRASIL"
for icon_file in \
    index.theme \
    places/scalable/folder.svg \
    places/scalable/folder-documents.svg \
    places/scalable/folder-download.svg \
    places/scalable/folder-pictures.svg \
    places/scalable/folder-music.svg \
    places/scalable/folder-videos.svg \
    places/scalable/user-home.svg \
    places/scalable/computer.svg \
    places/scalable/network-workgroup.svg \
    places/scalable/user-trash.svg \
    devices/scalable/drive-harddisk.svg \
    devices/scalable/drive-removable-media-usb.svg \
    devices/scalable/drive-optical.svg \
    status/scalable/network-wireless.svg \
    status/scalable/network-wired.svg \
    apps/24/nm-signal-00.svg \
    apps/24/nm-signal-25.svg \
    apps/24/nm-signal-50.svg \
    apps/24/nm-signal-75.svg \
    apps/24/nm-signal-100.svg \
    apps/24/nm-signal-00-symbolic.svg \
    apps/24/nm-signal-25-symbolic.svg \
    apps/24/nm-signal-50-symbolic.svg \
    apps/24/nm-signal-75-symbolic.svg \
    apps/24/nm-signal-100-symbolic.svg \
    apps/scalable/nm-signal-00.svg \
    apps/scalable/nm-signal-25.svg \
    apps/scalable/nm-signal-50.svg \
    apps/scalable/nm-signal-75.svg \
    apps/scalable/nm-signal-100.svg \
    apps/scalable/nm-signal-00-symbolic.svg \
    apps/scalable/nm-signal-25-symbolic.svg \
    apps/scalable/nm-signal-50-symbolic.svg \
    apps/scalable/nm-signal-75-symbolic.svg \
    apps/scalable/nm-signal-100-symbolic.svg; do
    [[ -s "$BRASIL_ICON_THEME/$icon_file" ]] || {
        echo "Ícone BRASIL ausente no pacote: $icon_file" >&2
        exit 1
    }
done
grep -Fq 'Name=BRASIL' "$BRASIL_ICON_THEME/index.theme"
grep -Fq 'Inherits=breeze,hicolor' "$BRASIL_ICON_THEME/index.theme"
grep -Fq 'Context=FileSystems' "$BRASIL_ICON_THEME/index.theme"
grep -Fq 'Context=Devices' "$BRASIL_ICON_THEME/index.theme"
grep -Fq 'Context=Status' "$BRASIL_ICON_THEME/index.theme"
grep -Fq 'apps/24' "$BRASIL_ICON_THEME/index.theme"
grep -Fq '[apps/24]' "$BRASIL_ICON_THEME/index.theme"
grep -Fq 'Size=24' "$BRASIL_ICON_THEME/index.theme"
grep -Fq 'Type=Fixed' "$BRASIL_ICON_THEME/index.theme"
grep -Fq 'apps/scalable' "$BRASIL_ICON_THEME/index.theme"
grep -Fq 'Context=Applications' "$BRASIL_ICON_THEME/index.theme"
python3 - "$BRASIL_ICON_THEME" <<'PY'
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

root = Path(sys.argv[1])
icons = sorted(root.rglob("*.svg"))
if len(icons) < 20:
    raise SystemExit(f"A família BRASIL deveria ter pelo menos 20 ícones SVG; encontrados {len(icons)}.")
for icon in icons:
    try:
        node = ET.parse(icon).getroot()
    except (ET.ParseError, OSError) as exc:
        raise SystemExit(f"SVG inválido em {icon}: {exc}")
    if not node.tag.endswith("svg") or not node.get("viewBox"):
        raise SystemExit(f"SVG sem raiz ou viewBox escalável: {icon}")
# NetworkManager uses nm-signal-* application icons. Validate both the fixed
# panel-size artwork and the scalable fallback so signal states never diverge.
for apps, expected_viewbox, expected_dimensions in (
    (root / "apps" / "24", "0 0 24 24", ("24", "24")),
    (root / "apps" / "scalable", "0 0 64 64", ("64", "64")),
):
    for suffix, expected_active in (("00", 0), ("25", 1), ("50", 2), ("75", 3), ("100", 4)):
        for variant in ("", "-symbolic"):
            path = apps / f"nm-signal-{suffix}{variant}.svg"
            symbolic_path = apps / f"nm-signal-{suffix}-symbolic.svg"
            if not path.is_file():
                raise SystemExit(f"Ícone Wi-Fi NetworkManager ausente: {path.name}")
            node = ET.parse(path).getroot()
            dimensions = (node.get("width"), node.get("height"))
            if node.get("viewBox") != expected_viewbox or dimensions != expected_dimensions:
                raise SystemExit(f"Ícone Wi-Fi fora da dimensão esperada: {path.name}")
            ns = "{http://www.w3.org/2000/svg}"
            bars = node.findall(f".//{ns}rect")
            if len(bars) != 4:
                raise SystemExit(f"Ícone Wi-Fi deve conter quatro barras: {path.name}")
            gradients = {item.get("id"): item for item in node.findall(f".//{ns}linearGradient")}
            if not {"bar-active", "bar-inactive"}.issubset(gradients):
                raise SystemExit(f"Gradientes de sinal ativo/inativo ausentes: {path.name}")
            for gradient_id, expected_stops in (("bar-active", {"#ffffff", "#c5dbe8"}), ("bar-inactive", {"#b5c6cf", "#718b99"})):
                stops = {item.get("stop-color") for item in gradients[gradient_id].findall(f"{ns}stop")}
                if not expected_stops.issubset(stops):
                    raise SystemExit(f"Gradiente {gradient_id} sem contraste esperado: {path.name}")
            for index, bar in enumerate(bars):
                classes = set((bar.get("class") or "").split())
                active = index < expected_active
                expected_class = "signal-active" if active else "signal-inactive"
                expected_fill = "url(#bar-active)" if active else "url(#bar-inactive)"
                if "signal-bar" not in classes or expected_class not in classes or bar.get("fill") != expected_fill:
                    raise SystemExit(f"Estado da barra {index + 1} incorreto em {path.name}.")
                if bar.get("stroke") != "#123f5b":
                    raise SystemExit(f"Contorno de alto contraste ausente em {path.name}.")
            if variant == "" and path.read_bytes() != symbolic_path.read_bytes():
                raise SystemExit(f"Ícones regular e simbólico devem ser idênticos: {suffix}")
print("Ícones Wi-Fi NetworkManager validados: cinco níveis, barras progressivas em 24x24 e 64x64 e variantes regulares/simbólicas idênticas.")

PY
THEME_SELECTOR="$XFCE_ROOT/usr/libexec/brasil-linux/brasil-theme-selector"
THEME_SELECTOR_DESKTOP="$XFCE_ROOT/usr/share/applications/brasil-theme-selector.desktop"
[[ -x "$THEME_SELECTOR" && -s "$THEME_SELECTOR_DESKTOP" ]]
grep -Fq 'Name=Alternar tema BRASIL' "$THEME_SELECTOR_DESKTOP"
grep -Fq 'Exec=/usr/libexec/brasil-linux/brasil-theme-selector' "$THEME_SELECTOR_DESKTOP"
grep -Fq 'OnlyShowIn=XFCE;' "$THEME_SELECTOR_DESKTOP"
MIGRATION="$XFCE_ROOT/usr/libexec/brasil-linux/xfce-branding-migrate"
[[ -x "$MIGRATION" ]]
grep -Fq 'xfce-branding-1.0.25' "$MIGRATION"
grep -Fq 'nm-applet-modern-only-1.0.45' "$MIGRATION"
grep -Fq 'xfce-status-tray-icons-1.0.37' "$MIGRATION"
grep -Fq 'ensure_modern_networkmanager_autostart' "$MIGRATION"
grep -Fq 'restart_legacy_networkmanager_applet' "$MIGRATION"
grep -Fq 'kill -TERM "$pid"' "$MIGRATION"
grep -Fq 'nohup /usr/bin/nm-applet --indicator' "$MIGRATION"
grep -Fq 'NM_AUTOSTART_BACKUP_FILE="$NM_AUTOSTART_FILE.bak"' "$MIGRATION"
grep -Fq 'nm-applet-legacy-tray-cleanup-' "$MIGRATION"
grep -Fq 'known-legacy-items' "$MIGRATION"
grep -Fq 'hidden-legacy-items' "$MIGRATION"
grep -Fq 'network connection' "$MIGRATION"
grep -Fq 'miniaplicativo gerenciador de redes' "$MIGRATION"
grep -Fq 'rede | networkmanager' "$MIGRATION"
grep -Fq 'LC_ALL=C xfconf-query' "$MIGRATION"
grep -Fq 'nm-applet | network | rede | networkmanager | network-manager' "$MIGRATION"
grep -Fq 'NM_AUTOSTART_TEMPLATE=' "$MIGRATION"
grep -Fq 'NM_AUTOSTART_FILE="$CONFIG_HOME/autostart/nm-applet.desktop"' "$MIGRATION"
if grep -Fq 'is_nm_status_notifier_autostart' "$MIGRATION" || grep -Fq 'NM_SYSTEM_AUTOSTART' "$MIGRATION"; then
    echo "Migração não pode preservar o modo legado do NetworkManager." >&2
    exit 1
fi
grep -Fq 'THUNAR_PROPERTIES' "$MIGRATION"
grep -Fq 'BRASIL_THEME_SELECTOR' "$MIGRATION"
grep -Fq 'xfconf-query --channel xsettings' "$THEME_SELECTOR"
grep -Fq 'xfconf-query --channel xfwm4' "$THEME_SELECTOR"
grep -Fq 'set_gsettings_string gtk-theme "$theme"' "$THEME_SELECTOR"
grep -Fq 'set_gsettings_string color-scheme "$color_scheme"' "$THEME_SELECTOR"
grep -Fq 'update_gtk_settings_file gtk-4.0' "$THEME_SELECTOR"
for selector in 'headerbar' 'button:hover' 'entry' 'menuitem:hover' '.xfce4-panel' '#whiskermenu-window' '.categories.right' '.search-area' '.commands-area' '.thunar .sidebar'; do
    grep -Fq "$selector" "$DARK_THEME/gtk-3.0/gtk.css" || {
        echo "Estilo escuro incompleto; seletor não encontrado: $selector" >&2
        exit 1
    }
done
for theme_css in "$GTK_THEME/gtk-3.0/gtk.css" "$DARK_THEME/gtk-3.0/gtk.css"; do
    for selector in '.thunar toolbar button' '.thunar .path-bar > button' '.thunar .sidebar row:selected' '.thunar statusbar'; do
        grep -Fq "$selector" "$theme_css" || {
            echo "Integração visual do Thunar incompleta; seletor ausente: $selector" >&2
            exit 1
        }
    done
done

# Client-side titlebars need explicit, legible window-control states.
for theme_css in "$GTK_THEME/gtk-3.0/gtk.css" "$DARK_THEME/gtk-3.0/gtk.css"; do
    for selector in 'headerbar button.titlebutton' 'button.titlebutton.close:hover' 'button.titlebutton:active'; do
        grep -Fq "$selector" "$theme_css" || {
            echo "Controles de janela GTK incompletos; seletor ausente: $selector" >&2
            exit 1
        }
    done
    grep -Fq '.xfce4-panel .systray {' "$theme_css"
    grep -Fq 'border-left: none;' "$theme_css"
    grep -Fq '#pulseaudio-button > box > image' "$theme_css"
    grep -Fq -- '-gtk-icon-transform: scale(0.94);' "$theme_css"
    grep -Fq '#xfce4-power-manager-plugin image' "$theme_css"
    grep -Fq -- '-gtk-icon-transform: scale(0.86);' "$theme_css"
    if grep -Fq '#sn-button image' "$theme_css"; then
        echo "A escala global dos itens StatusNotifier deve permanecer sem transformações." >&2
        exit 1
    fi
done

# O menu de áudio deve manter visíveis os sliders de saída e microfone nos dois temas.
for theme_css in "$GTK_THEME/gtk-3.0/gtk.css" "$DARK_THEME/gtk-3.0/gtk.css"; do
    for selector in '#pulseaudio-button window scale {' '#pulseaudio-button window scale trough {' '#pulseaudio-button window scale highlight {' '#pulseaudio-button window scale slider {'; do
        grep -Fq "$selector" "$theme_css" || {
            echo "Estilo do controle de volume ausente: $selector em $theme_css" >&2
            exit 1
        }
    done
    grep -Fq 'min-width: 128px;' "$theme_css"
    grep -Fq 'min-height: 14px;' "$theme_css"
done
grep -Fq '@define-color theme_bg_color #202d39' "$DARK_THEME/gtk-3.0/gtk.css"
grep -Fq '@define-color theme_base_color #15212b' "$DARK_THEME/gtk-3.0/gtk.css"
grep -Fq 'active_text_color=#ffffff' "$DARK_XFWM_THEME/themerc"
grep -Fq '#153c56' "$DARK_XFWM_THEME/title-1-active.xpm"
python3 - "$DESKTOP_XML" <<'PY'
import sys
import xml.etree.ElementTree as ET

wallpaper = "/usr/share/backgrounds/brasil-linux/brasil-wallpaper-claro.jpg"
root = ET.parse(sys.argv[1]).getroot()

def prop(parent, name):
    matches = [node for node in parent.findall("property") if node.get("name") == name]
    if len(matches) != 1:
        raise SystemExit(f"Propriedade Xfconf ausente ou duplicada: {name}")
    return matches[0]

icons = prop(root, "desktop-icons")
if prop(icons, "style").get("value") != "2":
    raise SystemExit("A área de trabalho deve exibir ícones no estilo Files.")
file_icons = prop(icons, "file-icons")
for name in ("show-home", "show-filesystem", "show-removable", "show-trash"):
    if prop(file_icons, name).get("value") != "true":
        raise SystemExit(f"Ícone de área de trabalho não habilitado: {name}")
if prop(icons, "icon-size").get("value") != "48":
    raise SystemExit("O tamanho padrão dos ícones da área de trabalho deve ser 48 px.")

backdrop = prop(root, "backdrop")
screen = prop(backdrop, "screen0")
monitor = prop(screen, "monitor0")
for name in ("image-path", "last-image", "last-single-image"):
    if prop(monitor, name).get("value") != wallpaper:
        raise SystemExit(f"Fallback de wallpaper não configurado para monitor0: {name}")
workspace = prop(monitor, "workspace0")
if prop(workspace, "last-image").get("value") != wallpaper:
    raise SystemExit("Wallpaper XFCE 4.20 ausente em monitor0/workspace0/last-image.")
if prop(workspace, "image-style").get("value") != "5":
    raise SystemExit("O wallpaper deve usar o modo zoomed do XFCE.")

print("Configuração XFCE 4.20 validada: wallpaper compatível e ícones de área de trabalho explícitos.")
PY
python3 - "$PANEL_XML" <<'PY'
import sys
import xml.etree.ElementTree as ET

root = ET.parse(sys.argv[1]).getroot()
if root.tag != "channel" or root.get("name") != "xfce4-panel":
    raise SystemExit("Canal Xfconf do painel inválido.")

panels = [node for node in root.findall("property") if node.get("name") == "panels"]
if len(panels) != 1 or panels[0].get("type") != "array":
    raise SystemExit("O canal deve ter uma única propriedade panels do tipo array.")

panel_ids = [int(value.get("value")) for value in panels[0].findall("value")]
panel_nodes = [node for node in panels[0].findall("property") if node.get("name", "").startswith("panel-")]
if panel_ids != [1] or len(panel_nodes) != 1 or panel_nodes[0].get("name") != "panel-1":
    raise SystemExit("O ID do painel e sua configuração precisam estar no mesmo nó panels.")

panel = panel_nodes[0]
def prop(parent, name):
    matches = [node for node in parent.findall("property") if node.get("name") == name]
    if len(matches) != 1:
        raise SystemExit(f"Propriedade Xfconf ausente ou duplicada: {name}")
    return matches[0]

expected = {
    "position": "p=10;x=0;y=0",
    "size": "48",
    "icon-size": "32",
}
for name, value in expected.items():
    if prop(panel, name).get("value") != value:
        raise SystemExit(f"Configuração de painel incorreta: {name}={value}")

plugin_ids = [int(value.get("value")) for value in prop(panel, "plugin-ids").findall("value")]
if plugin_ids != [1, 8, 11, 12, 2, 3, 4, 5, 6, 7]:
    raise SystemExit("A ordem de menu, atalhos, tarefas e bandeja está incorreta.")

plugins_container = prop(root, "plugins")
plugins = [node for node in plugins_container.findall("property")]
names = [node.get("name") for node in plugins]
if len(names) != len(set(names)):
    raise SystemExit("O canal não pode declarar o mesmo plugin mais de uma vez.")
plugin_map = {node.get("name"): node for node in plugins}
systray = plugin_map["plugin-4"]
if systray.get("type") != "string" or systray.get("value") != "systray":
    raise SystemExit("O plugin original de bandeja XFCE deve ser preservado.")
systray_expected = {
    "icon-size": ("int", "0"),
    "size-max": ("uint", "24"),
    "single-row": ("bool", "true"),
    "square-icons": ("bool", "true"),
    "symbolic-icons": ("bool", "false"),
}
for name, (kind, value) in systray_expected.items():
    setting = prop(systray, name)
    if setting.get("type") != kind or setting.get("value") != value:
        raise SystemExit(f"Alinhamento da bandeja XFCE incorreto: {name}={value}")

for plugin_id in plugin_ids:
    if f"plugin-{plugin_id}" not in plugin_map:
        raise SystemExit(f"Configuração ausente para plugin-{plugin_id}.")

separator = plugin_map["plugin-3"]
if separator.get("type") != "string" or separator.get("value") != "separator":
    raise SystemExit("O separador expansível precisa ser um plugin string.")
if prop(separator, "expand").get("value") != "true":
    raise SystemExit("O separador não está configurado para expandir entre tarefas e bandeja.")
if prop(separator, "style").get("value") != "0":
    raise SystemExit("Estilo de separador incorreto.")

for plugin_id, desktop_file in (
    (8, "xfce4-file-manager.desktop"),
    (11, "org.gnome.Software.desktop"),
):
    items = prop(plugin_map[f"plugin-{plugin_id}"], "items")
    if desktop_file not in [value.get("value") for value in items.findall("value")]:
        raise SystemExit(f"Atalho fixo ausente: {desktop_file}")

print("Estrutura Xfconf do painel válida: painel único na borda inferior, IDs e plugins sem duplicações.")
PY
grep -Fq 'plugin-1" type="string" value="launcher"' "$PANEL_XML"
grep -Fq 'value="/usr/share/applications/brasil-start-menu.desktop"' "$PANEL_XML"
grep -Fq 'plugin-8" type="string" value="launcher"' "$PANEL_XML"
grep -Fq 'plugin-11" type="string" value="launcher"' "$PANEL_XML"
for launcher in xfce4-file-manager.desktop org.gnome.Software.desktop; do
    grep -Fq "value=\"$launcher\"" "$PANEL_XML" || {
        echo "Atalho fixo do painel ausente: $launcher" >&2
        exit 1
    }
done
grep -Fq 'value="tasklist"' "$PANEL_XML"
grep -Fq 'grouping" type="bool" value="true"' "$PANEL_XML"
grep -Fq 'show-labels" type="bool" value="true"' "$PANEL_XML"
for task_css in "$GTK_THEME/gtk-3.0/gtk.css" "$DARK_THEME/gtk-3.0/gtk.css"; do
    grep -Fq '.xfce4-panel .tasklist .toggle' "$task_css"
    grep -Fq '.xfce4-panel .tasklist .toggle:hover' "$task_css"
    grep -Fq '.tasklist .toggle:checked' "$task_css"
    grep -Fq '.tasklist .toggle:active' "$task_css"
    grep -Fq 'min-width: 48px' "$task_css"
    grep -Fq 'min-height: 42px' "$task_css"
    grep -Fq -- '-XfceTasklist-minimized-icon-lucency: 100' "$task_css"
    grep -Fq -- '-XfceTasklist-menu-max-width-chars: 44' "$task_css"
    grep -Fq 'border-bottom-color:' "$task_css"
done
for context_css in "$GTK_THEME/gtk-3.0/gtk.css" "$DARK_THEME/gtk-3.0/gtk.css"; do
    for selector in 'menuitem:focus' 'menuitem:checked' 'menuitem:disabled' 'menu separator' 'popover.background' 'messagedialog' '.message-dialog .dialog-action-area' 'button.suggested-action' 'button.destructive-action'; do
        grep -Fq "$selector" "$context_css" || {
            echo "Estilo de menu/diálogo ausente: $selector" >&2
            exit 1
        }
    done
    grep -Fq 'min-height: 26px' "$context_css"
    grep -Fq 'min-width: 84px' "$context_css"
done
for notify_css in "$GTK_THEME/gtk-3.0/gtk.css" "$DARK_THEME/gtk-3.0/gtk.css"; do
    for selector in '#XfceNotifyWindow.xfce4-notifyd' '#XfceNotifyWindow #summary' '#XfceNotifyWindow #body' '#XfceNotifyWindow button:hover' '#XfceNotifyWindow button:active' '#XfceNotifyWindow progressbar trough' '#XfceNotifyWindow progressbar progress'; do
        grep -Fq "$selector" "$notify_css" || {
            echo "Estilo de notificação XFCE ausente: $selector" >&2
            exit 1
        }
    done
    grep -Fq 'border-radius: 8px' "$notify_css"
done
grep -Fq 'show-handle" type="bool" value="false"' "$PANEL_XML"
grep -Fq 'digital-layout" type="uint" value="1"' "$PANEL_XML"
grep -Fq 'digital-time-format" type="string" value="%H:%M"' "$PANEL_XML"
grep -Fq 'digital-date-format" type="string" value="%d/%m/%Y"' "$PANEL_XML"
grep -Fq 'value="/usr/share/applications/brasil-start-menu.desktop"' "$PANEL_XML"
grep -Fq 'Exec=/usr/libexec/brasil-linux/brasil-start-menu' "$START_MENU_DESKTOP"
grep -Fq 'Icon=brasil-linux-menu' "$START_MENU_DESKTOP"
grep -Fq 'Gtk.Application' "$START_MENU_APP"
grep -Fq 'notify::gtk-theme-name' "$START_MENU_APP"
grep -Fq 'css = LIGHT_CSS + DARK_CSS' "$START_MENU_APP"
grep -Fq 'style.remove_class("dark")' "$START_MENU_APP"
grep -Fq 'style.add_class("dark")' "$START_MENU_APP"
grep -Fq 'Gio.DesktopAppInfo' "$START_MENU_APP"
grep -Fq 'computer:///' "$START_MENU_APP"
grep -Fq 'network:///' "$START_MENU_APP"
grep -Fq 'xfce4-session-logout' "$START_MENU_APP"
if grep -Fq 'shell=True' "$START_MENU_APP"; then
    echo "O menu BRASIL não deve iniciar comandos por shell." >&2
    exit 1
fi
grep -Fq 'gtk-theme-name=BRASIL-Classico' "$GTK_SETTINGS"
for desktop_css in "$GTK_THEME/gtk-3.0/gtk.css" "$DARK_THEME/gtk-3.0/gtk.css"; do
    for selector in 'XfdesktopIconView.view' 'XfdesktopIconView.view .label' 'XfdesktopIconView.view .label:active' 'XfdesktopIconView.view .label:selected' 'XfdesktopIconView.rubberband'; do
        grep -Fq "$selector" "$desktop_css" || {
            echo "Estilo de ícones da área de trabalho ausente: $selector" >&2
            exit 1
        }
    done
    grep -Fq 'color: #ffffff' "$desktop_css"
    grep -Fq 'text-shadow: 0 1px 3px #041725' "$desktop_css"
    if grep -Eq -- '-GtkWidget-focus-(line-width|padding)' "$desktop_css"; then
        echo "O tema contém propriedades GTK obsoletas que geram avisos de análise." >&2
        exit 1
    fi
done

grep -Fq 'background-image: linear-gradient' "$GTK_THEME/gtk-3.0/gtk.css"
for selector in '#whiskermenu-window' '.title-area' '.contents' '.categories.right' '.search-area' '.commands-area'; do
    grep -Fq "$selector" "$GTK_THEME/gtk-3.0/gtk.css" || {
        echo "Estilo do menu clássico ausente: $selector" >&2
        exit 1
    }
done
grep -Fq 'box-shadow: 0 9px 24px' "$GTK_THEME/gtk-3.0/gtk.css"
grep -Fq '<svg ' "$MENU_ICON"
grep -Fq '<circle cx="32" cy="30" r="29"' "$MENU_ICON"
MIGRATION="$XFCE_ROOT/usr/libexec/brasil-linux/xfce-branding-migrate"
AUTOSTART="$XFCE_ROOT/etc/xdg/autostart/brasil-xfce-branding-migrate.desktop"
[[ -x "$MIGRATION" && -s "$AUTOSTART" ]]
grep -Fq 'Exec=/usr/libexec/brasil-linux/xfce-branding-migrate' "$AUTOSTART"
grep -Fq 'OnlyShowIn=XFCE;' "$AUTOSTART"
if grep -Eiq 'microsoft|windows|(^|[^a-z])start[[:space:]_-]*orb' "$MENU_ICON" "$GTK_THEME/gtk-3.0/gtk.css" "$PANEL_XML" "$START_MENU_DESKTOP"; then
    echo "A identidade visual não pode incluir marcas ou símbolos proprietários." >&2
    exit 1
fi

grep -Fq '/usr/share/backgrounds/brasil-linux/brasil-wallpaper-claro.jpg' "$DESKTOP_XML"
grep -Fq 'value="BRASIL-Classico"' "$XSETTINGS_XML"
grep -Fq 'value="BRASIL"' "$XSETTINGS_XML"
grep -Fq 'value="BRASIL-Classico"' "$XFWM_XML"

[[ -s "$XFWM_THEME/themerc" && -s "$XFWM_THEME/README" ]]
for frame in top-left-active.xpm top-right-active.xpm title-1-active.xpm title-5-inactive.xpm left-active.xpm right-inactive.xpm bottom-active.xpm bottom-left-active.xpm bottom-right-inactive.xpm close-active.xpm close-pressed.xpm hide-active.xpm maximize-active.xpm maximize-toggled-active.xpm menu-active.xpm; do
    [[ -s "$XFWM_THEME/$frame" ]] || {
        echo "Ativo de decoração Xfwm4 ausente: $frame" >&2
        exit 1
    }
    grep -Fq '/* XPM */' "$XFWM_THEME/$frame"
done
grep -Fq 'active_text_color=#17364b' "$XFWM_THEME/themerc"
grep -Fq 'inactive_text_color=#17364b' "$XFWM_THEME/themerc"
grep -Fq 'active_text_color=#ffffff' "$DARK_XFWM_THEME/themerc"
grep -Fq 'inactive_text_color=#e4eef5' "$DARK_XFWM_THEME/themerc"
for theme_root in "$XFWM_THEME" "$DARK_XFWM_THEME"; do
    for button in close hide maximize maximize-toggled menu; do
        for state in active inactive prelight pressed; do
            [[ -s "$theme_root/$button-$state.xpm" ]] || {
                echo "Estado Xfwm4 ausente: $theme_root/$button-$state.xpm" >&2
                exit 1
            }
        done
    done
    grep -Fq '"16 16 ' "$theme_root/menu-active.xpm"
    grep -Fq '"20 20 ' "$theme_root/close-active.xpm"
done

grep -Fq 'greeter-session=lightdm-gtk-greeter' "$LIGHTDM_CONF"
grep -Fq 'user-session=xfce' "$LIGHTDM_CONF"
grep -Fqx 'greeter-hide-users=false' "$LIGHTDM_CONF" || {
    echo "O LightDM deve listar contas locais para evitar confusão entre nome completo e nome de login." >&2
    exit 1
}
grep -Fq 'theme-name=BRASIL-Classico' "$GREETER_CONF"
grep -Fq 'icon-theme-name=BRASIL' "$GREETER_CONF"
grep -Fq 'background=/usr/share/backgrounds/brasil-linux/brasil-wallpaper-claro.jpg' "$GREETER_CONF"

if dpkg-deb --contents "$XFCE_PACKAGE" |
    grep -Fq './etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xsettings.xml'; then
    echo "O pacote BRASIL não pode sobrescrever xsettings.xml pertencente ao xfce4-settings." >&2
    exit 1
fi

if dpkg-deb -c "$XFCE_PACKAGE" | grep -Eiq 'netinstall-finalize|netinstall-apt-update|sddm|plasma-workspace|plasma-discover'; then
    echo "O pacote Xfce não pode carregar finalizadores de remoção nem componentes KDE." >&2
    exit 1
fi

echo "Pacote Xfce: temas claro/escuro GTK e Xfwm4, painel inferior, menu BRASIL, wallpapers, Xfconf e LightDM verificados."
