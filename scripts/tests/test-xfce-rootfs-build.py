#!/usr/bin/env python3
"""Validate retained Xfce rootfs publication and the current offline installer."""
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[2]


def read(name: str) -> str:
    return (ROOT / name).read_text(encoding="utf-8")


def require(text: str, item: str, where: str) -> None:
    if item not in text:
        raise SystemExit(f"ERRO: {where}: {item}")


for script in (
    "scripts/build-xfce-rootfs.sh",
    "scripts/retain-xfce-rootfs-manifests.sh",
    "scripts/prepare-calamares-target.sh",
    "scripts/cleanup-calamares-target.sh",
):
    result = subprocess.run(
        ["bash", "-n", str(ROOT / script)], capture_output=True, text=True
    )
    if result.returncode:
        raise SystemExit(f"ERRO: sintaxe Bash inválida em {script}: {result.stderr}")

# The signed, versioned rootfs publisher remains for already released ISOs.
# The current installer no longer downloads that second image.
builder = read("scripts/build-xfce-rootfs.sh")
for item in (
    "debootstrap --arch=amd64 --variant=minbase",
    "URIs: file:/run/brasil-apt-site",
    "Signed-By: /usr/share/keyrings/brasil-linux-archive-keyring.gpg",
    "apt-get -y --no-install-recommends",
    "APT_FIRMWARE_PACKAGES",
    "Suites: trixie-backports",
    "firmware-intel-graphics | firmware-realtek",
    "$package/trixie-backports",
    "i915/xe3lpd_3002_dmc.bin",
    "rtl_nic/rtl8127a-1.fw",
    "regulatory.db.p7s",
    'chroot "$ROOTFS" /usr/bin/test -s "/lib/firmware/$firmware"',
    "for firmware in regulatory.db regulatory.db.p7s; do",
    "wireless-regdb",
    "zstd",
    "URIs: https://brasillinuxoficial.github.io/BRASIL-LINUX/",
    'mksquashfs "$ROOTFS" "$IMAGE"',
    "-comp zstd",
    'unsquashfs -s "$IMAGE"',
    'sha256sum "$IMAGE"',
    "xfce-rootfs.manifest",
    "release-metadata.env",
    ': >"$ROOTFS/etc/machine-id"',
    'rm -f -- "$ROOTFS/var/lib/dbus/machine-id"',
    "brasil-xfce-rootfs_${VERSION}_all.deb",
):
    require(builder, item, "builder Xfce legado")
if builder.index("URIs: file:/run/brasil-apt-site") > builder.index(
    "apt-get -y --no-install-recommends"
):
    raise SystemExit("ERRO: o APT assinado do mesmo build precisa estar disponível antes da instalação.")
if builder.index("URIs: https://brasillinuxoficial.github.io/BRASIL-LINUX/") < builder.index(
    "apt-get -y --no-install-recommends"
):
    raise SystemExit("ERRO: a imagem publicada deve guardar a fonte APT pública, não file:// do runner.")
if builder.index('install "${APT_FIRMWARE_PACKAGES[@]}"') > builder.index(
    'install "${APT_PACKAGES[@]}"'
):
    raise SystemExit("ERRO: firmware e zstd precisam ser instalados antes do kernel.")
if builder.index('rm -f -- "$BACKPORTS_SOURCE"') > builder.index(
    'install "${APT_PACKAGES[@]}"'
):
    raise SystemExit("ERRO: Backports precisa ser removido antes da instalação do restante do sistema.")
if 'ln -s /etc/machine-id "$ROOTFS/var/lib/dbus/machine-id"' in builder:
    raise SystemExit("ERRO: a imagem Debian deve limpar o ID temporário do D-Bus, não impor um symlink.")

common = read("build/packages/target-common.list")
for forbidden in (
    "task-kde-desktop",
    "plasma-workspace",
    "sddm",
    "kdialog",
    "plasma-discover",
):
    if forbidden in common:
        raise SystemExit(f"ERRO: pacote KDE na lista comum do Xfce: {forbidden}.")
common_packages = {
    line.split("#", 1)[0].strip()
    for line in common.splitlines()
    if line.split("#", 1)[0].strip()
}
for package in (
    "wireless-regdb",
    "zstd",
    "firmware-intel-graphics",
    "firmware-realtek",
):
    if package not in common_packages:
        raise SystemExit(f"ERRO: pacote de firmware/suporte obrigatório ausente: {package}.")
if "firmware-ipw2x00" in common_packages:
    raise SystemExit("ERRO: não aceitar automaticamente a licença Intel IPW2x00.")
if "FIRMWARE_IPW2X00_LICENSE_READ_AND_ACCEPTED" in builder:
    raise SystemExit("ERRO: a compilação não pode declarar aceite de licença sem consentimento.")

# Current Calamares path: select the filesystem.squashfs already present on
# the Live media, extract it, and remove only the temporary symlink.
prepare = read("scripts/prepare-calamares-target.sh")
for item in (
    'mountpoint -q "$TARGET_ROOT"',
    "/run/live/medium",
    "/lib/live/mount/medium",
    "/run/initramfs/live",
    'SOURCE_IMAGE="$MEDIA_ROOT/live/filesystem.squashfs"',
    'ln -s "$SOURCE_IMAGE" "$TEMP_LINK"',
    'mv -Tf "$TEMP_LINK" "$SELECTED_IMAGE"',
    "sem download",
):
    require(prepare, item, "preparação offline Calamares")
