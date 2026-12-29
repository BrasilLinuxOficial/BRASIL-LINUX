#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd -- "$(dirname -- "$0")/.." && pwd)"
OUT_ARG="${1:-}"
BRASIL_ARG="${2:-}"
KERNEL_ARG="${3:-}"
KEYRING_ARG="${4:-}"
APT_SITE_ARG="${5:-}"
fail() {
    echo "ERRO: $*" >&2
    exit 1
}
[[ "$#" -eq 5 && "$EUID" -eq 0 ]] || fail "Uso: $0 OUT PACOTES_BRASIL PACOTES_KERNEL CHAVEIRO_DEBIAN.gpg APT_SITE (root)."
for command in debootstrap chroot apt-get dpkg-deb dpkg-query mount umount mksquashfs unsquashfs sha256sum stat du systemctl find; do
    command -v "$command" >/dev/null 2>&1 || fail "Dependência ausente: $command."
done

OUT="$(mkdir -p "$OUT_ARG" && cd "$OUT_ARG" && pwd)"
BRASIL_DIR="$(cd "$BRASIL_ARG" 2>/dev/null && pwd)" || fail "Diretório de pacotes BRASIL inexistente."
KERNEL_DIR="$(cd "$KERNEL_ARG" 2>/dev/null && pwd)" || fail "Diretório de pacotes do kernel inexistente."
KEYRING="$(realpath -- "$KEYRING_ARG" 2>/dev/null)" || fail "Chaveiro Debian Trixie ausente."
APT_SITE="$(cd "$APT_SITE_ARG" 2>/dev/null && pwd)" || fail "Site APT BRASIL ainda não preparado."
CONTROL="$ROOT/build/brasil-xfce-rootfs/control"
COMMON="$ROOT/build/packages/target-common.list"
BRASIL_KEYRING="$ROOT/build/apt/brasil-linux-archive-keyring.gpg"
REPOSITORY="$(printenv GITHUB_REPOSITORY || printf '%s' 'BrasilLinuxOficial/BRASIL-LINUX')"
SOURCE_COMMIT="$(printenv GITHUB_SHA || printf '%s' 'local')"
BUILD_ID="$(printenv GITHUB_RUN_ID || printf '%s' 'local')"
BUILD_ATTEMPT="$(printenv GITHUB_RUN_ATTEMPT || printf '%s' '1')"
JOBS="$(printenv BRASIL_BUILD_JOBS || printf '%s' '2')"
[[ -s "$CONTROL" && -s "$COMMON" && -s "$KEYRING" && -s "$BRASIL_KEYRING" ]] || fail "Control, manifesto ou chaveiros ausentes."
[[ -s "$APT_SITE/dists/trixie/InRelease" && -s "$APT_SITE/dists/trixie/main/binary-amd64/Packages.gz" && -s "$APT_SITE/brasil-linux-archive-keyring.gpg" ]] || fail "Site APT assinado ausente ou incompleto."
[[ "$REPOSITORY" =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]] || fail "GITHUB_REPOSITORY inválido."
[[ "$SOURCE_COMMIT" == local || "$SOURCE_COMMIT" =~ ^[a-f0-9]{40}$ ]] || fail "GITHUB_SHA inválido."
[[ "$BUILD_ID" == local || "$BUILD_ID" =~ ^[0-9]+$ ]] || fail "GITHUB_RUN_ID inválido."
[[ "$BUILD_ATTEMPT" =~ ^[1-9][0-9]*$ ]] || fail "GITHUB_RUN_ATTEMPT inválido."
[[ "$JOBS" =~ ^[1-9][0-9]*$ ]] || fail "BRASIL_BUILD_JOBS inválido."

