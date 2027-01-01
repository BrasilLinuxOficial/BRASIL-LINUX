#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUTPUT_DIR="${1:-$ROOT/build-output-packages}"

if [[ "$#" -gt 1 ]]; then
    echo "Uso: $0 [diretorio-de-saida]" >&2
    exit 2
fi

for command in dpkg-deb install sha256sum awk gpg tr python3 curl; do
    command -v "$command" >/dev/null || {
        echo "Dependência ausente: $command" >&2
        exit 1
    }
done

mkdir -p "$OUTPUT_DIR"
OUTPUT_DIR="$(cd "$OUTPUT_DIR" && pwd)"
WORK="$(mktemp -d "${TMPDIR:-/tmp}/brasil-package-build.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT

control_field() {
    local control_file="$1"
    local field="$2"
    awk -F ': ' -v wanted="$field" '$1 == wanted { print substr($0, length(wanted) + 3); exit }' "$control_file"
}

prepare_package() {
    local name="$1"
    local package_root="$WORK/$name"
    mkdir -p "$package_root/DEBIAN"
    printf '%s\n' "$package_root"
}

build_package() {
    local package_root="$1"
    local expected_name="$2"
    local control_file="$package_root/DEBIAN/control"
    local package_name version architecture package_file

    [[ -s "$control_file" ]] || {
        echo "ERRO: arquivo control ausente para $expected_name." >&2
        exit 1
    }

    package_name="$(control_field "$control_file" Package)"
    version="$(control_field "$control_file" Version)"
    architecture="$(control_field "$control_file" Architecture)"

    [[ "$package_name" == "$expected_name" ]] || {
        echo "ERRO: pacote esperado $expected_name, encontrado $package_name." >&2
        exit 1
    }
    [[ -n "$version" && "$version" =~ ^[A-Za-z0-9.+:~_-]+$ ]] || {
        echo "ERRO: versão Debian ausente ou inválida para $package_name." >&2
        exit 1
    }
    [[ "$architecture" == "all" ]] || {
        echo "ERRO: $package_name deveria ser Architecture: all, encontrado $architecture." >&2
        exit 1
    }

    package_file="$OUTPUT_DIR/${package_name}_${version}_${architecture}.deb"
    dpkg-deb --build --root-owner-group "$package_root" "$package_file" >/dev/null

    [[ "$(dpkg-deb -f "$package_file" Package)" == "$expected_name" ]] || {
        echo "ERRO: metadados internos inválidos no pacote $package_file." >&2
        exit 1
    }
    [[ "$(dpkg-deb -f "$package_file" Version)" == "$version" ]] || {
        echo "ERRO: versão interna divergente no pacote $package_file." >&2
        exit 1
    }
    [[ "$(dpkg-deb -f "$package_file" Architecture)" == "$architecture" ]] || {
        echo "ERRO: arquitetura interna divergente no pacote $package_file." >&2
        exit 1
    }

    printf '%s\n' "$package_file"
}

echo "Preparando o pacote de identidade da distribuição BRASIL..."
RELEASE_ROOT="$(prepare_package brasil-release)"
install -m 0644 "$ROOT/build/brasil-release/control" "$RELEASE_ROOT/DEBIAN/control"
install -m 0755 "$ROOT/build/brasil-release/preinst" "$RELEASE_ROOT/DEBIAN/preinst"
install -m 0755 "$ROOT/build/brasil-release/postrm" "$RELEASE_ROOT/DEBIAN/postrm"
install -m 0755 "$ROOT/build/brasil-release/postinst" "$RELEASE_ROOT/DEBIAN/postinst"
mkdir -p "$RELEASE_ROOT/usr/lib" "$RELEASE_ROOT/usr/libexec/brasil-linux" \
    "$RELEASE_ROOT/usr/sbin" "$RELEASE_ROOT/usr/lib/systemd/system"
install -m 0644 "$ROOT/build/brasil-release/os-release" "$RELEASE_ROOT/usr/lib/os-release"
install -m 0755 "$ROOT/scripts/cleanup-build-apt-diagnostics.sh" "$RELEASE_ROOT/usr/libexec/brasil-linux/cleanup-build-apt-diagnostics"
install -m 0755 "$ROOT/scripts/brasil-kernel-migrate.sh" "$RELEASE_ROOT/usr/sbin/brasil-kernel-migrate"
install -m 0644 "$ROOT/build/brasil-release/brasil-kernel-transition-cleanup.service" \
    "$RELEASE_ROOT/usr/lib/systemd/system/brasil-kernel-transition-cleanup.service"

