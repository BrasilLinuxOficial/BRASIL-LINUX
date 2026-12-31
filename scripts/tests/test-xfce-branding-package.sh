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
[[ "$(dpkg-deb -f "$XFCE_PACKAGE" Version)" == "1.0.52" ]]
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
