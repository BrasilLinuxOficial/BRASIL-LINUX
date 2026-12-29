#!/usr/bin/env bash
set -Eeuo pipefail

PROFILE="${1:-}"
TARGET_ROOT_INPUT="${2:-}"
COMMON_PACKAGE_LIST="/usr/share/brasil-linux/target-common.list"
BRASIL_KEYRING="/usr/share/keyrings/brasil-linux-archive-keyring.gpg"
DEBIAN_KEYRING="/usr/share/keyrings/debian-archive-keyring.pgp"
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
command -v mountpoint >/dev/null 2>&1 || fail "mountpoint não está disponível na sessão Live."
mountpoint -q "$TARGET_ROOT" || fail "A partição raiz escolhida no Calamares não está montada."

# The KDE target is the complete Live filesystem already present on the ISO.
# Locate it independently: the offline KDE path must not depend on Xfce files,
# APT keyrings for the network profile, debootstrap or rsync.
MEDIA_ROOT=""
for candidate in /run/live/medium /lib/live/mount/medium /run/initramfs/live; do
    if [[ -s "$candidate/live/filesystem.squashfs" ]]; then
        MEDIA_ROOT="$candidate"
        break
    fi
done
[[ -n "$MEDIA_ROOT" ]] || fail "Não foi possível localizar a imagem Live na mídia de instalação."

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
    echo "Perfil KDE selecionado: instalação offline pela imagem Plasma incluída na ISO."
    exit 0
fi

# Everything below this point belongs only to the online Xfce bootstrap.
command -v findmnt >/dev/null 2>&1 || fail "findmnt não está disponível na sessão Live."
[[ -s "$COMMON_PACKAGE_LIST" && ! -L "$COMMON_PACKAGE_LIST" ]] ||
    fail "Lista de pacotes compartilhados do BRASIL Linux ausente."
[[ -s "$BRASIL_KEYRING" && ! -L "$BRASIL_KEYRING" ]] ||
    fail "Chave pública do repositório BRASIL ausente."
[[ -s "$DEBIAN_KEYRING" && ! -L "$DEBIAN_KEYRING" ]] ||
    fail "Chaveiro oficial Debian ausente."
command -v debootstrap >/dev/null 2>&1 || fail "debootstrap não está instalado na sessão Live."
command -v rsync >/dev/null 2>&1 || fail "rsync não está instalado na sessão Live."

SOURCE_IMAGE="$MEDIA_ROOT/live/brasil-xfce-empty.squashfs"

[[ -s "$SOURCE_IMAGE" ]] || fail "Imagem vazia do perfil Xfce ausente."

# Calamares can mount separate /boot, /home, /usr or /var filesystems below
# the root path. Do not require the mounted root directory itself to be empty.
# Refuse to bootstrap over an existing installed OS without touching user data.
if [[ -s "$TARGET_ROOT/var/lib/dpkg/status" || -e "$TARGET_ROOT/etc/os-release" ]]; then
    fail "A partição raiz ainda contém um sistema instalado. Formate-a no particionador ou escolha outra partição."
fi

# Keep a record of nested Calamares mounts such as /boot/efi or /home.
# The temporary root is staged on the root filesystem, then its files are
# moved into place or synchronized across the selected target mountpoints.
mapfile -t TARGET_SUBMOUNTS < <(
    findmnt -rn -o TARGET |
        awk -v root="$TARGET_ROOT/" 'index($0, root) == 1'
)

BOOTSTRAP_ROOT="$TARGET_ROOT/.brasil-xfce-bootstrap"
[[ ! -e "$BOOTSTRAP_ROOT" && ! -L "$BOOTSTRAP_ROOT" ]] ||
    fail "O diretório temporário do bootstrap já existe no destino."
install -d -m 0700 "$BOOTSTRAP_ROOT"
BOOTSTRAP_CREATED=true