echo "Preparando o pacote de atualizações automáticas de segurança BRASIL Linux..."
SECURITY_UPDATES_ROOT="$(prepare_package brasil-security-updates)"
install -m 0644 "$ROOT/build/brasil-security-updates/control" "$SECURITY_UPDATES_ROOT/DEBIAN/control"
install -m 0755 "$ROOT/build/brasil-security-updates/postinst" "$SECURITY_UPDATES_ROOT/DEBIAN/postinst"
install -m 0755 "$ROOT/build/brasil-security-updates/postrm" "$SECURITY_UPDATES_ROOT/DEBIAN/postrm"
mkdir -p "$SECURITY_UPDATES_ROOT/usr/libexec/brasil-linux"
install -m 0755 "$ROOT/scripts/configure-security-auto-updates.sh" \
    "$SECURITY_UPDATES_ROOT/usr/libexec/brasil-linux/configure-security-auto-updates"

echo "Preparando o pacote de papel de parede BRASIL Linux..."
WALLPAPER_ROOT="$(prepare_package brasil-wallpaper)"
install -m 0644 "$ROOT/build/brasil-wallpaper/control" "$WALLPAPER_ROOT/DEBIAN/control"
install -m 0755 "$ROOT/build/brasil-wallpaper/postinst" "$WALLPAPER_ROOT/DEBIAN/postinst"
install -m 0755 "$ROOT/build/brasil-wallpaper/postrm" "$WALLPAPER_ROOT/DEBIAN/postrm"
mkdir -p "$WALLPAPER_ROOT/usr/libexec" "$WALLPAPER_ROOT/etc/xdg/autostart"
install -m 0755 "$ROOT/build/brasil-wallpaper/sync-wallpaper.py" "$WALLPAPER_ROOT/usr/libexec/brasil-wallpaper-sync"
install -m 0644 "$ROOT/build/brasil-wallpaper/brasil-wallpaper-sync.desktop" "$WALLPAPER_ROOT/etc/xdg/autostart/brasil-wallpaper-sync.desktop"
LIGHT_WALLPAPER_DEST="$WALLPAPER_ROOT/usr/share/desktop-base/brasil-theme/wallpaper"
DARK_WALLPAPER_DEST="$WALLPAPER_ROOT/usr/share/wallpapers/BRASIL-Linux-Dark"
LIGHT_WALLPAPER_IMAGES="$LIGHT_WALLPAPER_DEST/contents/images"
DARK_WALLPAPER_IMAGES="$DARK_WALLPAPER_DEST/contents/images"
SHARED_WALLPAPER_DIR="$WALLPAPER_ROOT/usr/share/backgrounds/brasil-linux"
mkdir -p \
    "$WALLPAPER_ROOT/usr/share/doc/brasil-wallpaper" \
    "$LIGHT_WALLPAPER_IMAGES" \
    "$DARK_WALLPAPER_IMAGES" \
    "$SHARED_WALLPAPER_DIR"
install -m 0644 "$ROOT/build/brasil-wallpaper/copyright" \
    "$WALLPAPER_ROOT/usr/share/doc/brasil-wallpaper/copyright"
install -m 0644 "$ROOT/build/brasil-wallpaper/wallpaper/metadata.json" \
    "$LIGHT_WALLPAPER_DEST/metadata.json"
install -m 0644 "$ROOT/wallpapers/brasil-wallpaper-claro.jpg" \
    "$LIGHT_WALLPAPER_IMAGES/1920x1080.jpg"
install -m 0644 "$ROOT/wallpapers/brasil-wallpaper-escuro.jpg" \
    "$DARK_WALLPAPER_IMAGES/1920x1080.jpg"
# Ship native-size variants for common HD displays alongside the defaults.
install -m 0644 "$ROOT/wallpapers/brasil-wallpaper-claro-1366x768.jpg" \
    "$LIGHT_WALLPAPER_IMAGES/1366x768.jpg"
