#!/usr/bin/env python3
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[2]
def read(name):
    return (ROOT / name).read_text(encoding="utf-8")
def require(text, item, where):
    if item not in text:
        raise SystemExit(f"ERRO: {where}: {item}")

for script in (
    "scripts/build-xfce-rootfs.sh",
    "scripts/retain-xfce-rootfs-manifests.sh",
    "scripts/prepare-calamares-target.sh",
    "scripts/cleanup-calamares-target.sh",
):
    result = subprocess.run(["bash", "-n", str(ROOT / script)], capture_output=True, text=True)
    if result.returncode:
        raise SystemExit(f"ERRO: sintaxe Bash inválida em {script}: {result.stderr}")

branding_builder = read("scripts/build-brasil-packages.sh")
for item in (
    '$XFCE_ROOT/etc/skel/.config/xfce4/xfconf/xfce-perchannel-xml/xfce4-desktop.xml',
    '$XFCE_ROOT/etc/skel/.config/xfce4/xfconf/xfce-perchannel-xml/xsettings.xml',
    '$XFCE_ROOT/etc/skel/.config/xfce4/xfconf/xfce-perchannel-xml/xfwm4.xml',
):
    require(branding_builder, item, "personalização Xfce por usuário novo")
if '$XFCE_ROOT/etc/xdg/xfce4/xfconf/xfce-perchannel-xml/xsettings.xml' in branding_builder:
    raise SystemExit("ERRO: o pacote BRASIL não pode disputar xsettings.xml com xfce4-settings.")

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
    require(builder, item, "builder Xfce")
if builder.index("URIs: file:/run/brasil-apt-site") > builder.index("apt-get -y --no-install-recommends"):
    raise SystemExit("ERRO: o APT assinado do mesmo build precisa estar disponível antes da instalação.")
if builder.index("URIs: https://brasillinuxoficial.github.io/BRASIL-LINUX/") < builder.index("apt-get -y --no-install-recommends"):
    raise SystemExit("ERRO: a imagem final deve guardar a fonte APT pública, não file:// do runner.")
if builder.index('install "${APT_FIRMWARE_PACKAGES[@]}"') > builder.index('install "${APT_PACKAGES[@]}"'):
    raise SystemExit("ERRO: firmware, wireless-regdb e zstd precisam ser instalados antes do kernel.")
if builder.index('rm -f -- "$BACKPORTS_SOURCE"') > builder.index('install "${APT_PACKAGES[@]}"'):
    raise SystemExit("ERRO: Trixie Backports precisa ser removido antes da instalação do restante do sistema.")
if 'ln -s /etc/machine-id "$ROOTFS/var/lib/dbus/machine-id"' in builder:
    raise SystemExit("ERRO: a imagem Debian deve limpar o ID temporário do D-Bus, não impor um symlink não padrão.")

common = read("build/packages/target-common.list")
for forbidden in ("task-kde-desktop", "plasma-workspace", "sddm", "kdialog", "plasma-discover"):
    if forbidden in common:
        raise SystemExit(f"ERRO: pacote KDE na lista comum do Xfce: {forbidden}.")

common_packages = {
    line.split("#", 1)[0].strip()
    for line in common.splitlines()
    if line.split("#", 1)[0].strip()
}
for required_firmware_package in ("wireless-regdb", "zstd", "firmware-intel-graphics", "firmware-realtek"):
    if required_firmware_package not in common_packages:
        raise SystemExit(f"ERRO: pacote de firmware/suporte obrigatório ausente: {required_firmware_package}.")
if "firmware-ipw2x00" in common_packages:
    raise SystemExit("ERRO: a imagem Xfce não pode aceitar automaticamente a licença do firmware Intel IPW2x00.")
if "FIRMWARE_IPW2X00_LICENSE_READ_AND_ACCEPTED" in builder:
    raise SystemExit("ERRO: a compilação Xfce não pode declarar aceita a licença Intel sem consentimento do usuário.")

prepare = read("scripts/prepare-calamares-target.sh")
kde = prepare.index('if [[ "$PROFILE" == kde ]]; then')
apt = prepare.index("for command in findmnt apt-get apt-cache curl")
if kde > apt:
    raise SystemExit("ERRO: KDE precisa sair antes de verificar APT/rede.")
for item in (
    'apt-get "${APT_OPTIONS[@]}" update',
    'apt-cache "${APT_OPTIONS[@]}" madison brasil-xfce-rootfs',
    'download "brasil-xfce-rootfs=$EXPECTED_VERSION"',
    "xfce-rootfs.manifest",
    "curl --fail --location",
    'sha256sum "$IMAGE_PART"',
    'unsquashfs -s "$IMAGE_PART"',
    "AVAILABLE_BYTES",
    'mv -- "$IMAGE_PART" "$FINAL_IMAGE"',
):
    require(prepare, item, "prepare-target Xfce")
