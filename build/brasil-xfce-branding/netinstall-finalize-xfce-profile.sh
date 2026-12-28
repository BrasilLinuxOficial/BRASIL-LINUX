#!/bin/sh
set -eu

ROOT="${BRASIL_XFCE_ROOT:-}"
APT_GET="${BRASIL_XFCE_APT_GET:-/usr/bin/apt-get}"
DPKG_QUERY="${BRASIL_XFCE_DPKG_QUERY:-/usr/bin/dpkg-query}"
SYSTEMCTL="${BRASIL_XFCE_SYSTEMCTL:-/usr/bin/systemctl}"

target_path() {
    case "$ROOT" in
        ""|/) printf '/%s\n' "$1" ;;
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
"$APT_GET" -y --no-install-recommends autoremove --purge

# Make LightDM the only display manager and select the Xfce session by default.
DISPLAY_MANAGER_FILE="$(target_path etc/X11/default-display-manager)"
LIGHTDM_CONFIG_DIR="$(target_path etc/lightdm/lightdm.conf.d)"
GREETER_CONFIG_DIR="$(target_path etc/lightdm/lightdm-gtk-greeter.conf.d)"
install -d -m 0755 "$(dirname "$DISPLAY_MANAGER_FILE")" "$LIGHTDM_CONFIG_DIR" "$GREETER_CONFIG_DIR"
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

# Package scripts usually handle the manager switch; these explicit operations
# make the selected profile deterministic in the installed target system.
"$SYSTEMCTL" disable sddm.service >/dev/null 2>&1 || true
"$SYSTEMCTL" enable lightdm.service >/dev/null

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