install -m 0644 "$ROOT/wallpapers/brasil-wallpaper-escuro-1366x768.jpg" \
    "$DARK_WALLPAPER_IMAGES/1366x768.jpg"
# Desktop-independent paths let Plasma, Xfce and future supported desktops
# reuse the exact same BRASIL artwork without depending on KDE packages.
install -m 0644 "$ROOT/wallpapers/brasil-wallpaper-claro.jpg" \
    "$SHARED_WALLPAPER_DIR/brasil-wallpaper-claro.jpg"
install -m 0644 "$ROOT/wallpapers/brasil-wallpaper-escuro.jpg" \
    "$SHARED_WALLPAPER_DIR/brasil-wallpaper-escuro.jpg"
install -m 0644 "$ROOT/wallpapers/brasil-wallpaper-claro-1366x768.jpg" \
    "$SHARED_WALLPAPER_DIR/brasil-wallpaper-claro-1366x768.jpg"
install -m 0644 "$ROOT/wallpapers/brasil-wallpaper-escuro-1366x768.jpg" \
    "$SHARED_WALLPAPER_DIR/brasil-wallpaper-escuro-1366x768.jpg"
# Debian's wallpaper package layout allows a single native-size image. The
# default-wallpaper link also provides a stable default for desktop-base tools.
ln -s 1920x1080.jpg "$LIGHT_WALLPAPER_IMAGES/default-wallpaper"
DARK_METADATA="$WORK/brasil-wallpaper-dark-metadata.json"
python3 - "$DARK_METADATA" <<'PY'
import json
import sys
from pathlib import Path

metadata = {
    "KPlugin": {
        "Name": "BRASIL Linux — Escuro",
        "Id": "BrasilLinuxDark",
        "License": "LicenseRef-BRASIL-Linux-Artwork",
        "Authors": [{"Name": "BRASIL Linux Project"}],
    }
}
Path(sys.argv[1]).write_text(json.dumps(metadata, ensure_ascii=False, indent=2) + "\n")
PY
install -m 0644 "$DARK_METADATA" "$DARK_WALLPAPER_DEST/metadata.json"
ln -s 1920x1080.jpg "$DARK_WALLPAPER_IMAGES/default-wallpaper"

echo "Preparando a identidade compartilhada do BRASIL Linux para Xfce..."
XFCE_ROOT="$(prepare_package brasil-xfce-branding)"
install -m 0644 "$ROOT/build/brasil-xfce-branding/control" "$XFCE_ROOT/DEBIAN/control"

# Bundle Flathub's signed repository descriptor in the branding package so
# existing installations receive the same Flatpak catalog as fresh ISOs.
FLATHUB_REPO_FILE="$WORK/flathub.flatpakrepo"
curl --fail --location --silent --show-error \
    --retry 5 --retry-connrefused --connect-timeout 20 --max-time 180 \
    --proto '=https' --proto-redir '=https' \
    "https://dl.flathub.org/repo/flathub.flatpakrepo" --output "$FLATHUB_REPO_FILE"
python3 - "$FLATHUB_REPO_FILE" <<'PY'
import base64
import configparser
import sys
from urllib.parse import urlsplit

parser = configparser.ConfigParser(interpolation=None)
try:
    loaded = parser.read(sys.argv[1], encoding="utf-8")
except (OSError, UnicodeError, configparser.Error) as error:
    raise SystemExit(f"Arquivo .flatpakrepo inválido: {error}")
if not loaded or not parser.has_section("Flatpak Repo"):
    raise SystemExit("O descriptor Flathub não contém [Flatpak Repo].")
section = parser["Flatpak Repo"]
if section.get("Title", "").strip().casefold() != "flathub":
    raise SystemExit("O descriptor baixado não identifica o Flathub.")
url = urlsplit(section.get("Url", "").strip())
if (url.scheme != "https" or url.netloc != "dl.flathub.org"
        or url.path.rstrip("/") != "/repo" or url.query or url.fragment):
    raise SystemExit("O descriptor não aponta para o endpoint HTTPS oficial do Flathub.")
key = "".join(section.get("GPGKey", "").split())
try:
    decoded_key = base64.b64decode(key, validate=True)
except (ValueError, base64.binascii.Error) as error:
    raise SystemExit(f"Chave GPG do Flathub inválida: {error}")