for forbidden in ("debootstrap", "rsync", "apt-get install"):
    if forbidden in prepare:
        raise SystemExit(f"ERRO: o Calamares está construindo/instalando o Xfce no PC: {forbidden}.")

cleanup = read("scripts/cleanup-calamares-target.sh")
for item in (
    'rm -f -- "$EXPECTED_IMAGE" "$SELECTED_IMAGE"',
    'if [[ "$PROFILE" == kde ]]; then',
    "filesystem.squashfs",
):
    require(cleanup, item, "cleanup-target")

configurator = read("scripts/configure-calamares-desktop-profiles.sh")
for item in ("shellprocess@prepare-target", "shellprocess@cleanup-target", "update_db: false", "skip_if_no_internet: false", "try_remove:"):
    require(configurator, item, "configurador Calamares")
for item in ('content.index("  - shellprocess@prepare-target\\n")', 'content.index("  - unpackfs\\n")',
             'content.index("  - shellprocess@cleanup-target\\n")', 'content.index("  - bootloader\\n")'):
    require(configurator, item, "ordem Calamares")

retention = read("scripts/retain-xfce-rootfs-manifests.sh")
if 'fail "O índice APT anterior não está publicado' not in retention:
    raise SystemExit("ERRO: a publicação não pode descartar o histórico de manifestos quando o APT anterior está indisponível.")

for item in (
    "apt-get",
    "apt-cache",
    "madison brasil-xfce-rootfs",
    "apt-get",
    "apt-cache",
    "APT::Get::AllowUnauthenticated=false",
    'APT_KEYRING="$TEMP_ROOT/brasil-linux-archive-keyring.gpg"',
    'install -m 0644 -- "$KEYRING" "$APT_KEYRING"',
    'runuser -u _apt -- test -r "$APT_KEYRING"',
    'runuser -u _apt -- gpgv --keyring "$APT_KEYRING" "$TEMP_ROOT/previous-InRelease"',
    "Signed-By: $APT_KEYRING",
):
    require(retention, item, "retenção dos manifestos históricos")
if retention.index('apt-get "${APT_OPTIONS[@]}" update') > retention.index('apt-cache "${APT_OPTIONS[@]}" madison'):
    raise SystemExit("ERRO: os manifestos históricos só podem ser obtidos depois da autenticação do índice APT anterior.")

workflow = read(".github/workflows/publish-upstream-kernel-apt.yml")
for item in ("build_xfce_rootfs:", "actions/upload-artifact@", "actions/download-artifact@",
             "scripts/build-xfce-rootfs.sh", "scripts/retain-xfce-rootfs-manifests.sh",
             "sudo bash scripts/retain-xfce-rootfs-manifests.sh", "ref: ${{ github.sha }}",
             '--target "$ROOTFS_SOURCE_COMMIT"', "gh release create", "APT_REPO_SIGNING_PRIVATE_KEY",
             "apt-ftparchive packages pool/main", "gpg", "actions/upload-pages-artifact@",
             "needs: [resolve, build_xfce_rootfs]"):
    require(workflow, item, "workflow APT Xfce")
if workflow.index("build_xfce_rootfs:") > workflow.index("  deploy:"):
    raise SystemExit("ERRO: o deploy Pages não espera a imagem/manifesto Xfce.")

hook = read("build/hooks/9900-verify-brasil-kernel-apt-origin.hook.chroot")
for item in ("apt-cache policy brasil-xfce-rootfs", "xfce-rootfs-apt-policy.txt", "xfce-rootfs-version", "ROOTFS_CANDIDATE"):
    require(hook, item, "hook APT Xfce")

iso = read("scripts/build-base-iso.sh")
for item in ('install -m 0755 "$ROOT/scripts/cleanup-calamares-target.sh"',
             'XFCE_ROOTFS_VERSION_FILE="$BUILD_ROOT/var/lib/brasil-linux/xfce-rootfs-version"',
             'install -D -m 0644 "$XFCE_ROOTFS_VERSION_FILE"',
             'LIVE_ROOT/usr/share/brasil-linux/xfce-rootfs-version'):
    require(iso, item, "integração da ISO")
if "brasil-xfce-empty.squashfs" in iso:
    raise SystemExit("ERRO: a ISO não deve conter SquashFS auxiliar vazio.")

print("Xfce rootfs: build Actions, APT assinado, SHA-256, Calamares pré-construído e limpeza aprovados.")