BASE_VERSION="$(awk -F ': ' '$1 == "Version" {print $2; exit}' "$CONTROL")"
[[ "$BASE_VERSION" =~ ^[0-9][A-Za-z0-9.+~_-]*$ ]] || fail "Versão base inválida."
[[ "$(awk -F ': ' '$1 == "Architecture" {print $2; exit}' "$CONTROL")" == all ]] || fail "Manifesto deve ser Architecture: all."
VERSION="${BASE_VERSION}+build${BUILD_ID}.attempt${BUILD_ATTEMPT}"
TAG="brasil-xfce-rootfs-$VERSION"
ASSET="brasil-xfce-rootfs_${VERSION}_amd64.squashfs"
IMAGE="$OUT/$ASSET"
MANIFEST_DEB="$BRASIL_DIR/brasil-xfce-rootfs_${VERSION}_all.deb"
URL="https://github.com/$REPOSITORY/releases/download/$TAG/$ASSET"
[[ ! -e "$IMAGE" && ! -e "$MANIFEST_DEB" ]] || fail "Asset/manif. versionado já existe; não sobrescreva."

(cd "$BRASIL_DIR" && sha256sum --check --strict SHA256SUMS)
(cd "$KERNEL_DIR" && sha256sum --check --strict SHA256SUMS)

find_deb() {
    local directory="$1" package="$2"
    local -a matches=("$directory/${package}_"*.deb)
    [[ "${#matches[@]}" -eq 1 && -s "${matches[0]}" && ! -L "${matches[0]}" ]] || fail "Esperado um .deb para $package."
    [[ "$(dpkg-deb -f "${matches[0]}" Package)" == "$package" ]] || fail "Nome interno inesperado para $package."
    printf '%s\n' "${matches[0]}"
}

WORK="$(mktemp -d "$OUT/.xfce-rootfs.XXXXXX")"
ROOTFS="$WORK/rootfs"
SEED="$ROOTFS/var/tmp/brasil-seed"
POLICY="$ROOTFS/usr/sbin/policy-rc.d"
RESOLV_SAVED=false
POLICY_SAVED=false
POLICY_ACTIVE=false
declare -a MOUNTS=() LOCAL_PATHS=() LOCAL_NAMES=() KERNEL_NAMES=() TARGET_PACKAGES=() APT_PACKAGES=() APT_FIRMWARE_PACKAGES=()

