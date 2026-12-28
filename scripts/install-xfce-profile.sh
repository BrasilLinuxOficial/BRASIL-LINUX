#!/bin/sh
set -eu

LOG_DIR=/var/log/brasil-linux
LOG_FILE="$LOG_DIR/xfce-profile-install.log"
mkdir -p "$LOG_DIR"
chmod 0755 "$LOG_DIR"
exec >>"$LOG_FILE" 2>&1

echo "Iniciando a instalação do perfil BRASIL Linux Leve — Xfce."
export DEBIAN_FRONTEND=noninteractive

/usr/bin/apt-get \
    -o APT::Update::Error-Mode=any \
    -o Acquire::Retries=3 \
    -o Acquire::https::Timeout=30 \
    update

/usr/bin/apt-get -y --no-install-recommends install brasil-xfce-branding

for package in brasil-xfce-branding brasil-wallpaper xfce4 lightdm lightdm-gtk-greeter; do
    status="$(/usr/bin/dpkg-query -W -f='${db:Status-Abbrev}' "$package" 2>/dev/null || true)"
    [ "$status" = "ii " ] || {
        echo "ERRO: pacote obrigatório não foi instalado: $package ($status)" >&2
        exit 1
    }
done

for package in task-kde-desktop task-brazilian-portuguese-kde-desktop plasma-desktop plasma-workspace kwin-wayland plasma-welcome plasma-discover plasma-discover-backend-flatpak plasma-discover-backend-fwupd sddm konsole kdialog brasil-t495-power-kde; do
    status="$(/usr/bin/dpkg-query -W -f='${db:Status-Abbrev}' "$package" 2>/dev/null || true)"
    case "$status" in
        ii*) echo "ERRO: pacote KDE não deveria existir na imagem-base Xfce: $package" >&2; exit 1 ;;
    esac
done

echo "Perfil Xfce instalado com sucesso. Nenhum pacote KDE foi instalado no sistema de destino."