if not decoded_key:
    raise SystemExit("O descriptor Flathub não contém chave GPG.")
PY
install -D -m 0644 "$FLATHUB_REPO_FILE" \
    "$XFCE_ROOT/usr/share/flatpak/remotes.d/flathub.flatpakrepo"
mkdir -p \
    "$XFCE_ROOT/usr/share/doc/brasil-xfce-branding" \
    "$XFCE_ROOT/etc/skel/.config/xfce4/xfconf/xfce-perchannel-xml" \
    "$XFCE_ROOT/etc/lightdm/lightdm.conf.d" \
    "$XFCE_ROOT/etc/xdg/lightdm/lightdm-gtk-greeter.conf.d" \
    "$XFCE_ROOT/usr/libexec/brasil-linux" \
    "$XFCE_ROOT/etc/xdg/autostart" \
    "$XFCE_ROOT/usr/share/applications"
install -m 0644 "$ROOT/build/brasil-xfce-branding/copyright" \
    "$XFCE_ROOT/usr/share/doc/brasil-xfce-branding/copyright"
install -D -m 0644 "$ROOT/build/brasil-xfce-branding/brasil-comecar.html" \
    "$XFCE_ROOT/usr/share/brasil-linux/ajuda/comecar.html"
install -D -m 0644 "$ROOT/build/brasil-xfce-branding/brasil-comecar.desktop" \
    "$XFCE_ROOT/usr/share/applications/brasil-comecar.desktop"
install -D -m 0755 "$ROOT/scripts/brasil-welcome.sh" \
    "$XFCE_ROOT/usr/libexec/brasil-linux/brasil-welcome"
install -D -m 0644 "$ROOT/build/brasil-xfce-branding/brasil-welcome.desktop" \
    "$XFCE_ROOT/etc/skel/.config/autostart/brasil-welcome.desktop"
install -m 0644 "$ROOT/build/brasil-xfce-branding/xfce4-desktop.xml" \
    "$XFCE_ROOT/etc/skel/.config/xfce4/xfconf/xfce-perchannel-xml/xfce4-desktop.xml"
install -m 0644 "$ROOT/build/brasil-xfce-branding/xsettings.xml" \
    "$XFCE_ROOT/etc/skel/.config/xfce4/xfconf/xfce-perchannel-xml/xsettings.xml"
install -m 0644 "$ROOT/build/brasil-xfce-branding/xfwm4.xml" \
    "$XFCE_ROOT/etc/skel/.config/xfce4/xfconf/xfce-perchannel-xml/xfwm4.xml"
install -D -m 0644 "$ROOT/build/brasil-xfce-branding/xfce4-panel.xml" \
    "$XFCE_ROOT/etc/skel/.config/xfce4/xfconf/xfce-perchannel-xml/xfce4-panel.xml"
install -D -m 0644 "$ROOT/build/brasil-xfce-branding/nm-applet.desktop" \
    "$XFCE_ROOT/etc/skel/.config/autostart/nm-applet.desktop"
install -D -m 0755 "$ROOT/scripts/brasil-start-menu.py" \
    "$XFCE_ROOT/usr/libexec/brasil-linux/brasil-start-menu"
install -D -m 0644 "$ROOT/build/brasil-xfce-branding/brasil-start-menu.desktop" \
    "$XFCE_ROOT/usr/share/applications/brasil-start-menu.desktop"
install -D -m 0644 "$ROOT/build/brasil-xfce-branding/themes/BRASIL-Classico/index.theme" \
    "$XFCE_ROOT/usr/share/themes/BRASIL-Classico/index.theme"
install -D -m 0644 "$ROOT/build/brasil-xfce-branding/themes/BRASIL-Classico/gtk-3.0/gtk.css" \
    "$XFCE_ROOT/usr/share/themes/BRASIL-Classico/gtk-3.0/gtk.css"
install -D -m 0644 "$ROOT/build/brasil-xfce-branding/themes/BRASIL-Classico-Escuro/index.theme" \
    "$XFCE_ROOT/usr/share/themes/BRASIL-Classico-Escuro/index.theme"
