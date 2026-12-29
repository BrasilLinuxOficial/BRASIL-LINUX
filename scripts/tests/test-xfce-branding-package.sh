#!/usr/bin/env bash
set -Eeuo pipefail

trap 'status=$?; echo "ERRO: test-xfce-branding-package.sh falhou na linha ${LINENO}: ${BASH_COMMAND} (status ${status})." >&2; exit "$status"' ERR

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

for command in dpkg-deb sha256sum bash grep; do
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

WALLPAPER_DEPENDS="$(dpkg-deb -f "$WALLPAPER_PACKAGE" Depends)"
[[ "$WALLPAPER_DEPENDS" == *"desktop-base"* && "$WALLPAPER_DEPENDS" == *"python3"* ]]
if printf '%s\n' "$WALLPAPER_DEPENDS" | grep -Fq "plasma-workspace"; then
    echo "O pacote de wallpapers compartilhados não pode depender do Plasma." >&2
    exit 1
fi

XFCE_DEPENDS="$(dpkg-deb -f "$XFCE_PACKAGE" Depends)"
for dependency in brasil-wallpaper xfce4 xfce4-terminal xfce4-whiskermenu-plugin xfce4-power-manager xfce4-pulseaudio-plugin network-manager-gnome lightdm lightdm-gtk-greeter zenity mate-polkit breeze-icon-theme; do
    [[ "$XFCE_DEPENDS" == *"$dependency"* ]] || {
        echo "Dependência obrigatória ausente do perfil Xfce: $dependency" >&2
        exit 1
    }
done
if printf '%s\n' "$XFCE_DEPENDS" | grep -Eiq 'mate-desktop-environment|mate-session-manager|mate-panel'; then
    echo "O pacote Xfce pode usar mate-polkit, mas não deve instalar o ambiente MATE." >&2
    exit 1
fi
if printf '%s\n' "$XFCE_DEPENDS" | grep -Eiq 'task-xfce-desktop|sddm|plasma-workspace|kdialog|task-kde-desktop'; then
    echo "O perfil Xfce não pode depender de metatarefas KDE/SDDM nem de componentes Plasma." >&2
    exit 1
fi
[[ "$(dpkg-deb -f "$XFCE_PACKAGE" Version)" == "1.0.7" ]]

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
WHISKER_RC="$XFCE_ROOT/etc/skel/.config/xfce4/panel/whiskermenu-1.rc"
GTK_SETTINGS="$XFCE_ROOT/etc/skel/.config/gtk-3.0/settings.ini"
GTK_THEME="$XFCE_ROOT/usr/share/themes/BRASIL-Classico"
XFWM_THEME="$GTK_THEME/xfwm4"
MENU_ICON="$XFCE_ROOT/usr/share/icons/hicolor/scalable/apps/brasil-linux-menu.svg"

XSETTINGS_XML="$XFCE_ROOT/etc/skel/.config/xfce4/xfconf/xfce-perchannel-xml/xsettings.xml"
XFWM_XML="$XFCE_ROOT/etc/skel/.config/xfce4/xfconf/xfce-perchannel-xml/xfwm4.xml"
LIGHTDM_CONF="$XFCE_ROOT/etc/lightdm/lightdm.conf.d/50-brasil-linux.conf"
GREETER_CONF="$XFCE_ROOT/etc/xdg/lightdm/lightdm-gtk-greeter.conf.d/50-brasil-linux.conf"
for file in "$DESKTOP_XML" "$XSETTINGS_XML" "$XFWM_XML" "$LIGHTDM_CONF" "$GREETER_CONF"; do
    [[ -s "$file" ]] || {
        echo "Configuração nativa Xfce/LightDM ausente no pacote: $file" >&2
        exit 1
    }
done

for file in "$PANEL_XML" "$WHISKER_RC" "$GTK_SETTINGS" "$GTK_THEME/index.theme" "$GTK_THEME/gtk-3.0/gtk.css" "$MENU_ICON"; do
    [[ -s "$file" ]] || {
        echo "Ativo BRASIL Clássico ausente no pacote: $file" >&2
        exit 1
    }
done
grep -Fq 'position" type="string" value="p=6;x=0;y=0"' "$PANEL_XML"
grep -Fq 'name="size" type="uint" value="48"' "$PANEL_XML"
grep -Fq 'name="icon-size" type="uint" value="24"' "$PANEL_XML"
grep -Fq 'value="whiskermenu"' "$PANEL_XML"
grep -Fq 'plugin-8" type="string" value="launcher"' "$PANEL_XML"
grep -Fq 'plugin-9" type="string" value="launcher"' "$PANEL_XML"
grep -Fq 'plugin-10" type="string" value="launcher"' "$PANEL_XML"
for launcher in xfce4-file-manager.desktop xfce4-terminal-emulator.desktop xfce4-appfinder.desktop; do
    grep -Fq "value=\"$launcher\"" "$PANEL_XML" || {
        echo "Atalho fixo do painel ausente: $launcher" >&2
        exit 1
    }
