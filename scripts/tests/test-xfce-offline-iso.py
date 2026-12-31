#!/usr/bin/env python3
"""Protect the single-image, offline Xfce installation architecture."""
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[2]


def read(name: str) -> str:
    return (ROOT / name).read_text(encoding="utf-8")


def require(text: str, item: str, where: str) -> None:
    if item not in text:
        raise SystemExit(f"ERRO: {where}: {item}")


for obsolete in (
    "scripts/build-xfce-rootfs.sh",
    "scripts/retain-xfce-rootfs-manifests.sh",
    "build/brasil-xfce-rootfs/control",
    "docs/XFCE-PREBUILT-ROOTFS.md",
    "scripts/tests/test-xfce-rootfs-build.py",
):
    if (ROOT / obsolete).exists():
        raise SystemExit(f"ERRO: infraestrutura redundante de rootfs ainda existe: {obsolete}.")

for script in (
    "scripts/prepare-calamares-target.sh",
    "scripts/cleanup-calamares-target.sh",
):
    result = subprocess.run(
        ["bash", "-n", str(ROOT / script)], capture_output=True, text=True
    )
    if result.returncode:
        raise SystemExit(f"ERRO: sintaxe Bash inválida em {script}: {result.stderr}")

prepare = read("scripts/prepare-calamares-target.sh")
for item in (
    'mountpoint -q "$TARGET_ROOT"',
    "/run/live/medium",
    "/lib/live/mount/medium",
    "/run/initramfs/live",
    'SOURCE_IMAGE="$MEDIA_ROOT/live/filesystem.squashfs"',
    'ln -s "$SOURCE_IMAGE" "$TEMP_LINK"',
    'mv -Tf "$TEMP_LINK" "$SELECTED_IMAGE"',
    "Instalação offline",
    "sem download",
):
    require(prepare, item, "seleção do SquashFS único da ISO")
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
        raise SystemExit(
            f"ERRO: Calamares não pode baixar/reconstruir uma segunda imagem: {forbidden}."
        )

cleanup = read("scripts/cleanup-calamares-target.sh")
for item in (
    'case "$SELECTED_TARGET" in',
    "/run/live/medium/live/filesystem.squashfs",
    "/lib/live/mount/medium/live/filesystem.squashfs",
    "/run/initramfs/live/live/filesystem.squashfs",
    'rm -f -- "$SELECTED_IMAGE"',
):
    require(cleanup, item, "remoção segura do link temporário")

unpack = read("build/installer/unpackfs-profiles.conf")
for item in (
    "source: /run/calamares/selected-rootfs.squashfs",
    "sourcefs: squashfs",
    'destination: ""',
    "etc/skel/Desktop/calamares-install-debian.desktop",
    "usr/share/applications/calamares-install-debian.desktop",
):
    require(unpack, item, "extração do mesmo SquashFS no destino")

package_builder = read("scripts/build-brasil-packages.sh")
if "brasil-xfce-rootfs" in package_builder:
    raise SystemExit("ERRO: o construtor regular de pacotes não pode gerar manifesto para rootfs separado.")

workflow = read(".github/workflows/publish-brasil-apt.yml")
for obsolete in (
    "build_xfce_rootfs:",
    "scripts/build-xfce-rootfs.sh",
    "scripts/retain-xfce-rootfs-manifests.sh",
    "brasil-xfce-rootfs",
    "gh release create",
    "brasil-linux-xfce-publish-inputs",
    "actions/upload-artifact@",
    "actions/download-artifact@",
):
    if obsolete in workflow:
        raise SystemExit(
            f"ERRO: publicação APT ainda contém o fluxo redundante de rootfs: {obsolete}."
        )
for item in (
    "Build BRASIL packages and assemble signed APT repository",
    "Upload the signed APT repository to GitHub Pages",
    "actions/upload-pages-artifact@184611a949513b20f61dfa428290541c8711cfdf",
    "path: ${{ runner.temp }}/brasil-apt-site",
    "needs: build",
    "needs.build.result == 'success'",
    "name: Publish BRASIL Linux APT repository",
):
    require(workflow, item, "publicação direta do APT assinado")
for forbidden in (
    "linux-brasil-6.18",
    "brasil-linux-kernel-mok",
    "KERNEL_MOK_SIGNING_PEM",
    "build-upstream-kernel-deb.sh",
    "kernel.org",
):
    if forbidden in workflow:
        raise SystemExit(f"ERRO: publicação APT não pode compilar/assinar kernel próprio: {forbidden}.")
if workflow.index("Upload the signed APT repository to GitHub Pages") > workflow.index("  deploy:"):
    raise SystemExit("ERRO: o artefato Pages deve ser enviado antes do job de deploy.")
if workflow.index("Upload the signed APT repository to GitHub Pages") < workflow.index(
    "echo \"Tamanho do repositório publicado:"
):
    raise SystemExit("ERRO: o APT precisa passar pela validação de tamanho antes do upload.")

iso_workflow = read(".github/workflows/iso-base.yml")
for obsolete in (
    "scripts/build-xfce-rootfs.sh",
    "scripts/retain-xfce-rootfs-manifests.sh",
    "build/brasil-xfce-rootfs/",
):
    if obsolete in iso_workflow:
        raise SystemExit(f"ERRO: roteador da ISO mantém caminho de publicação removido: {obsolete}.")

common = read("build/packages/target-common.list")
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
        raise SystemExit(f"ERRO: suporte/firmware obrigatório ausente: {package}.")
for forbidden in (
    "task-kde-desktop",
    "plasma-workspace",
    "sddm",
    "kdialog",
    "plasma-discover",
):
    if forbidden in common_packages:
        raise SystemExit(f"ERRO: pacote KDE no sistema XFCE único: {forbidden}.")

print("XFCE único: Calamares usa o SquashFS da própria ISO offline; publicação APT não gera nem publica rootfs paralelo.")
