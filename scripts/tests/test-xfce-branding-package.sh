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
for dependency in brasil-wallpaper xfce4 xfce4-terminal python3 python3-gi gir1.2-gtk-3.0 xfce4-power-manager xfce4-pulseaudio-plugin network-manager-gnome lightdm lightdm-gtk-greeter zenity mate-polkit breeze-icon-theme xdg-desktop-portal xdg-desktop-portal-gtk gsettings-desktop-schemas dconf-gsettings-backend libglib2.0-bin desktop-file-utils pkexec gnome-software gnome-software-plugin-deb gnome-software-plugin-flatpak gnome-software-plugin-fwupd; do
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
[[ "$(dpkg-deb -f "$XFCE_PACKAGE" Version)" == "1.0.53" ]]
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
GTK_THEME="$XFCE_ROOT/usr/share/themes/BRASIL-Classico"
XFWM_THEME="$GTK_THEME/xfwm4"
DARK_THEME="$XFCE_ROOT/usr/share/themes/BRASIL-Classico-Escuro"
DARK_XFWM_THEME="$DARK_THEME/xfwm4"
MENU_ICON="$XFCE_ROOT/usr/share/icons/hicolor/scalable/apps/brasil-linux-menu.svg"

XSETTINGS_XML="$XFCE_ROOT/etc/skel/.config/xfce4/xfconf/xfce-perchannel-xml/xsettings.xml"
XFWM_XML="$XFCE_ROOT/etc/skel/.config/xfce4/xfconf/xfce-perchannel-xml/xfwm4.xml"
LIGHTDM_CONF="$XFCE_ROOT/etc/lightdm/lightdm.conf.d/50-brasil-linux.conf"
GREETER_CONF="$XFCE_ROOT/etc/xdg/lightdm/lightdm-gtk-greeter.conf.d/50-brasil-linux.conf"
for file in "$DESKTOP_XML" "$XSETTINGS_XML" "$XFWM_XML" "$THUNAR_XML" "$LIGHTDM_CONF" "$GREETER_CONF"; do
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
grep -Fq 'Digite o nome de um programa' "$START_MENU_APP"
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