done
grep -Fq 'value="tasklist"' "$PANEL_XML"
grep -Fq 'grouping" type="bool" value="true"' "$PANEL_XML"
grep -Fq 'show-labels" type="bool" value="false"' "$PANEL_XML"
grep -Fq 'show-handle" type="bool" value="false"' "$PANEL_XML"
grep -Fq 'digital-layout" type="uint" value="1"' "$PANEL_XML"
grep -Fq 'digital-time-format" type="string" value="%H:%M"' "$PANEL_XML"
grep -Fq 'digital-date-format" type="string" value="%d/%m/%Y"' "$PANEL_XML"
grep -Fq 'button-title=BRASIL' "$WHISKER_RC"
grep -Fq 'button-icon=brasil-linux-menu' "$WHISKER_RC"
grep -Fq 'button-single-row=true' "$WHISKER_RC"
grep -Fq 'position-search-alternate=true' "$WHISKER_RC"
grep -Fq 'position-commands-alternate=true' "$WHISKER_RC"
grep -Fq 'position-categories-alternate=false' "$WHISKER_RC"
grep -Fq 'position-categories-horizontal=false' "$WHISKER_RC"
grep -Fq 'menu-opacity=97' "$WHISKER_RC"
grep -Fq 'show-command-shutdown=true' "$WHISKER_RC"
grep -Fq 'show-command-restart=true' "$WHISKER_RC"
grep -Fq 'show-command-logout=false' "$WHISKER_RC"
grep -Fq 'gtk-theme-name=BRASIL-Classico' "$GTK_SETTINGS"
grep -Fq 'background-image: linear-gradient' "$GTK_THEME/gtk-3.0/gtk.css"
for selector in '#whiskermenu-window' '.title-area' '.contents' '.categories.right' '.search-area' '.commands-area'; do
    grep -Fq "$selector" "$GTK_THEME/gtk-3.0/gtk.css" || {
        echo "Estilo do menu clássico ausente: $selector" >&2
        exit 1
    }
done
grep -Fq 'box-shadow: 0 8px 20px' "$GTK_THEME/gtk-3.0/gtk.css"
grep -Fq '<svg ' "$MENU_ICON"
if grep -Eiq 'microsoft|windows|(^|[^a-z])start[[:space:]_-]*orb' "$MENU_ICON" "$GTK_THEME/gtk-3.0/gtk.css" "$PANEL_XML" "$WHISKER_RC"; then
    echo "A identidade visual não pode incluir marcas ou símbolos proprietários." >&2
    exit 1
fi

grep -Fq '/usr/share/backgrounds/brasil-linux/brasil-wallpaper-claro.jpg' "$DESKTOP_XML"
grep -Fq 'value="BRASIL-Classico"' "$XSETTINGS_XML"
grep -Fq 'value="breeze"' "$XSETTINGS_XML"
grep -Fq 'value="BRASIL-Classico"' "$XFWM_XML"

[[ -s "$XFWM_THEME/themerc" && -s "$XFWM_THEME/README" ]]
for frame in top-left-active.xpm top-right-active.xpm title-1-active.xpm title-5-inactive.xpm left-active.xpm right-inactive.xpm bottom-active.xpm bottom-left-active.xpm bottom-right-inactive.xpm close-active.xpm close-pressed.xpm hide-active.xpm maximize-active.xpm maximize-toggled-active.xpm menu-active.xpm; do
    [[ -s "$XFWM_THEME/$frame" ]] || {
        echo "Ativo de decoração Xfwm4 ausente: $frame" >&2
        exit 1
    }
    grep -Fq '/* XPM */' "$XFWM_THEME/$frame"
done
grep -Fq 'active_text_color=#ffffff' "$XFWM_THEME/themerc"

grep -Fq 'greeter-session=lightdm-gtk-greeter' "$LIGHTDM_CONF"
grep -Fq 'user-session=xfce' "$LIGHTDM_CONF"
grep -Fq 'theme-name=BRASIL-Classico' "$GREETER_CONF"
grep -Fq 'icon-theme-name=breeze' "$GREETER_CONF"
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

echo "Pacote Xfce: tema GTK, tema Xfwm4 original, painel inferior Aero, menu BRASIL em dois painéis, wallpapers, Xfconf e LightDM verificados."