declare -a MOUNTED_PATHS=()
RESOLV_CONF="$BOOTSTRAP_ROOT/etc/resolv.conf"
RESOLV_BACKUP="$BOOTSTRAP_ROOT/etc/.resolv.conf.brasil-installer-backup"
RESOLV_WAS_SYMLINK=false
RESOLV_LINK_TARGET=""
POLICY_RC_D="$BOOTSTRAP_ROOT/usr/sbin/policy-rc.d"
POLICY_RC_D_BACKUP="$BOOTSTRAP_ROOT/usr/sbin/policy-rc.d.brasil-installer-backup"
POLICY_RC_D_CREATED=false

cleanup_mounts() {
    local index
    for ((index = ${#MOUNTED_PATHS[@]} - 1; index >= 0; index--)); do
        umount -R "${MOUNTED_PATHS[index]}" 2>/dev/null || true
    done
    MOUNTED_PATHS=()
}

restore_resolver() {
    [[ -n "$RESOLV_CONF" ]] || return 0
    rm -f -- "$RESOLV_CONF"
    if [[ "$RESOLV_WAS_SYMLINK" == true ]]; then
        ln -s "$RESOLV_LINK_TARGET" "$RESOLV_CONF"
    elif [[ -f "$RESOLV_BACKUP" ]]; then
        mv -f "$RESOLV_BACKUP" "$RESOLV_CONF"
    fi
}

restore_policy_rc_d() {
    [[ "$POLICY_RC_D_CREATED" == true ]] || return 0
    rm -f -- "$POLICY_RC_D"
    if [[ -e "$POLICY_RC_D_BACKUP" || -L "$POLICY_RC_D_BACKUP" ]]; then
        mv -f "$POLICY_RC_D_BACKUP" "$POLICY_RC_D"
    fi
    POLICY_RC_D_CREATED=false
}

cleanup_bootstrap() {
    if [[ "$BOOTSTRAP_CREATED" == true && -d "$BOOTSTRAP_ROOT" && ! -L "$BOOTSTRAP_ROOT" ]]; then
        rm -rf --one-file-system "$BOOTSTRAP_ROOT"
    fi
    BOOTSTRAP_CREATED=false
}

cleanup() {
    restore_policy_rc_d
    restore_resolver
    cleanup_mounts
    cleanup_link
    cleanup_bootstrap
}
trap cleanup EXIT HUP INT TERM

echo "Preparando Debian Trixie em um diretório temporário vazio no disco de destino."
echo "O conteúdo será copiado para os pontos de montagem selecionados; KDE não será instalado."

debootstrap \
    --arch=amd64 \
    --variant=minbase \
    --keyring="$DEBIAN_KEYRING" \
    --components=main,contrib,non-free,non-free-firmware \
    --include=ca-certificates,debian-archive-keyring,debconf,gnupg,systemd-sysv,locales,console-setup,keyboard-configuration,xkb-data,initramfs-tools,python3 \
    trixie "$BOOTSTRAP_ROOT" "$DEBIAN_MIRROR"

bind_runtime_path() {
    local source="$1"
    local destination="$2"
    install -d -m 0755 "$destination"
    mount --rbind "$source" "$destination"
    mount --make-rslave "$destination"
    MOUNTED_PATHS+=("$destination")
}

bind_runtime_path /dev "$BOOTSTRAP_ROOT/dev"
bind_runtime_path /proc "$BOOTSTRAP_ROOT/proc"
bind_runtime_path /sys "$BOOTSTRAP_ROOT/sys"
bind_runtime_path /run "$BOOTSTRAP_ROOT/run"

# Use the Live resolver only for the online installation. Restore the original
# target resolver configuration before copying the new system into its mounts.
if [[ -L "$RESOLV_CONF" ]]; then
    RESOLV_WAS_SYMLINK=true
    RESOLV_LINK_TARGET="$(readlink -- "$RESOLV_CONF")"
elif [[ -f "$RESOLV_CONF" ]]; then
    cp -a "$RESOLV_CONF" "$RESOLV_BACKUP"
fi
rm -f -- "$RESOLV_CONF"
install -m 0644 /etc/resolv.conf "$RESOLV_CONF"

install -D -m 0644 "$DEBIAN_KEYRING" "$BOOTSTRAP_ROOT/usr/share/keyrings/debian-archive-keyring.pgp"
install -D -m 0644 "$BRASIL_KEYRING" "$BOOTSTRAP_ROOT/usr/share/keyrings/brasil-linux-archive-keyring.gpg"
rm -f "$BOOTSTRAP_ROOT/etc/apt/sources.list" "$BOOTSTRAP_ROOT/etc/apt/sources.list.d/"*.list "$BOOTSTRAP_ROOT/etc/apt/sources.list.d/"*.sources
install -d -m 0755 "$BOOTSTRAP_ROOT/etc/apt/sources.list.d"
cat >"$BOOTSTRAP_ROOT/etc/apt/sources.list.d/debian.sources" <<'EOF'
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
cat >"$BOOTSTRAP_ROOT/etc/apt/sources.list.d/brasil-linux.sources" <<'EOF'
Types: deb
URIs: https://brasillinuxoficial.github.io/BRASIL-LINUX/
Suites: trixie
Components: main
Architectures: amd64
Signed-By: /usr/share/keyrings/brasil-linux-archive-keyring.gpg
EOF
chmod 0644 "$BOOTSTRAP_ROOT/etc/apt/sources.list.d/"*.sources

printf '%s\n' 'shared/default-x-display-manager select lightdm' |
    chroot "$BOOTSTRAP_ROOT" /usr/bin/debconf-set-selections

# Prevent daemons from trying to start against the Live session while packages
# are configured in the temporary target root.
if [[ -L "$POLICY_RC_D" || (-e "$POLICY_RC_D" && ! -f "$POLICY_RC_D") ]]; then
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
POLICY_RC_D_CREATED=true

echo "Atualizando os índices APT assinados do Debian e BRASIL Linux..."
chroot "$BOOTSTRAP_ROOT" /usr/bin/env DEBIAN_FRONTEND=noninteractive \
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
    *plasma* | *sddm* | *kdialog* | *kde-* | task-kde-*)
        fail "Pacote KDE não permitido no perfil Xfce: $package."
        ;;
    esac
done

echo "Instalando a base comum BRASIL Linux e o perfil Xfce pelo APT..."
chroot "$BOOTSTRAP_ROOT" /usr/bin/env DEBIAN_FRONTEND=noninteractive \
    /usr/bin/apt-get \
    -y \
    --no-install-recommends \
    -o APT::Install-Recommends=false \
    install "${TARGET_PACKAGES[@]}" brasil-xfce-branding

# Copy the same privacy-aware BRASIL diagnostics and launchers exposed in the
# KDE Live image. The desktop launchers use the environment's default terminal.
install -d -m 0755 "$BOOTSTRAP_ROOT/usr/local/bin" "$BOOTSTRAP_ROOT/usr/share/applications"
for live_tool in /usr/local/bin/blackstar-*; do
    [[ -f "$live_tool" && ! -L "$live_tool" ]] || continue
    cp -a -- "$live_tool" "$BOOTSTRAP_ROOT/usr/local/bin/"
done
for desktop_file in \
    blackstar-bug-report.desktop \
    blackstar-test.desktop \
    blackstar-mr9a-audit.desktop; do
    source_file="/usr/share/applications/$desktop_file"
    [[ -s "$source_file" && ! -L "$source_file" ]] ||
        fail "Atalho BRASIL compartilhado ausente: $source_file."
    install -m 0644 "$source_file" "$BOOTSTRAP_ROOT/usr/share/applications/$desktop_file"
done

# Configure the official Flatpak remote in both profiles. This does not
# install or add a graphical software center in the Xfce profile.
[[ -x /usr/local/libexec/brasil-linux/configure-flathub-remote ]] ||
    fail "Auxiliar oficial de configuração Flathub ausente na sessão Live."
/usr/local/libexec/brasil-linux/configure-flathub-remote "$BOOTSTRAP_ROOT"

echo "Aplicando idioma português do Brasil e teclado ABNT2..."
/usr/local/libexec/brasil-linux/configure-ptbr-defaults "$BOOTSTRAP_ROOT"

chroot "$BOOTSTRAP_ROOT" /usr/bin/systemctl --root=/ enable systemd-timesyncd.service >/dev/null
chroot "$BOOTSTRAP_ROOT" /usr/bin/systemctl --root=/ enable NetworkManager.service >/dev/null

# Verify packages in the bootstrap dpkg database before copying the completed
# target filesystem. No KDE packages are requested or removed in this flow.
for package in "${TARGET_PACKAGES[@]}" brasil-xfce-branding; do
    status="$(chroot "$BOOTSTRAP_ROOT" /usr/bin/dpkg-query -W -f='${db:Status-Abbrev}' "$package" 2>/dev/null || true)"
    [[ "$status" == "ii " ]] || fail "Pacote comum/Xfce ausente no destino: $package ($status)."
done
if chroot "$BOOTSTRAP_ROOT" /usr/bin/dpkg-query -W -f='${db:Status-Abbrev}' \
    'plasma-*' 'kwin-*' 'sddm' 'kdialog' 'task-kde-*' 2>/dev/null |
    grep -E '^ii[[:space:]]'; then
    fail "O banco dpkg do destino Xfce contém pacotes exclusivos do KDE."
fi

restore_policy_rc_d
restore_resolver
cleanup_mounts

echo "Instalando o sistema Xfce preparado na raiz e nos pontos de montagem selecionados..."
for source_path in "$BOOTSTRAP_ROOT"/* "$BOOTSTRAP_ROOT"/.[!.]* "$BOOTSTRAP_ROOT"/..?*; do
    [[ -e "$source_path" || -L "$source_path" ]] || continue
    entry_name="${source_path##*/}"
    destination_path="$TARGET_ROOT/$entry_name"
    has_nested_mount=false

    for mount_target in "${TARGET_SUBMOUNTS[@]}"; do
        case "$mount_target" in
        "$destination_path" | "$destination_path"/*)
            has_nested_mount=true
            break
            ;;
        esac
    done

    if [[ "$has_nested_mount" == true ]] ||
        { [[ -d "$destination_path" ]] && mountpoint -q "$destination_path"; }; then
        [[ -d "$source_path" && ! -L "$source_path" ]] ||
            fail "Ponto de montagem inesperado para um arquivo do sistema: $destination_path."
        install -d -m 0755 "$destination_path"
        rsync -aHAX --numeric-ids "$source_path/" "$destination_path/"
        rm -rf --one-file-system "$source_path"
    elif [[ ! -e "$destination_path" && ! -L "$destination_path" ]]; then
        mv -- "$source_path" "$destination_path"
    elif [[ -d "$source_path" && -d "$destination_path" &&
        -z "$(find "$destination_path" -mindepth 1 -print -quit)" ]]; then
        rmdir -- "$destination_path"
        mv -- "$source_path" "$destination_path"
    else
        fail "O destino contém um caminho não vazio que não é um ponto de montagem: $destination_path."
    fi
done

# Only the installer-owned staging directory remains on the target root.
cleanup_bootstrap
BOOTSTRAP_CREATED=false

# The small empty squashfs makes the following unpackfs step a safe no-op.
ln -s "$SOURCE_IMAGE" "$TEMP_LINK"
mv -Tf "$TEMP_LINK" /run/calamares/selected-rootfs.squashfs
trap - EXIT HUP INT TERM
cleanup_link

echo "Destino Xfce preparado: base Debian/BRASIL e desktop instalados via APT, sem pacotes KDE."