install -D -m 0644 "$ROOT/build/brasil-xfce-branding/themes/BRASIL-Classico-Escuro/gtk-3.0/gtk.css" \
    "$XFCE_ROOT/usr/share/themes/BRASIL-Classico-Escuro/gtk-3.0/gtk.css"
install -D -m 0644 "$ROOT/build/brasil-xfce-branding/themes/BRASIL-Classico/gtk-3.0/settings.ini" \
    "$XFCE_ROOT/etc/skel/.config/gtk-3.0/settings.ini"
install -D -m 0644 "$ROOT/build/brasil-xfce-branding/gtk-4.0/settings.ini" \
    "$XFCE_ROOT/etc/skel/.config/gtk-4.0/settings.ini"
install -D -m 0644 "$ROOT/build/brasil-xfce-branding/thunar.xml" \
    "$XFCE_ROOT/etc/skel/.config/xfce4/xfconf/xfce-perchannel-xml/thunar.xml"
install -D -m 0644 "$ROOT/build/brasil-xfce-branding/thunar-volman.xml" \
    "$XFCE_ROOT/etc/skel/.config/xfce4/xfconf/xfce-perchannel-xml/thunar-volman.xml"
install -D -m 0644 "$ROOT/build/brasil-xfce-branding/icons/brasil-linux-menu.svg" \
    "$XFCE_ROOT/usr/share/icons/hicolor/scalable/apps/brasil-linux-menu.svg"

# Install the BRASIL icon overlay. Unprovided icons continue to fall back to
# Debian's Breeze theme through the BRASIL index.theme inheritance chain.
ICON_THEME_SOURCE="$ROOT/build/brasil-xfce-branding/icons/BRASIL"
while IFS= read -r -d '' icon_file; do
    relative_path="${icon_file#"$ICON_THEME_SOURCE"/}"
    install -D -m 0644 "$icon_file" "$XFCE_ROOT/usr/share/icons/BRASIL/$relative_path"
done < <(find "$ICON_THEME_SOURCE" -type f -print0)
python3 "$ROOT/scripts/generate-brasil-xfwm-theme.py" "$XFCE_ROOT/usr/share/themes/BRASIL-Classico/xfwm4"
python3 "$ROOT/scripts/generate-brasil-xfwm-theme.py" --variant dark "$XFCE_ROOT/usr/share/themes/BRASIL-Classico-Escuro/xfwm4"
install -m 0644 "$ROOT/build/brasil-xfce-branding/lightdm.conf" \
    "$XFCE_ROOT/etc/lightdm/lightdm.conf.d/50-brasil-linux.conf"
install -m 0644 "$ROOT/build/brasil-xfce-branding/lightdm-gtk-greeter.conf" \
    "$XFCE_ROOT/etc/xdg/lightdm/lightdm-gtk-greeter.conf.d/50-brasil-linux.conf"
install -m 0755 "$ROOT/scripts/brasil-xfce-branding-migrate.sh" \
    "$XFCE_ROOT/usr/libexec/brasil-linux/xfce-branding-migrate"
install -m 0644 "$ROOT/build/brasil-xfce-branding/xfce-branding-migrate.desktop" \
    "$XFCE_ROOT/etc/xdg/autostart/brasil-xfce-branding-migrate.desktop"
install -m 0755 "$ROOT/scripts/brasil-theme-selector.sh" \
    "$XFCE_ROOT/usr/libexec/brasil-linux/brasil-theme-selector"
install -m 0644 "$ROOT/build/brasil-xfce-branding/brasil-theme-selector.desktop" \
    "$XFCE_ROOT/usr/share/applications/brasil-theme-selector.desktop"
install -m 0755 "$ROOT/scripts/brasil-windows-run.sh" \
    "$XFCE_ROOT/usr/libexec/brasil-linux/brasil-windows-run"
install -m 0755 "$ROOT/scripts/brasil-install-wine-support.sh" \
    "$XFCE_ROOT/usr/libexec/brasil-linux/install-wine-support"
install -m 0644 "$ROOT/build/brasil-xfce-branding/brasil-windows-run.desktop" \
    "$XFCE_ROOT/usr/share/applications/brasil-windows-run.desktop"
install -m 0644 "$ROOT/build/brasil-xfce-branding/mimeapps.list" \
    "$XFCE_ROOT/usr/share/applications/mimeapps.list"

