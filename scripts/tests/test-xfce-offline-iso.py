#!/usr/bin/env python3
"""Guard the Mint 27 Xfce single-SquashFS and native-installer architecture."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def read(path: str) -> str:
    return (ROOT / path).read_text(encoding="utf-8")


def require(condition: bool, message: str) -> None:
    if not condition:
        raise SystemExit(f"ERRO: {message}")


# These were Xubuntu/Calamares-specific and must not remain in the active Mint tree.
for obsolete in (
    "build/installer",
    "scripts/prepare-calamares-target.sh",
    "scripts/cleanup-calamares-target.sh",
    "scripts/tests/test-calamares-desktop-profiles.sh",
    "scripts/tests/test-calamares-helper-diversion.sh",
    "scripts/tests/test-calamares-secure-boot.sh",
    "scripts/tests/test-installer-apt-sources.sh",
):
    require(not (ROOT / obsolete).exists(), f"artefato Calamares antigo ainda ativo: {obsolete}")

mint_readme = read("build/mint-27/README.md")
installer_readme = read("build/mint-27/installer/README.md")
inspector = read("build/mint-27/inspect-base-iso.py")
chrome_repo = read("build/mint-27/configure-google-chrome-repo.sh")
builder = read("build/mint-27/build-iso.sh")
workflow = read(".github/workflows/verify-mint-27-base.yml")
package_builder = read("scripts/build-brasil-packages.sh")
release_control = read("build/brasil-release/control")

require("EB4C1BFD4F042F6DDDCCEC917721F63BD38B4796" in chrome_repo, "o repositório Chrome deve validar o fingerprint oficial Google.")
require("signed-by=/etc/apt/keyrings/google-chrome.gpg" in chrome_repo, "o repositório Chrome deve usar keyring dedicado, não apt-key.")
require("-boot_image any replay" in builder, "a remasterização deve preservar o boot híbrido da ISO original.")
require("casper-uuid-generic" in builder and "live-uuid" in builder, "a remasterização deve preservar os UUIDs Casper/Live.")
require("filesystem.manifest" in builder and "filesystem.size" in builder, "a remasterização deve atualizar os manifests do instalador.")
require("brasil-wallpaper-escuro.jpg" in builder and "isolinux/splash.png" in builder, "o boot deve usar o splash BRASIL, não o splash Mint.")
require("filesystem.squashfs" in mint_readme, "a base Mint deve usar o SquashFS único oficial.")
require("live-installer" in installer_readme, "o instalador nativo Mint deve ser documentado.")
require("usr/lib/live-installer/installer.py" in inspector, "a auditoria deve extrair o código real do Live Installer.")
require("filesystem.manifest-remove" in inspector, "a auditoria deve extrair a lista de pacotes removidos pelo instalador.")
require("usr/lib/linuxmint/mintsystem/mint-adjust.py" in inspector, "a auditoria deve preservar a integração mint-adjust.")
require("usr/share/linuxmint/adjustments/" in inspector, "a auditoria deve capturar as regras de sobrescrita executadas pelo mint-adjust.")
require("/.disk/mkisofs" in inspector and "as_mkisofs" in inspector, "a auditoria deve preservar a receita híbrida BIOS/UEFI para remasterização.")
require("/.disk/casper-uuid-generic" in inspector and "/.disk/live-uuid" in inspector, "a auditoria deve capturar os UUIDs fixos usados pelo Casper.")
require("/isolinux/splash.png" in inspector and "/boot/grub/splash.png" in inspector, "a auditoria deve capturar as imagens de boot para branding.")
require("/isolinux/live.cfg" in inspector and "xorriso-report-el-torito.txt" in inspector, "a auditoria deve capturar as configurações reais do boot Mint.")
require('ID_LIKE="linuxmint ubuntu debian"' in read("build/brasil-release/os-release"), "o instalador Mint precisa continuar reconhecendo Ubuntu via ID_LIKE.")
require("etc/casper.conf" in inspector, "a auditoria deve registrar a configuração Casper.")
require("inspect-base-iso.py" in workflow, "o workflow deve inventariar a ISO oficial.")
require("linuxmint-27-xfce-64bit.iso" in workflow, "o workflow deve usar a ISO Mint oficial.")
require("brasil-kernel-migrate" not in package_builder, "o pacote Mint não pode empacotar o migrador de kernel Debian.")
require("brasil-kernel-transition-cleanup.service" not in package_builder, "o pacote Mint não pode instalar o serviço de migração Debian.")
require("linux-generic" not in release_control, "brasil-release não pode impor um metapacote de kernel.")

# The Xubuntu build remains isolated for reference only.
legacy = read("build/ubuntu-26.04/README.md")
require("legado" in legacy.lower() and "não faz parte da cadeia de build" in legacy.lower() and "não executar" in legacy.lower(), "a receita Xubuntu deve permanecer isolada e não executável na cadeia Mint.")

print("Mint 27 Xfce: SquashFS único, Casper e Live Installer nativos; nenhum helper/configuração Calamares na cadeia ativa.")