cleanup() {
    local status=$? index
    trap - EXIT HUP INT TERM
    set +e
    if [[ "$POLICY_ACTIVE" == true ]]; then
        rm -f -- "$POLICY"
        [[ "$POLICY_SAVED" == true ]] && cp -a "$WORK/policy" "$POLICY"
    fi
    if [[ "$RESOLV_SAVED" == true ]]; then
        rm -f "$ROOTFS/etc/resolv.conf"
        cp -a "$WORK/resolv" "$ROOTFS/etc/resolv.conf"
    fi
    for ((index = ${#MOUNTS[@]} - 1; index >= 0; index--)); do umount -R "${MOUNTS[index]}" 2>/dev/null || true; done
    rm -rf --one-file-system "$WORK"
    exit "$status"
}
trap cleanup EXIT HUP INT TERM

install -d -m 0755 "$SEED"
BRASIL_NAMES=(brasil-release brasil-wallpaper brasil-xfce-branding brasil-t495-power brasil-bluez-obex-policy brasil-linux-archive-keyring)
for package in "${BRASIL_NAMES[@]}"; do
    file="$(find_deb "$BRASIL_DIR" "$package")"
    [[ "$(dpkg-deb -f "$file" Architecture)" == all ]] || fail "$package precisa ser Architecture: all."
    install -m 0644 "$file" "$SEED/$(basename "$file")"
    LOCAL_PATHS+=("/var/tmp/brasil-seed/$(basename "$file")")
    LOCAL_NAMES+=("$package")
done

shopt -s nullglob
KERNEL_FILES=("$KERNEL_DIR"/*.deb)
shopt -u nullglob
[[ "${#KERNEL_FILES[@]}" -eq 4 ]] || fail "O conjunto do kernel precisa conter quatro .deb."
for file in "${KERNEL_FILES[@]}"; do
    package="$(dpkg-deb -f "$file" Package)"
    case "$package" in linux-image-6.18.*-brasil | linux-headers-6.18.*-brasil | linux-brasil-6.18 | brasil-linux-kernel-mok) ;; *) fail "Pacote de kernel não autorizado: $package." ;; esac
    for prior in "${KERNEL_NAMES[@]}"; do [[ "$prior" != "$package" ]] || fail "Pacote de kernel duplicado: $package."; done
    KERNEL_NAMES+=("$package")
    install -m 0644 "$file" "$SEED/$(basename "$file")"
    LOCAL_PATHS+=("/var/tmp/brasil-seed/$(basename "$file")")
    LOCAL_NAMES+=("$package")
done
for required in linux-brasil-6.18 brasil-linux-kernel-mok; do
    [[ " ${KERNEL_NAMES[*]} " == *" $required "* ]] || fail "Pacote de kernel obrigatório ausente: $required."
done

mapfile -t TARGET_PACKAGES < <(sed -e 's/[[:space:]]*#.*$//' -e '/^[[:space:]]*$/d' "$COMMON")
for package in "${TARGET_PACKAGES[@]}"; do
    [[ "$package" =~ ^[a-z0-9][a-z0-9+.-]*$ ]] || fail "Nome de pacote inválido: $package."
    case "$package" in task-kde-* | task-brazilian-portuguese-kde-desktop | plasma-* | kwin-* | sddm | kdialog | plasma-discover* | kde-*) fail "Pacote KDE proibido no perfil Xfce: $package." ;; esac
    local_found=false
    for local_name in "${LOCAL_NAMES[@]}" "${KERNEL_NAMES[@]}"; do [[ "$package" == "$local_name" ]] && local_found=true; done
    if [[ "$local_found" != true ]]; then
        case "$package" in
        bluez-firmware | firmware-* | wireless-regdb | zstd)
            case "$package" in
            firmware-intel-graphics | firmware-realtek)
                APT_FIRMWARE_PACKAGES+=("$package/trixie-backports")
                ;;
            *)
                APT_FIRMWARE_PACKAGES+=("$package")
                ;;
            esac
            ;;
        *)
            APT_PACKAGES+=("$package")
            ;;
        esac
    fi
done

echo "Criando raiz Debian 13 amd64..."
debootstrap --arch=amd64 --variant=minbase --keyring="$KEYRING" \
    --components=main,contrib,non-free,non-free-firmware \
    --include=ca-certificates,debian-archive-keyring,debconf,gnupg,systemd-sysv,locales,console-setup,keyboard-configuration,xkb-data,initramfs-tools,python3 \
    trixie "$ROOTFS" https://deb.debian.org/debian

bind_runtime() {
    local source="$1" destination="$2"
    install -d -m 0755 "$destination"
    mount --rbind "$source" "$destination"
    MOUNTS+=("$destination")
    mount --make-rslave "$destination"
}
bind_runtime /dev "$ROOTFS/dev"
bind_runtime /proc "$ROOTFS/proc"
bind_runtime /sys "$ROOTFS/sys"
bind_runtime /run "$ROOTFS/run"
install -d -m 0755 "$ROOTFS/run/brasil-apt-site"
mount --bind "$APT_SITE" "$ROOTFS/run/brasil-apt-site"
MOUNTS+=("$ROOTFS/run/brasil-apt-site")
mount -o remount,bind,ro "$ROOTFS/run/brasil-apt-site"

RESOLVER="/run/systemd/resolve/resolv.conf"
[[ -s "$RESOLVER" ]] || RESOLVER="/etc/resolv.conf"
if [[ -e "$ROOTFS/etc/resolv.conf" || -L "$ROOTFS/etc/resolv.conf" ]]; then
    cp -a "$ROOTFS/etc/resolv.conf" "$WORK/resolv"
    RESOLV_SAVED=true
fi
rm -f "$ROOTFS/etc/resolv.conf"
install -m 0644 "$RESOLVER" "$ROOTFS/etc/resolv.conf"

install -D -m 0644 "$KEYRING" "$ROOTFS/usr/share/keyrings/debian-archive-keyring.pgp"
install -D -m 0644 "$BRASIL_KEYRING" "$ROOTFS/usr/share/keyrings/brasil-linux-archive-keyring.gpg"
rm -f "$ROOTFS/etc/apt/sources.list" "$ROOTFS/etc/apt/sources.list.d/"*.list "$ROOTFS/etc/apt/sources.list.d/"*.sources
install -d -m 0755 "$ROOTFS/etc/apt/sources.list.d"
cat >"$ROOTFS/etc/apt/sources.list.d/debian.sources" <<'EOF'
Types: deb
URIs: https://deb.debian.org/debian
Suites: trixie trixie-updates
Components: main contrib non-free non-free-firmware
Architectures: amd64
Signed-By: /usr/share/keyrings/debian-archive-keyring.pgp

Types: deb
URIs: https://cloudfront.debian.net/debian-security/
Suites: trixie-security
Components: main contrib non-free non-free-firmware
Architectures: amd64
Signed-By: /usr/share/keyrings/debian-archive-keyring.pgp
EOF
BACKPORTS_SOURCE="$ROOTFS/etc/apt/sources.list.d/brasil-firmware-backports.sources"
[[ ! -e "$BACKPORTS_SOURCE" && ! -L "$BACKPORTS_SOURCE" ]] || fail "Fonte temporária Trixie Backports já existe."
cat >"$BACKPORTS_SOURCE" <<'EOF'
Types: deb
URIs: https://deb.debian.org/debian/
Suites: trixie-backports
Components: main non-free-firmware
Architectures: amd64
Signed-By: /usr/share/keyrings/debian-archive-keyring.pgp
EOF
chmod 0644 "$BACKPORTS_SOURCE"
cat >"$ROOTFS/etc/apt/sources.list.d/brasil-linux.sources" <<'EOF'
Types: deb
URIs: file:/run/brasil-apt-site
Suites: trixie
Components: main
Architectures: amd64
Signed-By: /usr/share/keyrings/brasil-linux-archive-keyring.gpg
EOF
chmod 0644 "$ROOTFS/etc/apt/sources.list.d/"*.sources

printf '%s\n' 'shared/default-x-display-manager select lightdm' | chroot "$ROOTFS" /usr/bin/debconf-set-selections
if [[ -L "$POLICY" || (-e "$POLICY" && ! -f "$POLICY") ]]; then fail "policy-rc.d existente não é arquivo regular."; fi
if [[ -f "$POLICY" ]]; then
    cp -a "$POLICY" "$WORK/policy"
    POLICY_SAVED=true
fi
printf '%s\n' '#!/bin/sh' 'exit 101' >"$POLICY"
chmod 0755 "$POLICY"
POLICY_ACTIVE=true

echo "Atualizando índices APT Debian, Backports e BRASIL assinados..."
chroot "$ROOTFS" /usr/bin/env DEBIAN_FRONTEND=noninteractive /usr/bin/apt-get \
    -o APT::Update::Error-Mode=any -o Acquire::Retries=5 -o Acquire::https::Timeout=30 -o Acquire::ForceIPv4=true update

[[ "${#APT_FIRMWARE_PACKAGES[@]}" -gt 0 ]] || fail "O manifesto Xfce não definiu firmware e ferramentas de initramfs."
echo "Instalando primeiro firmware e suporte ao initramfs; somente Intel/Realtek usam Trixie Backports..."
chroot "$ROOTFS" /usr/bin/env DEBIAN_FRONTEND=noninteractive DEBCONF_NONINTERACTIVE_SEEN=true \
    /usr/bin/apt-get -y --no-install-recommends -o APT::Install-Recommends=false \
    -o Acquire::Retries=5 install "${APT_FIRMWARE_PACKAGES[@]}"

for package in firmware-intel-graphics firmware-realtek; do
    version="$(chroot "$ROOTFS" /usr/bin/dpkg-query -W -f='${Version}' "$package")"
    [[ "$version" == *"~bpo13+"* ]] || fail "$package não veio da suite Trixie Backports: $version."
done
for firmware in \
    i915/xe3lpd_3002_dmc.bin \
    rtl_nic/rtl8127a-1.fw; do
    [[ -s "$ROOTFS/usr/lib/firmware/$firmware" || -s "$ROOTFS/lib/firmware/$firmware" ]] ||
        fail "Firmware obrigatório ausente antes da instalação do kernel: $firmware."
done
# wireless-regdb exposes its active files through Debian-managed alternatives.
# Resolve absolute /etc/alternatives symlinks inside the target root, not on the
# GitHub runner host, where those absolute links would resolve to the host /etc.
for firmware in regulatory.db regulatory.db.p7s; do
    chroot "$ROOTFS" /usr/bin/test -s "/lib/firmware/$firmware" ||
        fail "Firmware regulatório indisponível no sistema-alvo: $firmware."
done
[[ -x "$ROOTFS/usr/bin/zstd" || -x "$ROOTFS/bin/zstd" ]] || fail "zstd não foi instalado antes da geração do initramfs."

echo "Removendo a fonte e os índices temporários Trixie Backports..."
rm -f -- "$BACKPORTS_SOURCE"
find "$ROOTFS/var/lib/apt/lists" -type f -name '*trixie-backports*' -delete
if [[ -e "$BACKPORTS_SOURCE" || -L "$BACKPORTS_SOURCE" ]] ||
    grep -R -E '^[[:space:]]*Suites:.*trixie-backports|^[[:space:]]*deb .*trixie-backports' \
        "$ROOTFS/etc/apt" 2>/dev/null ||
    find "$ROOTFS/var/lib/apt/lists" -type f -name '*trixie-backports*' -print -quit | grep -q .; then
    fail "Trixie Backports permaneceu configurado após instalar apenas os firmwares selecionados."
fi
chroot "$ROOTFS" /usr/bin/dpkg-query -W -f='${binary:Package} ${Version}\\n' \
    firmware-intel-graphics firmware-realtek wireless-regdb zstd

echo "Instalando os demais pacotes comuns, kernel BRASIL e Xfce..."
chroot "$ROOTFS" /usr/bin/env DEBIAN_FRONTEND=noninteractive DEBCONF_NONINTERACTIVE_SEEN=true \
    /usr/bin/apt-get -y --no-install-recommends -o APT::Install-Recommends=false \
    -o Acquire::Retries=5 install "${APT_PACKAGES[@]}" "${LOCAL_PATHS[@]}"
# Replace the build-only file: source with the public HTTPS source in the installed system.
cat >"$ROOTFS/etc/apt/sources.list.d/brasil-linux.sources" <<'EOF'
Types: deb
URIs: https://brasillinuxoficial.github.io/BRASIL-LINUX/
Suites: trixie
Components: main
Architectures: amd64
Signed-By: /usr/share/keyrings/brasil-linux-archive-keyring.gpg
EOF
chmod 0644 "$ROOTFS/etc/apt/sources.list.d/brasil-linux.sources"

rm -f "$ROOTFS/etc/resolv.conf"
if [[ "$RESOLV_SAVED" == true ]]; then cp -a "$WORK/resolv" "$ROOTFS/etc/resolv.conf"; else rm -f "$ROOTFS/etc/resolv.conf"; fi
RESOLV_SAVED=false

bash "$ROOT/scripts/configure-ptbr-defaults.sh" "$ROOTFS"
bash "$ROOT/scripts/configure-flathub-remote.sh" "$ROOTFS"
chroot "$ROOTFS" /usr/bin/systemctl --root=/ enable NetworkManager.service systemd-timesyncd.service lightdm.service

copy_tool() {
    local source="$1" name="$2" mode="$3"
    [[ -s "$source" && ! -L "$source" ]] || fail "Utilitário BRASIL ausente: $source."
    install -D -m "$mode" "$source" "$ROOTFS/usr/local/bin/$name"
}
copy_tool "$ROOT/scripts/blackstar-test.sh" blackstar-test 0755
copy_tool "$ROOT/scripts/blackstar-nvidia-gpu-report.py" blackstar-nvidia-gpu-report.py 0644
copy_tool "$ROOT/scripts/blackstar-hw-audit.sh" blackstar-hw-audit 0755
copy_tool "$ROOT/scripts/blackstar-redact.py" blackstar-redact.py 0644
copy_tool "$ROOT/scripts/blackstar-bug-report.py" blackstar-bug-report 0755
copy_tool "$ROOT/scripts/blackstar-mr9a-audit.sh" blackstar-mr9a-audit 0755
install -d -m 0755 "$ROOTFS/usr/share/applications"
for desktop in blackstar-bug-report.desktop blackstar-test.desktop blackstar-mr9a-audit.desktop; do
    source_file="$ROOT/build/includes.chroot/usr/share/applications/$desktop"
    [[ -s "$source_file" && ! -L "$source_file" ]] || fail "Atalho BRASIL ausente: $source_file."
    install -m 0644 "$source_file" "$ROOTFS/usr/share/applications/$desktop"
done

rm -rf "$SEED" "$ROOTFS/var/lib/apt/lists/"* "$ROOTFS/var/cache/apt/archives/"*.deb
find "$ROOTFS/var/log" -type f -exec truncate -s 0 {} + 2>/dev/null || true
rm -f "$ROOTFS"/var/log/*.gz "$ROOTFS"/var/log/*.1 "$ROOTFS"/etc/ssh/ssh_host_* "$ROOTFS"/var/lib/systemd/random-seed
: >"$ROOTFS/etc/machine-id"
chmod 0444 "$ROOTFS/etc/machine-id"
# Debian clone/image practice: clear the D-Bus copy too, so first boot creates
# a fresh machine identity instead of retaining the builder's chroot identity.
rm -f -- "$ROOTFS/var/lib/dbus/machine-id"
[[ ! -e "$ROOTFS/var/lib/dbus/machine-id" && ! -L "$ROOTFS/var/lib/dbus/machine-id" ]] ||
    fail "A identidade temporária do D-Bus permaneceu na imagem Xfce."

echo "Validando pacotes e a ausência de componentes KDE..."
for package in "${TARGET_PACKAGES[@]}" "${BRASIL_NAMES[@]}" "${KERNEL_NAMES[@]}"; do
    status="$(chroot "$ROOTFS" /usr/bin/dpkg-query -W -f='${db:Status-Abbrev}' "$package" 2>/dev/null || true)"
    [[ "$status" == "ii " ]] || fail "Pacote obrigatório ausente: $package ($status)."
done
for required_path in "$ROOTFS/usr/bin/startxfce4" "$ROOTFS/usr/sbin/lightdm" "$ROOTFS/etc/X11/default-display-manager" "$ROOTFS/usr/share/xsessions/xfce.desktop"; do
    [[ -s "$required_path" && ! -L "$required_path" ]] || fail "Componente Xfce/LightDM ausente: $required_path."
done
[[ "$(tr -d '\r\n' <"$ROOTFS/etc/X11/default-display-manager")" == /usr/sbin/lightdm ]] || fail "LightDM não é o gerenciador de login padrão."
KDE_PACKAGES="$(chroot "$ROOTFS" /usr/bin/dpkg-query -W -f='${Package}\n' 2>/dev/null | grep -E '^(task-kde-|task-brazilian-portuguese-kde-desktop$|plasma-|kwin-|sddm$|kdialog$|plasma-discover|kde-)' || true)"
[[ -z "$KDE_PACKAGES" ]] || {
    printf '%s\n' "$KDE_PACKAGES" >&2
    fail "A imagem Xfce contém componentes KDE."
}

rm -f "$POLICY"
if [[ "$POLICY_SAVED" == true ]]; then cp -a "$WORK/policy" "$POLICY"; fi
POLICY_ACTIVE=false
POLICY_SAVED=false
for ((index = ${#MOUNTS[@]} - 1; index >= 0; index--)); do umount -R "${MOUNTS[index]}"; done
MOUNTS=()

echo "Gerando SquashFS Xfce com Zstandard..."
mksquashfs "$ROOTFS" "$IMAGE" -noappend -comp zstd -Xcompression-level 15 -b 1M \
    -processors "$JOBS" -mkfs-time 0 -reproducible >/dev/null
[[ -s "$IMAGE" && ! -L "$IMAGE" ]] || fail "SquashFS Xfce não foi gerado."
unsquashfs -s "$IMAGE" >/dev/null

SIZE="$(stat -c '%s' "$IMAGE")"
EXPANDED_SIZE="$(du -sb "$ROOTFS" | awk '{print $1}')"
[[ "$SIZE" =~ ^[0-9]+$ && "$SIZE" -gt 0 && "$SIZE" -lt 1900000000 ]] || fail "SquashFS excede o limite de 1,9 GB para assets de Release."
[[ "$EXPANDED_SIZE" =~ ^[0-9]+$ && "$EXPANDED_SIZE" -gt 0 ]] || fail "Tamanho expandido inválido."
SHA256="$(sha256sum "$IMAGE" | awk '{print $1}')"
[[ "$SHA256" =~ ^[a-f0-9]{64}$ ]] || fail "SHA-256 do SquashFS inválido."

MANIFEST_ROOT="$WORK/manifest"
install -d -m 0755 "$MANIFEST_ROOT/DEBIAN" "$MANIFEST_ROOT/usr/share/brasil-linux"
awk -v version="$VERSION" '/^Version: / {print "Version: " version; next} {print}' "$CONTROL" >"$MANIFEST_ROOT/DEBIAN/control"
cat >"$MANIFEST_ROOT/usr/share/brasil-linux/xfce-rootfs.manifest" <<EOF
format=1
version=$VERSION
architecture=amd64
asset=$ASSET
sha256=$SHA256
size=$SIZE
expanded_size=$EXPANDED_SIZE
url=$URL
source_commit=$SOURCE_COMMIT
EOF
chmod 0644 "$MANIFEST_ROOT/usr/share/brasil-linux/xfce-rootfs.manifest"
dpkg-deb --root-owner-group --build "$MANIFEST_ROOT" "$MANIFEST_DEB" >/dev/null
[[ "$(dpkg-deb -f "$MANIFEST_DEB" Package)" == brasil-xfce-rootfs ]] || fail "Pacote-manifest inválido."
[[ "$(dpkg-deb -f "$MANIFEST_DEB" Version)" == "$VERSION" ]] || fail "Versão do manifesto divergente."
[[ "$(dpkg-deb -f "$MANIFEST_DEB" Architecture)" == all ]] || fail "Pacote-manifest deve ser Architecture: all."

(cd "$BRASIL_DIR" && sha256sum ./*.deb >SHA256SUMS && sha256sum --check --strict SHA256SUMS)
cat >"$OUT/release-metadata.env" <<EOF
ROOTFS_VERSION=$VERSION
ROOTFS_TAG=$TAG
ROOTFS_ASSET=$ASSET
ROOTFS_SHA256=$SHA256
ROOTFS_SIZE=$SIZE
ROOTFS_URL=$URL
ROOTFS_EXPANDED_SIZE=$EXPANDED_SIZE
ROOTFS_SOURCE_COMMIT=$SOURCE_COMMIT
EOF
chmod 0644 "$OUT/release-metadata.env"
echo "SquashFS Xfce pronto: $SIZE bytes compactados; $EXPANDED_SIZE bytes expandidos."
echo "Manifesto APT criado: $MANIFEST_DEB."
