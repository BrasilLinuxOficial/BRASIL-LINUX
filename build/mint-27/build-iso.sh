#!/usr/bin/env bash
set -Eeuo pipefail

usage() {
    echo "Uso: $0 BASE_ISO SHA256SUM SHA256SUM_GPG MINT_SIGNING_KEY OUTPUT_ISO WORKDIR" >&2
    exit 2
}

[[ $# -eq 6 ]] || usage
BASE_ISO="$(realpath "$1")"
CHECKSUMS="$(realpath "$2")"
CHECKSUMS_SIG="$(realpath "$3")"
MINT_KEY="$(realpath "$4")"
OUTPUT_ISO="$(realpath -m "$5")"
WORKDIR="$(realpath -m "$6")"

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "$SCRIPT_DIR/../.." && pwd)"
cd "$REPO_ROOT"

fail() {
    echo "ERRO: $*" >&2
    exit 1
}

[[ -f "$BASE_ISO" && -f "$CHECKSUMS" && -f "$CHECKSUMS_SIG" && -f "$MINT_KEY" ]] || fail "ISO ou arquivos de autenticação ausentes."
[[ "$WORKDIR" != "/" && "$OUTPUT_ISO" != "/" ]] || fail "Diretório de trabalho ou saída inválido."

# Never let a mistaken output path destroy the authenticated base ISO or its
# checksum/signature/key inputs. Keep generated output outside the disposable
# work directory, whose contents are recreated on every build.
for input in "$BASE_ISO" "$CHECKSUMS" "$CHECKSUMS_SIG" "$MINT_KEY"; do
    [[ "$OUTPUT_ISO" != "$input" ]] || fail "A ISO de saída não pode sobrescrever um arquivo de entrada: $input"
    case "$input" in
        "$WORKDIR"/*) fail "O diretório de trabalho não pode conter arquivos de entrada: $input" ;;
    esac
done
[[ "$OUTPUT_ISO" != "$WORKDIR" ]] || fail "A ISO de saída não pode ser o próprio diretório de trabalho."
case "$OUTPUT_ISO" in
    "$WORKDIR"/*) fail "A ISO de saída deve ficar fora do diretório de trabalho descartável." ;;
esac
[[ "$EUID" -eq 0 ]] || fail "Execute como root (sudo)."

for command in xorriso unsquashfs mksquashfs chroot dpkg-query dpkg-deb apt-get mount umount mountpoint gpg curl python3; do
    command -v "$command" >/dev/null 2>&1 || fail "Comando ausente: $command"
done

bash "$SCRIPT_DIR/verify-base-iso.sh" "$BASE_ISO" "$CHECKSUMS" "$CHECKSUMS_SIG" "$MINT_KEY"

rm -rf "$WORKDIR/rootfs" "$WORKDIR/casper" "$WORKDIR/overlay" "$WORKDIR/packages" "$WORKDIR/report"
mkdir -p "$WORKDIR/rootfs" "$WORKDIR/casper" "$WORKDIR/overlay/casper" "$WORKDIR/overlay/.disk" "$WORKDIR/overlay/boot/grub" "$WORKDIR/overlay/isolinux" "$WORKDIR/packages" "$WORKDIR/report"
mkdir -p "$(dirname "$OUTPUT_ISO")"
rm -f "$OUTPUT_ISO" "$OUTPUT_ISO.sha256"

xorriso -osirrox on -indev "$BASE_ISO" -extract /casper/filesystem.squashfs "$WORKDIR/filesystem.squashfs"
xorriso -osirrox on -indev "$BASE_ISO" -extract /casper/filesystem.manifest "$WORKDIR/casper/filesystem.manifest"
xorriso -osirrox on -indev "$BASE_ISO" -extract /casper/filesystem.manifest-remove "$WORKDIR/casper/filesystem.manifest-remove"
xorriso -osirrox on -indev "$BASE_ISO" -extract /casper/filesystem.size "$WORKDIR/casper/filesystem.size"
xorriso -osirrox on -indev "$BASE_ISO" -extract /.disk/README.diskdefines "$WORKDIR/overlay/.disk/README.diskdefines"
xorriso -osirrox on -indev "$BASE_ISO" -extract /boot/grub/grub.cfg "$WORKDIR/overlay/boot/grub/grub.cfg"
xorriso -osirrox on -indev "$BASE_ISO" -extract /isolinux/live.cfg "$WORKDIR/overlay/isolinux/live.cfg"

test -s "$WORKDIR/casper/filesystem.manifest-remove"
for package in brasil-release brasil-security-updates brasil-wallpaper brasil-xfce-branding; do
    ! grep -Fxq "$package" "$WORKDIR/casper/filesystem.manifest-remove" || fail "$package consta em filesystem.manifest-remove."
done

unsquashfs -d "$WORKDIR/rootfs" "$WORKDIR/filesystem.squashfs"
rm -f "$WORKDIR/filesystem.squashfs"
grep -Fq 'RELEASE=27' "$WORKDIR/rootfs/etc/linuxmint/info" || fail "Rootfs não é Linux Mint 27."
grep -Fq 'Pin-Priority: -10' "$WORKDIR/rootfs/etc/apt/preferences.d/nosnap.pref" || fail "Pinning anti-Snap da ISO-base ausente."
grep -Fq 'multiverse' "$WORKDIR/rootfs/etc/apt/sources.list.d/official-package-repositories.sources" || fail "Multiverse não está ativo na base Mint."

bash scripts/build-brasil-packages.sh "$WORKDIR/packages"
for package in brasil-release brasil-security-updates brasil-wallpaper brasil-xfce-branding; do
    compgen -G "$WORKDIR/packages/${package}_*.deb" >/dev/null || fail "Pacote .deb ausente: $package"
done
mkdir -p "$WORKDIR/rootfs/tmp/brasil-mint-packages"
cp "$WORKDIR/packages"/brasil-release_*.deb "$WORKDIR/rootfs/tmp/brasil-mint-packages/"
cp "$WORKDIR/packages"/brasil-security-updates_*.deb "$WORKDIR/rootfs/tmp/brasil-mint-packages/"
cp "$WORKDIR/packages"/brasil-wallpaper_*.deb "$WORKDIR/rootfs/tmp/brasil-mint-packages/"
cp "$WORKDIR/packages"/brasil-xfce-branding_*.deb "$WORKDIR/rootfs/tmp/brasil-mint-packages/"

ROOTFS="$WORKDIR/rootfs"
RESOLV_EXISTED=0
if [[ -e "$ROOTFS/etc/resolv.conf" || -L "$ROOTFS/etc/resolv.conf" ]]; then
    cp -a "$ROOTFS/etc/resolv.conf" "$WORKDIR/resolv.conf.original"
    RESOLV_EXISTED=1
fi
rm -f "$ROOTFS/etc/resolv.conf"
cp /etc/resolv.conf "$ROOTFS/etc/resolv.conf"

cleanup_mounts() {
    set +e
    mountpoint -q "$ROOTFS/dev" && umount -R "$ROOTFS/dev"
    mountpoint -q "$ROOTFS/proc" && umount "$ROOTFS/proc"
    mountpoint -q "$ROOTFS/sys" && umount "$ROOTFS/sys"
    rm -f "$ROOTFS/etc/resolv.conf"
    if [[ "$RESOLV_EXISTED" -eq 1 ]]; then
        cp -a "$WORKDIR/resolv.conf.original" "$ROOTFS/etc/resolv.conf"
    fi
}
trap cleanup_mounts EXIT

mount --rbind /dev "$ROOTFS/dev"
mount --make-rslave "$ROOTFS/dev"
mount -t proc proc "$ROOTFS/proc"
mount -t sysfs sysfs "$ROOTFS/sys"

chroot "$ROOTFS" /bin/bash -Eeuo pipefail -c '
    apt-get update
    DEBIAN_FRONTEND=noninteractive apt-get install -y \
      /tmp/brasil-mint-packages/brasil-release_*.deb \
      /tmp/brasil-mint-packages/brasil-security-updates_*.deb \
      /tmp/brasil-mint-packages/brasil-wallpaper_*.deb \
      /tmp/brasil-mint-packages/brasil-xfce-branding_*.deb
    apt-mark manual brasil-release brasil-security-updates brasil-wallpaper brasil-xfce-branding
    /usr/libexec/brasil-linux/configure-security-auto-updates --installed-system
' | tee "$WORKDIR/report/chroot-install.log"

bash "$SCRIPT_DIR/configure-google-chrome-repo.sh" "$ROOTFS"
chroot "$ROOTFS" apt-get update | tee "$WORKDIR/report/google-chrome-update.log"
chroot "$ROOTFS" apt-cache policy google-chrome-stable > "$WORKDIR/report/google-chrome-policy.txt"
grep -Eq '^  Candidate: [^ (]' "$WORKDIR/report/google-chrome-policy.txt" || fail "O APT não encontrou candidato google-chrome-stable."
chroot "$ROOTFS" apt-cache policy snapd > "$WORKDIR/report/snapd-policy.txt"
grep -E '[[:space:]]-10$' "$WORKDIR/report/snapd-policy.txt" >/dev/null || fail "O pinning de snapd não está efetivo."
chroot "$ROOTFS" apt-config dump > "$WORKDIR/report/apt-config.dump"
chroot "$ROOTFS" apt-get -s autoremove > "$WORKDIR/report/autoremove-simulation.txt"
chroot "$ROOTFS" dpkg-query -W -f='${db:Status-Abbrev}\t${Package}\t${Version}\n' |
    awk -F '\t' '$1 ~ /^ii/ { print $2 "\t" $3 }' | LC_ALL=C sort > "$WORKDIR/report/installed-packages.tsv"

grep -Fqx 'ID=brasil' "$ROOTFS/usr/lib/os-release" || fail "ID BRASIL ausente."
grep -Fqx 'ID_LIKE="linuxmint ubuntu debian"' "$ROOTFS/usr/lib/os-release" || fail "ID_LIKE incompatível com Mint/Ubuntu."
grep -Fqx 'BRASIL_UPSTREAM_ID=linuxmint' "$ROOTFS/usr/lib/os-release" || fail "Upstream Mint ausente."
grep -Fqx 'BRASIL_UPSTREAM_CODENAME=adrien' "$ROOTFS/usr/lib/os-release" || fail "Codename Mint ausente."
grep -Fqx 'BRASIL_BASE_ID=ubuntu' "$ROOTFS/usr/lib/os-release" || fail "Base Ubuntu ausente."
grep -Fqx 'BRASIL_BASE_CODENAME=resolute' "$ROOTFS/usr/lib/os-release" || fail "Codename Ubuntu ausente."
test -s "$ROOTFS/etc/linuxmint/info" || fail "Metadados Mint removidos."
test -s "$ROOTFS/etc/apt/preferences.d/nosnap.pref" || fail "Pinning anti-Snap removido."
grep -Fq 'Pin-Priority: -10' "$ROOTFS/etc/apt/preferences.d/nosnap.pref" || fail "Pinning anti-Snap alterado."
grep -Fq 'multiverse' "$ROOTFS/etc/apt/sources.list.d/official-package-repositories.sources" || fail "Multiverse desativado."
test -s "$ROOTFS/usr/share/flatpak/remotes.d/flathub.flatpakrepo" || fail "Flathub ausente."
test -s "$ROOTFS/usr/share/backgrounds/brasil-linux/brasil-wallpaper-claro.jpg" || fail "Wallpaper BRASIL ausente."
test -s "$ROOTFS/etc/skel/.config/xfce4/xfconf/xfce-perchannel-xml/xfce4-panel.xml" || fail "Painel Xfce BRASIL ausente."
test -s "$ROOTFS/etc/apt/keyrings/google-chrome.gpg" || fail "Keyring Chrome ausente."
grep -Fqx 'deb [arch=amd64 signed-by=/etc/apt/keyrings/google-chrome.gpg] https://dl.google.com/linux/chrome/deb/ stable main' "$ROOTFS/etc/apt/sources.list.d/google-chrome.list" || fail "Fonte APT Chrome incorreta."

for package in brasil-release brasil-security-updates brasil-wallpaper brasil-xfce-branding mint-meta-xfce mintinstall mintupdate flatpak unattended-upgrades powermgmt-base; do
    status="$(chroot "$ROOTFS" dpkg-query -W -f='${Status}' "$package")"
    [[ "$status" == "install ok installed" ]] || fail "Pacote esperado ausente: $package ($status)"
done

for package in snapd gnome-software lightdm-gtk-greeter google-chrome-stable brasil-t495-power; do
    if chroot "$ROOTFS" dpkg-query -W -f='${Status}' "$package" 2>/dev/null | grep -q 'install ok installed'; then
        fail "Pacote não permitido instalado: $package"
    fi
done

for forbidden in brasil-kernel-migrate brasil-kernel-transition-cleanup.service brasil-bluez-obex-policy; do
    if find "$ROOTFS" -path "$ROOTFS/proc" -prune -o -path "$ROOTFS/dev" -prune -o -path "$ROOTFS/sys" -prune -o -name "$forbidden" -print -quit | grep -q .; then
        fail "Componente legado encontrado no rootfs: $forbidden"
    fi
done
if find "$ROOTFS" -path "$ROOTFS/proc" -prune -o -path "$ROOTFS/dev" -prune -o -path "$ROOTFS/sys" -prune -o -type f -name '*.snap' -print -quit | grep -q .; then
    fail "Arquivo .snap encontrado no rootfs."
fi

grep -Fq 'Unattended-Upgrade::Origins-Pattern:: "origin=Ubuntu,codename=resolute-security";' "$WORKDIR/report/apt-config.dump" || fail "Origem Ubuntu Security ausente."
grep -Fq 'Unattended-Upgrade::Automatic-Reboot "false";' "$WORKDIR/report/apt-config.dump" || fail "Reboot automático não foi desativado."
grep -Fq 'Unattended-Upgrade::OnlyOnACPower "true";' "$WORKDIR/report/apt-config.dump" || fail "Restrição AC ausente."
grep -Fq 'APT::Periodic::Unattended-Upgrade "1";' "$WORKDIR/report/apt-config.dump" || fail "Atualizações periódicas desativadas."
[[ "$(grep -Fc 'Unattended-Upgrade::Origins-Pattern:: "' "$WORKDIR/report/apt-config.dump")" -eq 3 ]] || fail "A política contém origens inesperadas."
! grep -Fq 'Unattended-Upgrade::Allowed-Origins::' "$WORKDIR/report/apt-config.dump" || fail "Allowed-Origins amplo permanece ativo."
if grep -Fq 'brasil-bluez-obex-policy' "$WORKDIR/report/chroot-install.log"; then
    fail "Uma recomendação residual tentou instalar o workaround BlueZ removido."
fi
if grep -E '^Remv (brasil-release|brasil-security-updates|brasil-wallpaper|brasil-xfce-branding)(:| )' "$WORKDIR/report/autoremove-simulation.txt"; then
    fail "apt autoremove tentou remover um pacote BRASIL."
fi

chroot "$ROOTFS" apt-get clean
rm -rf "$ROOTFS/tmp/brasil-mint-packages"
cleanup_mounts
trap - EXIT

dpkg-query --admindir="$ROOTFS/var/lib/dpkg" -W -f='${db:Status-Abbrev}\t${Package}\t${Version}\n' |
    awk -F '\t' '$1 ~ /^ii/ { print $2 "\t" $3 }' | LC_ALL=C sort > "$WORKDIR/casper/filesystem.manifest"
du -sx --block-size=1 "$ROOTFS" | awk '{ print $1 }' > "$WORKDIR/casper/filesystem.size"
! grep -Eq '^(brasil-release|brasil-security-updates|brasil-wallpaper|brasil-xfce-branding)[[:space:]]' "$WORKDIR/casper/filesystem.manifest-remove" || fail "Pacote BRASIL foi incluído no manifesto de remoção."

cp "$WORKDIR/overlay/.disk/README.diskdefines" "$WORKDIR/overlay/.disk/README.diskdefines.original"
sed -i 's/Linux Mint 27 Xfce 64-bit/BRASIL-LINUX 27 Xfce 64-bit/g' "$WORKDIR/overlay/.disk/README.diskdefines"
printf 'BRASIL-LINUX 27 Xfce 64-bit\n' > "$WORKDIR/overlay/.disk/info"
sed -i 's/Linux Mint 27 Xfce 64-bit/BRASIL-LINUX 27 Xfce 64-bit/g' "$WORKDIR/overlay/boot/grub/grub.cfg"
sed -i 's/Linux Mint 27 Xfce 64-bit/BRASIL-LINUX 27 Xfce 64-bit/g' "$WORKDIR/overlay/isolinux/live.cfg"

python3 - "$REPO_ROOT/wallpapers/brasil-wallpaper-escuro.jpg" \
    "$WORKDIR/overlay/isolinux/splash.png" \
    "$WORKDIR/overlay/boot/grub/splash.png" <<'PY'
import sys
from PIL import Image, ImageOps

source = Image.open(sys.argv[1]).convert("RGB")
for destination in sys.argv[2:]:
    splash = ImageOps.fit(source, (640, 480), method=Image.Resampling.LANCZOS,
                          centering=(0.5, 0.5))
    splash.save(destination, format="PNG", optimize=True)
PY

mksquashfs "$ROOTFS" "$WORKDIR/overlay/casper/filesystem.squashfs" -comp xz -b 131072 -noappend -processors "$(nproc)" -no-progress
rm -rf "$ROOTFS"

xorriso -indev "$BASE_ISO" -outdev "$OUTPUT_ISO" \
    -map "$WORKDIR/overlay/casper/filesystem.squashfs" /casper/filesystem.squashfs \
    -map "$WORKDIR/casper/filesystem.manifest" /casper/filesystem.manifest \
    -map "$WORKDIR/casper/filesystem.size" /casper/filesystem.size \
    -map "$WORKDIR/overlay/.disk/info" /.disk/info \
    -map "$WORKDIR/overlay/.disk/README.diskdefines" /.disk/README.diskdefines \
    -map "$WORKDIR/overlay/boot/grub/grub.cfg" /boot/grub/grub.cfg \
    -map "$WORKDIR/overlay/isolinux/live.cfg" /isolinux/live.cfg \
    -map "$WORKDIR/overlay/isolinux/splash.png" /isolinux/splash.png \
    -map "$WORKDIR/overlay/boot/grub/splash.png" /boot/grub/splash.png \
    -boot_image any replay -commit

rm -f "$WORKDIR/overlay/casper/filesystem.squashfs"
xorriso -indev "$OUTPUT_ISO" -report_el_torito plain > "$WORKDIR/report/output-el-torito.txt" 2>&1
xorriso -indev "$OUTPUT_ISO" -report_system_area plain > "$WORKDIR/report/output-system-area.txt" 2>&1
xorriso -osirrox on -indev "$OUTPUT_ISO" -extract /.disk/casper-uuid-generic "$WORKDIR/report/output-casper-uuid"
xorriso -osirrox on -indev "$OUTPUT_ISO" -extract /.disk/live-uuid "$WORKDIR/report/output-live-uuid"
xorriso -osirrox on -indev "$BASE_ISO" -extract /.disk/casper-uuid-generic "$WORKDIR/report/base-casper-uuid"
xorriso -osirrox on -indev "$BASE_ISO" -extract /.disk/live-uuid "$WORKDIR/report/base-live-uuid"
cmp "$WORKDIR/report/base-casper-uuid" "$WORKDIR/report/output-casper-uuid" || fail "UUID Casper foi alterado."
cmp "$WORKDIR/report/base-live-uuid" "$WORKDIR/report/output-live-uuid" || fail "UUID Live foi alterado."

xorriso -osirrox on -indev "$OUTPUT_ISO" -extract /casper/filesystem.squashfs "$WORKDIR/report/output-filesystem.squashfs"
unsquashfs -cat "$WORKDIR/report/output-filesystem.squashfs" usr/lib/os-release > "$WORKDIR/report/output-os-release.txt"
grep -Fqx 'ID=brasil' "$WORKDIR/report/output-os-release.txt" || fail "ISO final não contém ID=brasil."
grep -Fqx 'BRASIL_UPSTREAM_ID=linuxmint' "$WORKDIR/report/output-os-release.txt" || fail "ISO final não registra upstream Mint."
grep -Fq 'BRASIL-LINUX 27 Xfce 64-bit' "$WORKDIR/overlay/.disk/info" || fail "Metadados da ISO não foram reidentificados."
rm -f "$WORKDIR/report/output-filesystem.squashfs"

sha256sum "$OUTPUT_ISO" > "$OUTPUT_ISO.sha256"
cp "$OUTPUT_ISO.sha256" "$WORKDIR/report/output-iso.sha256"
echo "ISO BRASIL-LINUX Mint 27 Xfce criada: $OUTPUT_ISO"
