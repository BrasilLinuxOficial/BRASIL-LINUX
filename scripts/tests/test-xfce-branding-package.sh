#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

for command in dpkg-deb sha256sum bash; do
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
[[ "$XFCE_DEPENDS" == *"brasil-wallpaper"* && "$XFCE_DEPENDS" == *"sddm"* ]]
if printf '%s\n' "$XFCE_DEPENDS" | grep -Eiq 'task-xfce-desktop|lightdm|plasma-workspace'; then
    echo "A personalização Xfce não pode exigir LightDM nem Plasma." >&2
    exit 1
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

DESKTOP_XML="$XFCE_ROOT/etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xfce4-desktop.xml"
XSETTINGS_XML="$XFCE_ROOT/etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xsettings.xml"
XFWM_XML="$XFCE_ROOT/etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xfwm4.xml"
for file in "$DESKTOP_XML" "$XSETTINGS_XML" "$XFWM_XML"; do
    [[ -s "$file" ]] || {
        echo "Configuração Xfce ausente: $file" >&2
        exit 1
    }
done
grep -Fq '/usr/share/backgrounds/brasil-linux/brasil-wallpaper-claro.jpg' "$DESKTOP_XML"
grep -Fq 'value="Breeze"' "$XSETTINGS_XML"
grep -Fq 'value="breeze"' "$XSETTINGS_XML"
grep -Fq 'value="Breeze"' "$XFWM_XML"

APT_HELPER="$XFCE_ROOT/usr/libexec/brasil-linux/netinstall-apt-update"
SESSION_HELPER="$XFCE_ROOT/usr/libexec/brasil-linux/netinstall-set-xfce-default"
[[ -x "$APT_HELPER" && -x "$SESSION_HELPER" ]]
bash -n "$APT_HELPER"
bash -n "$SESSION_HELPER"
grep -Fq 'Session=xfce.desktop' "$SESSION_HELPER"
grep -Fq 'Acquire::Retries=3' "$APT_HELPER"
if grep -Eiq -- '--allow-unauthenticated|trusted=yes|allow-insecure' "$APT_HELPER"; then
    echo "A instalação Xfce não pode desativar a validação de assinaturas APT." >&2
    exit 1
fi

echo "Identidade compartilhada Xfce: wallpaper, Breeze GTK/ícones, Breeze para xfwm4, SDDM e APT seguro aprovados."