# Keep the reporter, its privacy redactor and its launcher in the signed APT
# package so existing installations receive the same fixes as new ISOs.
install -D -m 0755 "$ROOT/scripts/blackstar-bug-report.py" \
    "$XFCE_ROOT/usr/libexec/brasil-linux/blackstar-bug-report.py"
install -D -m 0644 "$ROOT/scripts/blackstar-redact.py" \
    "$XFCE_ROOT/usr/libexec/brasil-linux/blackstar-redact.py"
install -D -m 0644 "$ROOT/build/includes.chroot/usr/share/applications/blackstar-bug-report.desktop" \
    "$XFCE_ROOT/usr/share/applications/blackstar-bug-report.desktop"
install -d -m 0755 "$XFCE_ROOT/usr/bin"
ln -s ../libexec/brasil-linux/blackstar-bug-report.py "$XFCE_ROOT/usr/bin/brasil-bug-report"

echo "Preparando o pacote Debian de integração de energia do ThinkPad T495..."
T495_ROOT="$(prepare_package brasil-t495-power)"
install -m 0644 "$ROOT/build/brasil-t495-power/control" "$T495_ROOT/DEBIAN/control"
install -m 0755 "$ROOT/build/brasil-t495-power/postinst" "$T495_ROOT/DEBIAN/postinst"
install -m 0755 "$ROOT/build/brasil-t495-power/prerm" "$T495_ROOT/DEBIAN/prerm"
install -m 0755 "$ROOT/build/brasil-t495-power/postrm" "$T495_ROOT/DEBIAN/postrm"
mkdir -p \
    "$T495_ROOT/usr/libexec" \
    "$T495_ROOT/usr/lib/systemd/system"
install -m 0755 "$ROOT/scripts/blackstar-t495-power.py" "$T495_ROOT/usr/libexec/brasil-t495-power"
install -m 0644 "$ROOT/build/brasil-t495-power/systemd/brasil-t495-amdgpu-dpm-default.service" \
    "$T495_ROOT/usr/lib/systemd/system/brasil-t495-amdgpu-dpm-default.service"
echo "Preparando a integração gráfica KDE do controle de energia T495..."
T495_KDE_ROOT="$(prepare_package brasil-t495-power-kde)"
install -m 0644 "$ROOT/build/brasil-t495-power-kde/control" "$T495_KDE_ROOT/DEBIAN/control"
mkdir -p "$T495_KDE_ROOT/usr/share/applications"
install -m 0644 "$ROOT/build/brasil-t495-power/desktop/blackstar-t495-power.desktop" \
    "$T495_KDE_ROOT/usr/share/applications/blackstar-t495-power.desktop"

echo "Preparando o pacote de compatibilidade OBEX Bluetooth do BRASIL Linux..."
OBEX_ROOT="$(prepare_package brasil-bluez-obex-policy)"
install -m 0644 "$ROOT/build/brasil-bluez-obex-policy/control" "$OBEX_ROOT/DEBIAN/control"
mkdir -p \
    "$OBEX_ROOT/usr/libexec" \
    "$OBEX_ROOT/usr/lib/systemd/user/obex.service.d" \
    "$OBEX_ROOT/etc/xdg/autostart"
install -m 0755 "$ROOT/build/brasil-bluez-obex-policy/brasil-bluez-obexd" "$OBEX_ROOT/usr/libexec/brasil-bluez-obexd"
install -m 0755 "$ROOT/build/brasil-bluez-obex-policy/brasil-bluez-obex-policy-refresh" "$OBEX_ROOT/usr/libexec/brasil-bluez-obex-policy-refresh"
install -m 0644 "$ROOT/build/brasil-bluez-obex-policy/systemd/user/obex.service.d/10-brasil-bluez-obex-policy.conf" \
    "$OBEX_ROOT/usr/lib/systemd/user/obex.service.d/10-brasil-bluez-obex-policy.conf"
install -m 0644 "$ROOT/build/brasil-bluez-obex-policy/brasil-bluez-obex-policy.desktop" \
    "$OBEX_ROOT/etc/xdg/autostart/brasil-bluez-obex-policy.desktop"

