#!/usr/bin/env bash
set -Eeuo pipefail

PROFILE="${1:-}"
TARGET_ROOT_INPUT="${2:-}"
LIVE_ROOT="/"
COMMON_PACKAGE_LIST="/usr/share/brasil-linux/target-common.list"
BRASIL_KEYRING="/usr/share/keyrings/brasil-linux-archive-keyring.gpg"
DEBIAN_KEYRING="/usr/share/keyrings/debian-archive-keyring.pgp"
LIVE_FLATHUB_DESCRIPTOR="/usr/share/flatpak/remotes.d/flathub.flatpakrepo"
APT_REPOSITORY="https://brasillinuxoficial.github.io/BRASIL-LINUX/"
DEBIAN_MIRROR="https://deb.debian.org/debian"

fail() {
    echo "ERRO: $*" >&2
    exit 1
}

[[ "$EUID" -eq 0 ]] || fail "O preparo do sistema de destino precisa ser executado como root."
[[ "$PROFILE" == kde || "$PROFILE" == xfce ]] || fail "Perfil de instalação inválido: $PROFILE."
[[ -n "$TARGET_ROOT_INPUT" && -d "$TARGET_ROOT_INPUT" && ! -L "$TARGET_ROOT_INPUT" ]] ||
    fail "Ponto de montagem do sistema de destino inválido."

TARGET_ROOT="$(realpath -- "$TARGET_ROOT_INPUT")"
[[ "$TARGET_ROOT" != "/" ]] || fail "O destino não pode ser a raiz do sistema Live."
[[ -s "$COMMON_PACKAGE_LIST" && ! -L "$COMMON_PACKAGE_LIST" ]] ||
    fail "Lista de pacotes compartilhados do BRASIL Linux ausente."
[[ -s "$BRASIL_KEYRING" && ! -L "$BRASIL_KEYRING" ]] ||
    fail "Chave pública do repositório BRASIL ausente."
[[ -s "$DEBIAN_KEYRING" && ! -L "$DEBIAN_KEYRING" ]] ||
    fail "Chaveiro oficial Debian ausente."
command -v debootstrap >/dev/null 2>&1 || fail "debootstrap não está instalado na sessão Live."

MEDIA_ROOT=""
for candidate in /run/live/medium /lib/live/mount/medium /run/initramfs/live; do
    if [[ -s "$candidate/live/filesystem.squashfs" &&
        -s "$candidate/live/brasil-xfce-empty.squashfs" ]]; then
        MEDIA_ROOT="$candidate"
        break
    fi
done
[[ -n "$MEDIA_ROOT" ]] || fail "Não foi possível localizar a mídia Live e o arquivo vazio do perfil Xfce."

install -d -m 0700 /run/calamares
TEMP_LINK="/run/calamares/.selected-rootfs.squashfs.$$"
cleanup_link() {
    rm -f -- "$TEMP_LINK"
}
trap cleanup_link EXIT HUP INT TERM

if [[ "$PROFILE" == kde ]]; then
    SOURCE_IMAGE="$MEDIA_ROOT/live/filesystem.squashfs"
    [[ -s "$SOURCE_IMAGE" ]] || fail "Imagem Live KDE ausente."
    ln -s "$SOURCE_IMAGE" "$TEMP_LINK"
    mv -Tf "$TEMP_LINK" /run/calamares/selected-rootfs.squashfs
    trap - EXIT HUP INT TERM
    echo "Perfil KDE selecionado: será instalada a imagem Live Plasma original."
    exit 0
fi

SOURCE_IMAGE="$MEDIA_ROOT/live/brasil-xfce-empty.squashfs"
[[ -s "$SOURCE_IMAGE" ]] || fail "Imagem vazia do perfil Xfce ausente."
if find "$TARGET_ROOT" -mindepth 1 -maxdepth 1 ! -name lost+found -print -quit | grep -q .; then
    fail "A partição de destino não está vazia antes do bootstrap Xfce."
fi

echo "Preparando Debian Trixie mínimo diretamente na partição de destino."
echo "Este perfil baixa a base comum, o kernel e o Xfce pela internet; KDE não será instalado."

debootstrap     --arch=amd64     --variant=minbase     --components=main,contrib,non-free,non-free-firmware     --include=apt-transport-https,ca-certificates,debian-archive-keyring,debconf,gnupg,systemd-sysv,locales,console-setup,keyboard-configuration,xkb-data,initramfs-tools,python3     trixie "$TARGET_ROOT" "$DEBIAN_MIRROR"