for forbidden in (
    "apt-get",
    "apt-cache",
    "curl",
    "debootstrap",
    "rsync",
    "unsquashfs",
    "brasil-xfce-rootfs",
):
    if forbidden in prepare:
        raise SystemExit(f"ERRO: a instalação atual não pode baixar/reconstruir o destino: {forbidden}.")
cleanup = read("scripts/cleanup-calamares-target.sh")
for item in (
    'case "$SELECTED_TARGET" in',
    "/run/live/medium/live/filesystem.squashfs",
    "/lib/live/mount/medium/live/filesystem.squashfs",
    "/run/initramfs/live/live/filesystem.squashfs",
    'rm -f -- "$SELECTED_IMAGE"',
):
    require(cleanup, item, "limpeza offline Calamares")

configurator = read("scripts/configure-calamares-desktop-profiles.sh")
for item in (
    "shellprocess@prepare-target",
    "shellprocess@cleanup-target",
    "update_db: false",
    "skip_if_no_internet: false",
    "try_remove:",
):
    require(configurator, item, "configurador Calamares")

retention = read("scripts/retain-xfce-rootfs-manifests.sh")
require(
    retention,
    'fail "O índice APT anterior não está publicado',
    "retenção de manifestos antigos",
)
for item in (
    "apt-get",
    "apt-cache",
    "madison brasil-xfce-rootfs",
    "APT::Get::AllowUnauthenticated=false",
    'APT_KEYRING="$TEMP_ROOT/brasil-linux-archive-keyring.gpg"',
    'install -m 0644 -- "$KEYRING" "$APT_KEYRING"',
    'runuser -u _apt -- test -r "$APT_KEYRING"',
    'runuser -u _apt -- gpgv --keyring "$APT_KEYRING" "$TEMP_ROOT/previous-InRelease"',
    "Signed-By: $APT_KEYRING",
):
    require(retention, item, "retenção dos manifestos históricos")
if retention.index('apt-get "${APT_OPTIONS[@]}" update') > retention.index(
    'apt-cache "${APT_OPTIONS[@]}" madison'
):
    raise SystemExit("ERRO: manifestos históricos só podem ser obtidos após autenticar o índice anterior.")

workflow = read(".github/workflows/publish-upstream-kernel-apt.yml")
for item in (
    "build_xfce_rootfs:",
    "actions/upload-artifact@",
    "actions/download-artifact@",
    "scripts/build-xfce-rootfs.sh",
    "scripts/retain-xfce-rootfs-manifests.sh",
    "sudo bash scripts/retain-xfce-rootfs-manifests.sh",
    "ref: ${{ github.sha }}",
    '--target "$ROOTFS_SOURCE_COMMIT"',
    "gh release create",
    "APT_REPO_SIGNING_PRIVATE_KEY",
    "apt-ftparchive packages pool/main",
    "gpg",
    "actions/upload-pages-artifact@",
    "needs: [resolve, build_xfce_rootfs]",
):
    require(workflow, item, "publicação legada de rootfs")
if workflow.index("build_xfce_rootfs:") > workflow.index("  deploy:"):
    raise SystemExit("ERRO: o deploy Pages precisa esperar o rootfs/manifestos históricos.")

hook = read("build/hooks/9900-verify-brasil-kernel-apt-origin.hook.chroot")
for item in (
    "apt-cache policy brasil-xfce-branding",
    "xfce-branding-apt-policy.txt",
    "xfce-branding-expected-version",
    "Candidate:",
    "https://brasillinuxoficial.github.io/BRASIL-LINUX",
):
    require(hook, item, "hook APT de branding XFCE")
for obsolete in (
    "apt-cache policy brasil-xfce-rootfs",
    "xfce-rootfs-apt-policy.txt",
    "xfce-rootfs-version",
):
    if obsolete in hook:
        raise SystemExit(f"ERRO: o ISO novo não pode depender do manifesto de rootfs extra: {obsolete}.")

iso = read("scripts/build-base-iso.sh")
for item in (
    'install -m 0755 "$ROOT/scripts/prepare-calamares-target.sh"',
    'install -m 0755 "$ROOT/scripts/cleanup-calamares-target.sh"',
    'bash "$ROOT/scripts/configure-calamares-desktop-profiles.sh"',
    'CALAMARES_PREPARE_CONFIG="$BUILD_ROOT/etc/calamares/modules/prepare-target.conf"',
    'CALAMARES_CLEANUP_CONFIG="$BUILD_ROOT/etc/calamares/modules/cleanup-target.conf"',
    'LIVE_PREPARE_CONFIG="$LIVE_ROOT/etc/calamares/modules/prepare-target.conf"',
    'LIVE_CLEANUP_CONFIG="$LIVE_ROOT/etc/calamares/modules/cleanup-target.conf"',
    "shellprocess@prepare-target",
    "shellprocess@cleanup-target",
    "/run/calamares/selected-rootfs.squashfs",
):
    require(iso, item, "integração da ISO XFCE")
for obsolete in (
    "XFCE_ROOTFS_VERSION_FILE=",
    "xfce-rootfs-version",
    "apt-cache policy brasil-xfce-rootfs",
):
    if obsolete in iso:
        raise SystemExit(f"ERRO: a ISO única não deve depender de um segundo rootfs: {obsolete}.")

print("Rootfs legado e manifestos históricos preservados; Calamares atual usa SquashFS local e offline.")