echo "Preparando o pacote de chave pública do repositório APT BRASIL Linux..."
APT_KEYRING_ROOT="$(prepare_package brasil-linux-archive-keyring)"
install -m 0644 "$ROOT/build/brasil-linux-archive-keyring/control" "$APT_KEYRING_ROOT/DEBIAN/control"
mkdir -p "$APT_KEYRING_ROOT/usr/share/keyrings"
PUBLIC_KEYRING="$ROOT/build/apt/brasil-linux-archive-keyring.gpg"
FINGERPRINT_FILE="$ROOT/build/apt/brasil-linux-archive-keyring.fingerprint"
[[ -s "$PUBLIC_KEYRING" && ! -L "$PUBLIC_KEYRING" ]] || {
    echo "ERRO: chave pública APT ausente, vazia ou inválida." >&2
    exit 1
}
[[ -s "$FINGERPRINT_FILE" && ! -L "$FINGERPRINT_FILE" ]] || {
    echo "ERRO: fingerprint pública APT ausente, vazia ou inválida." >&2
    exit 1
}
EXPECTED_FINGERPRINT="$(tr -d '[:space:]' <"$FINGERPRINT_FILE")"
ACTUAL_FINGERPRINT="$(
    gpg --batch --show-keys --with-colons "$PUBLIC_KEYRING" |
        awk -F: '$1 == "fpr" { print toupper($10); exit }'
)"
[[ "$EXPECTED_FINGERPRINT" =~ ^[A-F0-9]{40}$ &&
    "$ACTUAL_FINGERPRINT" == "$EXPECTED_FINGERPRINT" ]] || {
    echo "ERRO: a chave pública APT não corresponde à fingerprint fixada no repositório." >&2
    exit 1
}
install -m 0644 "$PUBLIC_KEYRING" \
    "$APT_KEYRING_ROOT/usr/share/keyrings/brasil-linux-archive-keyring.gpg"

# Remove only previous versions of these eight packages; never touch other
# artifacts that may share an output directory.
rm -f "$OUTPUT_DIR"/brasil-release_*.deb \
    "$OUTPUT_DIR"/brasil-wallpaper_*.deb \
    "$OUTPUT_DIR"/brasil-xfce-branding_*.deb \
    "$OUTPUT_DIR"/brasil-t495-power_*.deb \
    "$OUTPUT_DIR"/brasil-t495-power-kde_*.deb \
    "$OUTPUT_DIR"/brasil-linux-archive-keyring_*.deb \
    "$OUTPUT_DIR"/brasil-bluez-obex-policy_*.deb \
    "$OUTPUT_DIR"/brasil-security-updates_*.deb

PACKAGE_FILES=()
PACKAGE_FILES+=("$(build_package "$RELEASE_ROOT" brasil-release)")
PACKAGE_FILES+=("$(build_package "$WALLPAPER_ROOT" brasil-wallpaper)")
PACKAGE_FILES+=("$(build_package "$XFCE_ROOT" brasil-xfce-branding)")
PACKAGE_FILES+=("$(build_package "$T495_ROOT" brasil-t495-power)")
PACKAGE_FILES+=("$(build_package "$T495_KDE_ROOT" brasil-t495-power-kde)")
PACKAGE_FILES+=("$(build_package "$OBEX_ROOT" brasil-bluez-obex-policy)")
PACKAGE_FILES+=("$(build_package "$APT_KEYRING_ROOT" brasil-linux-archive-keyring)")
PACKAGE_FILES+=("$(build_package "$SECURITY_UPDATES_ROOT" brasil-security-updates)")

(
    cd "$OUTPUT_DIR"
    basenames=()
    for package_file in "${PACKAGE_FILES[@]}"; do
        basenames+=("$(basename "$package_file")")
    done
    sha256sum "${basenames[@]}" >SHA256SUMS
)

[[ "$(find "$OUTPUT_DIR" -maxdepth 1 -type f -name 'brasil-*.deb' | wc -l)" -eq 8 ]] || {
    echo "ERRO: o conjunto deve conter exatamente os oito pacotes próprios do BRASIL Linux." >&2
    exit 1
}

echo "Pacotes BRASIL Linux construídos e verificados:"
printf ' - %s\n' "${PACKAGE_FILES[@]}"
echo "SHA256SUMS: $OUTPUT_DIR/SHA256SUMS"
