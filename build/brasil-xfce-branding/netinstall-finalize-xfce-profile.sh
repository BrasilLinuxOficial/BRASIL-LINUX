#!/bin/sh
set -eu

ROOT="${BRASIL_XFCE_ROOT:-}"
APT_GET="${BRASIL_XFCE_APT_GET:-/usr/bin/apt-get}"
DPKG_QUERY="${BRASIL_XFCE_DPKG_QUERY:-/usr/bin/dpkg-query}"
APT_MARK="${BRASIL_XFCE_APT_MARK:-/usr/bin/apt-mark}"
DEBCONF_SET_SELECTIONS="${BRASIL_XFCE_DEBCONF_SET_SELECTIONS:-/usr/bin/debconf-set-selections}"

target_path() {
    case "$ROOT" in
    "" | /) printf '/%s\n' "$1" ;;
    *) printf '%s/%s\n' "${ROOT%/}" "$1" ;;
    esac
}

installed() {
    "$DPKG_QUERY" -W -f='${db:Status-Abbrev}' "$1" 2>/dev/null | grep -q '^ii'
}

MARKER="$(target_path var/lib/brasil-linux/xfce-profile-finalized)"
if [ -s "$MARKER" ]; then
    exit 0
fi

# netinstall runs this post-install hook after installing the selected
# branding package. Earlier packages in the group must not trigger the switch.
installed brasil-xfce-branding || exit 0

for package in xfce4 lightdm lightdm-gtk-greeter zenity; do
    installed "$package" || {
        echo "ERRO: pacote obrigatório do perfil Xfce não está instalado: $package" >&2
        exit 1
    }
done

[ -s "$(target_path usr/share/xsessions/xfce.desktop)" ] || {
    echo "ERRO: sessão Xfce não foi registrada em /usr/share/xsessions/xfce.desktop." >&2
    exit 1
}

KDE_PACKAGES=""
for package in \
    task-kde-desktop \
    task-brazilian-portuguese-kde-desktop \
    plasma-desktop \
    plasma-workspace \
    kwin-wayland \
    plasma-welcome \
    plasma-discover \
    plasma-discover-backend-fwupd \
    plasma-discover-backend-flatpak \
    konsole \
    kdialog \
    sddm \
    brasil-t495-power-kde; do
    if installed "$package"; then
        KDE_PACKAGES="$KDE_PACKAGES $package"
    fi
done

# Remove only the KDE desktop/session stack and KDE-only front ends.
# Shared Debian services, firmware, kernels, diagnostics, wallpapers,
# APT keys, the MOK certificate assistant and the T495 system service stay.
if [ -n "$KDE_PACKAGES" ]; then
    # Intentional word splitting: this list is composed only of fixed package names.
    # shellcheck disable=SC2086
    "$APT_GET" -y --no-install-recommends purge $KDE_PACKAGES
fi

# Protect the kernels, signed MOK path and common hardware/system services
# before autoremove cleans up libraries orphaned by the removed Plasma stack.
[ -x "$APT_MARK" ] || {
    echo "ERRO: apt-mark não está disponível para proteger os pacotes-base." >&2
    exit 1
}
for package in \
    linux-image-amd64 \
    linux-brasil-6.18 \
    brasil-linux-kernel-mok \
    brasil-release \
    brasil-wallpaper \
    brasil-bluez-obex-policy \
    brasil-linux-archive-keyring \
    brasil-t495-power \
    brasil-xfce-branding \
    mokutil \
    bluez \
    bluez-obexd \
    network-manager \
    systemd-timesyncd \
    zram-tools \
    power-profiles-daemon \
    pipewire-audio \
    locales \
    console-setup \
    keyboard-configuration \
    task-brazilian-portuguese \
    task-brazilian-portuguese-desktop \
    live-task-non-free-firmware-pc \
    intel-microcode \
    amd64-microcode \
    fwupd; do
    if installed "$package"; then
        "$APT_MARK" manual "$package"
    fi
done
"$APT_GET" -y --no-install-recommends autoremove --purge

# Remove the one custom KDE Welcome Center file copied into the Live skeleton.
# It is not owned by plasma-welcome, so APT cannot remove it automatically.
rm -f -- "$(target_path usr/share/plasma/plasma-welcome/intro-customization.desktop)"

