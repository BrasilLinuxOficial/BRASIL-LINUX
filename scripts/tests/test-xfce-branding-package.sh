#!/usr/bin/env bash
set -Eeuo pipefail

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
for dependency in brasil-wallpaper xfce4 lightdm lightdm-gtk-greeter zenity breeze-gtk-theme breeze-icon-theme xfwm4-theme-breeze; do
    [[ "$XFCE_DEPENDS" == *"$dependency"* ]] || {
        echo "Dependência obrigatória ausente do perfil Xfce: $dependency" >&2
        exit 1
    }
done
if printf '%s\n' "$XFCE_DEPENDS" | grep -Eiq 'task-xfce-desktop|sddm|plasma-workspace|kdialog'; then
    echo "O perfil Xfce não pode depender de LightDM task metapackages, SDDM nem componentes KDE." >&2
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
PROFILE_HELPER="$XFCE_ROOT/usr/libexec/brasil-linux/netinstall-finalize-xfce-profile"
[[ -x "$APT_HELPER" && -x "$PROFILE_HELPER" ]]
bash -n "$APT_HELPER"
sh -n "$PROFILE_HELPER"
grep -Fq 'Acquire::Retries=3' "$APT_HELPER"
if grep -Eiq -- '--allow-unauthenticated|trusted=yes|allow-insecure' "$APT_HELPER"; then
    echo "A instalação Xfce não pode desativar a validação de assinaturas APT." >&2
    exit 1
fi

# Exercise the finalizer with fake dpkg-query, apt-get and systemctl.
TEST_ROOT="$TMP/target"
mkdir -p "$TEST_ROOT/usr/share/xsessions" "$TEST_ROOT/usr/share/plasma/plasma-welcome" "$TEST_ROOT/lib/systemd/system" "$TEST_ROOT/etc" "$TMP/fake-bin"
: >"$TEST_ROOT/usr/share/xsessions/xfce.desktop"
: >"$TEST_ROOT/usr/share/plasma/plasma-welcome/intro-customization.desktop"
: >"$TEST_ROOT/lib/systemd/system/lightdm.service"
STATUS_FILE="$TMP/installed-packages"
cat >"$STATUS_FILE" <<'EOF'
brasil-xfce-branding
brasil-wallpaper
linux-image-amd64
linux-brasil-6.18
brasil-t495-power
brasil-linux-kernel-mok
xfce4
lightdm
lightdm-gtk-greeter
zenity
task-kde-desktop
task-brazilian-portuguese-kde-desktop
plasma-desktop
plasma-workspace
kwin-wayland
plasma-welcome
plasma-discover
plasma-discover-backend-fwupd
plasma-discover-backend-flatpak
konsole
kdialog
sddm
brasil-t495-power-kde
EOF
cat >"$TMP/fake-bin/dpkg-query" <<'SH'
#!/bin/bash
package="${!#}"
grep -Fxq "$package" "$BRASIL_XFCE_TEST_STATUS" || exit 1
printf 'ii '
SH
cat >"$TMP/fake-bin/apt-get" <<'SH'
#!/bin/sh
printf '%s\n' "$*" >>"$BRASIL_XFCE_TEST_APT_LOG"
action=""
for argument in "$@"; do
    if [ "$argument" = purge ]; then
        action=purge
        continue
    fi
    if [ "$action" = purge ]; then
        grep -Fxv "$argument" "$BRASIL_XFCE_TEST_STATUS" >"$BRASIL_XFCE_TEST_STATUS.tmp" || true
        mv "$BRASIL_XFCE_TEST_STATUS.tmp" "$BRASIL_XFCE_TEST_STATUS"
    fi