declare -a MOUNTED_PATHS=()
cleanup_mounts() {
    local index
    for ((index=${#MOUNTED_PATHS[@]}-1; index>=0; index--)); do
        umount -R "${MOUNTED_PATHS[index]}" 2>/dev/null || true
    done
}
trap 'cleanup_mounts; cleanup_link' EXIT HUP INT TERM

bind_runtime_path() {
    local source="$1"
    local destination="$2"
    install -d -m 0755 "$destination"
    mount --rbind "$source" "$destination"
    mount --make-rslave "$destination"
    MOUNTED_PATHS+=("$destination")
}

bind_runtime_path /dev "$TARGET_ROOT/dev"
bind_runtime_path /proc "$TARGET_ROOT/proc"
bind_runtime_path /sys "$TARGET_ROOT/sys"
bind_runtime_path /run "$TARGET_ROOT/run"

# Use the Live resolver only for the online installation. Restore the target's
# original resolv.conf symlink/file before leaving the helper.
RESOLV_CONF="$TARGET_ROOT/etc/resolv.conf"
RESOLV_BACKUP="$TARGET_ROOT/etc/.resolv.conf.brasil-installer-backup"
RESOLV_WAS_SYMLINK=false
RESOLV_LINK_TARGET=""
if [[ -L "$RESOLV_CONF" ]]; then
    RESOLV_WAS_SYMLINK=true
    RESOLV_LINK_TARGET="$(readlink -- "$RESOLV_CONF")"
elif [[ -f "$RESOLV_CONF" ]]; then
    cp -a "$RESOLV_CONF" "$RESOLV_BACKUP"
fi
rm -f -- "$RESOLV_CONF"
install -m 0644 /etc/resolv.conf "$RESOLV_CONF"
restore_resolver() {
    rm -f -- "$RESOLV_CONF"
    if [[ "$RESOLV_WAS_SYMLINK" == true ]]; then
        ln -s "$RESOLV_LINK_TARGET" "$RESOLV_CONF"
    elif [[ -f "$RESOLV_BACKUP" ]]; then
        mv -f "$RESOLV_BACKUP" "$RESOLV_CONF"
    fi
}
trap 'restore_policy_rc_d; restore_resolver; cleanup_mounts; cleanup_link' EXIT HUP INT TERM

install -D -m 0644 "$DEBIAN_KEYRING" "$TARGET_ROOT/usr/share/keyrings/debian-archive-keyring.pgp"
install -D -m 0644 "$BRASIL_KEYRING" "$TARGET_ROOT/usr/share/keyrings/brasil-linux-archive-keyring.gpg"
rm -f "$TARGET_ROOT/etc/apt/sources.list" "$TARGET_ROOT/etc/apt/sources.list.d/"*.list "$TARGET_ROOT/etc/apt/sources.list.d/"*.sources
install -d -m 0755 "$TARGET_ROOT/etc/apt/sources.list.d"
cat >"$TARGET_ROOT/etc/apt/sources.list.d/debian.sources" <<'EOF'
Types: deb
URIs: https://deb.debian.org/debian
Suites: trixie trixie-updates
Components: main contrib non-free non-free-firmware
Architectures: amd64
Signed-By: /usr/share/keyrings/debian-archive-keyring.pgp

Types: deb
URIs: https://security.debian.org/debian-security
Suites: trixie-security
Components: main contrib non-free non-free-firmware
Architectures: amd64
Signed-By: /usr/share/keyrings/debian-archive-keyring.pgp
EOF
cat >"$TARGET_ROOT/etc/apt/sources.list.d/brasil-linux.sources" <<'EOF'
Types: deb
URIs: https://brasillinuxoficial.github.io/BRASIL-LINUX/
Suites: trixie
Components: main
Architectures: amd64
Signed-By: /usr/share/keyrings/brasil-linux-archive-keyring.gpg
EOF
chmod 0644 "$TARGET_ROOT/etc/apt/sources.list.d/"*.sources

printf '%s\n' 'shared/default-x-display-manager select lightdm' |
    chroot "$TARGET_ROOT" /usr/bin/debconf-set-selections

# Prevent daemons from trying to start against the Live session while packages
# are being configured in the mounted target.
POLICY_RC_D="$TARGET_ROOT/usr/sbin/policy-rc.d"
POLICY_RC_D_BACKUP="$TARGET_ROOT/usr/sbin/policy-rc.d.brasil-installer-backup"
if [[ -L "$POLICY_RC_D" || ( -e "$POLICY_RC_D" && ! -f "$POLICY_RC_D" ) ]]; then
    fail "policy-rc.d existente não é um arquivo regular."
fi
if [[ -e "$POLICY_RC_D_BACKUP" || -L "$POLICY_RC_D_BACKUP" ]]; then
    fail "Arquivo de backup policy-rc.d já existe; recusando sobrescrita."
fi
if [[ -f "$POLICY_RC_D" ]]; then
    cp -a "$POLICY_RC_D" "$POLICY_RC_D_BACKUP"
fi
cat >"$POLICY_RC_D" <<'EOF'
#!/bin/sh
exit 101
EOF
chmod 0755 "$POLICY_RC_D"
restore_policy_rc_d() {
    rm -f -- "$POLICY_RC_D"
    if [[ -e "$POLICY_RC_D_BACKUP" || -L "$POLICY_RC_D_BACKUP" ]]; then
        mv -f "$POLICY_RC_D_BACKUP" "$POLICY_RC_D"
    fi
}

echo "Atualizando os índices APT assinados do Debian e BRASIL Linux..."
chroot "$TARGET_ROOT" /usr/bin/env DEBIAN_FRONTEND=noninteractive \
    /usr/bin/apt-get \
    -o APT::Update::Error-Mode=any \
    -o Acquire::Retries=5 \
    -o Acquire::https::Timeout=30 \
    -o Acquire::ForceIPv4=true \
    update

mapfile -t TARGET_PACKAGES < <(
    sed -e 's/[[:space:]]*#.*$//' -e '/^[[:space:]]*$/d' "$COMMON_PACKAGE_LIST"
)
[[ "${#TARGET_PACKAGES[@]}" -gt 0 ]] || fail "Lista de pacotes comuns vazia."
for package in "${TARGET_PACKAGES[@]}"; do
    [[ "$package" =~ ^[a-z0-9][a-z0-9+.-]+$ ]] || fail "Nome de pacote inválido na lista comum: $package."
    case "$package" in
        *plasma*|*sddm*|*kdialog*|*kde-*|task-kde-*)
            fail "Pacote KDE não permitido no perfil Xfce: $package."
            ;;
    esac
done

echo "Instalando a base comum BRASIL Linux e o perfil Xfce pelo APT..."
chroot "$TARGET_ROOT" /usr/bin/env DEBIAN_FRONTEND=noninteractive \
    /usr/bin/apt-get \
    -y \
    --no-install-recommends \
    -o APT::Install-Recommends=false \
    install "${TARGET_PACKAGES[@]}" brasil-xfce-branding

# Copy the same privacy-aware BRASIL diagnostics and launchers exposed in the
# KDE Live image. The desktop launchers use the environment's default terminal.
install -d -m 0755 "$TARGET_ROOT/usr/local/bin" "$TARGET_ROOT/usr/share/applications"
for live_tool in /usr/local/bin/blackstar-*; do
    [[ -f "$live_tool" && ! -L "$live_tool" ]] || continue
    cp -a -- "$live_tool" "$TARGET_ROOT/usr/local/bin/"
done
for desktop_file in \
    blackstar-bug-report.desktop \
    blackstar-test.desktop \
    blackstar-mr9a-audit.desktop; do
    source_file="/usr/share/applications/$desktop_file"
    [[ -s "$source_file" && ! -L "$source_file" ]] ||
        fail "Atalho BRASIL compartilhado ausente: $source_file."
    install -m 0644 "$source_file" "$TARGET_ROOT/usr/share/applications/$desktop_file"
done

# Configure the official Flatpak remote in both profiles. This does not
# install or add a graphical software center in the Xfce profile.
[[ -x /usr/local/libexec/brasil-linux/configure-flathub-remote ]] ||
    fail "Auxiliar oficial de configuração Flathub ausente na sessão Live."
/usr/local/libexec/brasil-linux/configure-flathub-remote "$TARGET_ROOT"

echo "Aplicando idioma português do Brasil e teclado ABNT2..."
/usr/local/libexec/brasil-linux/configure-ptbr-defaults "$TARGET_ROOT"

chroot "$TARGET_ROOT" /usr/bin/systemctl --root=/ enable systemd-timesyncd.service >/dev/null
chroot "$TARGET_ROOT" /usr/bin/systemctl --root=/ enable NetworkManager.service >/dev/null

# Verify the installed package database, not just the list requested by APT.
for package in "${TARGET_PACKAGES[@]}" brasil-xfce-branding; do
    status="$(chroot "$TARGET_ROOT" /usr/bin/dpkg-query -W -f='${db:Status-Abbrev}' "$package" 2>/dev/null || true)"
    [[ "$status" == "ii " ]] || fail "Pacote comum/Xfce ausente no destino: $package ($status)."
done
if chroot "$TARGET_ROOT" /usr/bin/dpkg-query -W -f='${db:Status-Abbrev}' \
    'plasma-*' 'kwin-*' 'sddm' 'kdialog' 'task-kde-*' 2>/dev/null |
    grep -E '^ii[[:space:]]'; then
    fail "O banco dpkg do destino Xfce contém pacotes exclusivos do KDE."
fi

# The small empty squashfs makes the following unpackfs step a safe no-op.
ln -s "$SOURCE_IMAGE" "$TEMP_LINK"
mv -Tf "$TEMP_LINK" /run/calamares/selected-rootfs.squashfs
trap - EXIT HUP INT TERM
restore_policy_rc_d
restore_resolver
cleanup_mounts
cleanup_link

echo "Destino Xfce preparado: base Debian/BRASIL e desktop instalados via APT, sem pacotes KDE."