# Make LightDM the only display manager and select the Xfce session by default.
DISPLAY_MANAGER_FILE="$(target_path etc/X11/default-display-manager)"
LIGHTDM_CONFIG_DIR="$(target_path etc/lightdm/lightdm.conf.d)"
GREETER_CONFIG_DIR="$(target_path etc/lightdm/lightdm-gtk-greeter.conf.d)"
install -d -m 0755 "$(dirname "$DISPLAY_MANAGER_FILE")" "$LIGHTDM_CONFIG_DIR" "$GREETER_CONFIG_DIR"
[ -x "$DEBCONF_SET_SELECTIONS" ] || {
    echo "ERRO: debconf-set-selections não está disponível para selecionar o LightDM." >&2
    exit 1
}
printf '%s\n' 'lightdm shared/default-x-display-manager select lightdm' |
    "$DEBCONF_SET_SELECTIONS"
printf '%s\n' '/usr/sbin/lightdm' >"$DISPLAY_MANAGER_FILE"
chmod 0644 "$DISPLAY_MANAGER_FILE"

cat >"$LIGHTDM_CONFIG_DIR/50-brasil-linux.conf" <<'EOF'
[Seat:*]
greeter-session=lightdm-gtk-greeter
user-session=xfce
EOF
chmod 0644 "$LIGHTDM_CONFIG_DIR/50-brasil-linux.conf"

cat >"$GREETER_CONFIG_DIR/50-brasil-linux.conf" <<'EOF'
[greeter]
theme-name=Breeze
icon-theme-name=breeze
background=/usr/share/backgrounds/brasil-linux/brasil-wallpaper-claro.jpg
user-background=false
EOF
chmod 0644 "$GREETER_CONFIG_DIR/50-brasil-linux.conf"

# Debian Trixie's LightDM maintainer script uses this same mechanism:
# /etc/X11/default-display-manager selects the daemon, and the
# display-manager.service symlink points at its systemd unit. Display-manager
# units are intentionally not selected with systemctl enable.
LIGHTDM_SERVICE="$(target_path lib/systemd/system/lightdm.service)"
DISPLAY_MANAGER_LINK="$(target_path etc/systemd/system/display-manager.service)"
[ -s "$LIGHTDM_SERVICE" ] || {
    echo "ERRO: a unidade systemd do LightDM está ausente: $LIGHTDM_SERVICE" >&2
    exit 1
}
install -d -m 0755 "$(dirname "$DISPLAY_MANAGER_LINK")"
if [ -e "$DISPLAY_MANAGER_LINK" ] && [ ! -L "$DISPLAY_MANAGER_LINK" ]; then
    echo "ERRO: o link display-manager.service existe como arquivo regular." >&2
    exit 1
fi
ln -sfn /lib/systemd/system/lightdm.service "$DISPLAY_MANAGER_LINK"
[ -L "$DISPLAY_MANAGER_LINK" ] &&
    [ "$(readlink "$DISPLAY_MANAGER_LINK")" = "/lib/systemd/system/lightdm.service" ] || {
        echo "ERRO: não foi possível selecionar o LightDM como gerenciador padrão." >&2
        exit 1
    }

# Verify the profile is exclusive, rather than merely hiding KDE from the menu.
for package in \
    task-kde-desktop \
    task-brazilian-portuguese-kde-desktop \
    plasma-desktop \
    plasma-workspace \
    kwin-wayland \
    plasma-welcome \
    plasma-discover \
    plasma-discover-backend-fwupd \
    plasma-discover-backend-flatpak \
    konsole \
    kdialog \
    sddm \
    brasil-t495-power-kde; do
    if installed "$package"; then
        echo "ERRO: o perfil Xfce ainda contém um pacote KDE: $package" >&2
        exit 1
    fi
done

for package in xfce4 lightdm lightdm-gtk-greeter brasil-xfce-branding brasil-wallpaper; do
    installed "$package" || {
        echo "ERRO: o perfil Xfce ficou sem um pacote obrigatório: $package" >&2
        exit 1
    }
done

MARKER_DIR="$(dirname "$MARKER")"
install -d -m 0755 "$MARKER_DIR"
TMP_MARKER="$(mktemp "$MARKER_DIR/.xfce-profile-finalized.XXXXXX")"
trap 'rm -f "$TMP_MARKER"' EXIT HUP INT TERM
printf '%s\n' "BRASIL Linux Xfce-only profile finalized; KDE/Plasma/Discover/SDDM removed." >"$TMP_MARKER"
chmod 0644 "$TMP_MARKER"
mv -f "$TMP_MARKER" "$MARKER"
trap - EXIT HUP INT TERM