done
SH
cat >"$TMP/fake-bin/apt-mark" <<'SH'
#!/bin/sh
printf '%s\n' "$*" >>"$BRASIL_XFCE_TEST_APT_MARK_LOG"
SH
cat >"$TMP/fake-bin/debconf-set-selections" <<'SH'
#!/bin/sh
cat >>"$BRASIL_XFCE_TEST_DEBCONF_LOG"
SH
chmod 0755 "$TMP/fake-bin/"*
export BRASIL_XFCE_TEST_STATUS="$STATUS_FILE"
export BRASIL_XFCE_TEST_APT_LOG="$TMP/apt.log"
export BRASIL_XFCE_TEST_APT_MARK_LOG="$TMP/apt-mark.log"
export BRASIL_XFCE_TEST_DEBCONF_LOG="$TMP/debconf.log"
BRASIL_XFCE_ROOT="$TEST_ROOT" \
    BRASIL_XFCE_APT_GET="$TMP/fake-bin/apt-get" \
    BRASIL_XFCE_DPKG_QUERY="$TMP/fake-bin/dpkg-query" \
    BRASIL_XFCE_APT_MARK="$TMP/fake-bin/apt-mark" \
    BRASIL_XFCE_DEBCONF_SET_SELECTIONS="$TMP/fake-bin/debconf-set-selections" \
    PATH="$TMP/fake-bin:$PATH" \
    sh "$PROFILE_HELPER"

for removed_package in task-kde-desktop plasma-desktop plasma-workspace kwin-wayland plasma-welcome plasma-discover kdialog sddm brasil-t495-power-kde; do
    if grep -Fxq "$removed_package" "$STATUS_FILE"; then
        echo "Pacote KDE permaneceu no perfil Xfce: $removed_package" >&2
        exit 1
    fi
done
for kept_package in brasil-xfce-branding brasil-wallpaper brasil-t495-power brasil-linux-kernel-mok linux-image-amd64 linux-brasil-6.18 xfce4 lightdm lightdm-gtk-greeter zenity; do
    grep -Fxq "$kept_package" "$STATUS_FILE" || {
        echo "Pacote compartilhado/Xfce removido incorretamente: $kept_package" >&2
        exit 1
    }
done
grep -Fqx '/usr/sbin/lightdm' "$TEST_ROOT/etc/X11/default-display-manager"
grep -Fqx 'lightdm shared/default-x-display-manager select lightdm' "$BRASIL_XFCE_TEST_DEBCONF_LOG"
grep -Fq 'user-session=xfce' "$TEST_ROOT/etc/lightdm/lightdm.conf.d/50-brasil-linux.conf"
grep -Fq 'greeter-session=lightdm-gtk-greeter' "$TEST_ROOT/etc/lightdm/lightdm.conf.d/50-brasil-linux.conf"
grep -Fq 'theme-name=Breeze' "$TEST_ROOT/etc/lightdm/lightdm-gtk-greeter.conf.d/50-brasil-linux.conf"
grep -Fq 'background=/usr/share/backgrounds/brasil-linux/brasil-wallpaper-claro.jpg' "$TEST_ROOT/etc/lightdm/lightdm-gtk-greeter.conf.d/50-brasil-linux.conf"
grep -Fq 'purge' "$BRASIL_XFCE_TEST_APT_LOG"
grep -Fq 'autoremove --purge' "$BRASIL_XFCE_TEST_APT_LOG"
[[ "$(readlink "$TEST_ROOT/etc/systemd/system/display-manager.service")" == "/lib/systemd/system/lightdm.service" ]]
grep -Fq 'manual linux-image-amd64' "$BRASIL_XFCE_TEST_APT_MARK_LOG"
grep -Fq 'manual linux-brasil-6.18' "$BRASIL_XFCE_TEST_APT_MARK_LOG"
grep -Fq 'manual brasil-linux-kernel-mok' "$BRASIL_XFCE_TEST_APT_MARK_LOG"
[[ ! -e "$TEST_ROOT/usr/share/plasma/plasma-welcome/intro-customization.desktop" ]]

# The helper must be idempotent once it has finalized the installed profile.
APT_LINES="$(wc -l <"$BRASIL_XFCE_TEST_APT_LOG")"
BRASIL_XFCE_ROOT="$TEST_ROOT" \
    BRASIL_XFCE_APT_GET="$TMP/fake-bin/apt-get" \
    BRASIL_XFCE_DPKG_QUERY="$TMP/fake-bin/dpkg-query" \
    BRASIL_XFCE_SYSTEMCTL="$TMP/fake-bin/systemctl" \
    PATH="$TMP/fake-bin:$PATH" \
    sh "$PROFILE_HELPER"
[[ "$(wc -l <"$BRASIL_XFCE_TEST_APT_LOG")" -eq "$APT_LINES" ]]

echo "Identidade Xfce: wallpapers compartilhados, Breeze, LightDM, remoção do KDE e preservação de serviços comuns aprovados."
