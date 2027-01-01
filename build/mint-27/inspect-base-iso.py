#!/usr/bin/env python3
"""Read-only structural inventory for the verified Linux Mint 27 Xfce ISO."""
from __future__ import annotations
import argparse, json, re, subprocess
from pathlib import Path

def run(*args: str) -> str:
    result = subprocess.run(args, check=True, text=True, stdout=subprocess.PIPE,
                            stderr=subprocess.STDOUT)
    return result.stdout

def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("iso", type=Path)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    iso = args.iso.resolve()
    if not iso.is_file() or iso.stat().st_size < 1_000_000_000:
        raise SystemExit("ISO ausente ou tamanho incompatível com a imagem Mint 27.")
    for tool in ("xorriso", "unsquashfs"):
        if subprocess.run(["bash", "-lc", f"command -v {tool} >/dev/null"]).returncode:
            raise SystemExit(f"Ferramenta ausente: {tool}")
    listing = run("xorriso", "-indev", str(iso), "-find", "/", "-type", "f", "-exec", "lsdl")
    paths = sorted(set(re.findall(r"'(/[^']+)'", listing)))
    if not paths:
        raise SystemExit("xorriso não encontrou arquivos na ISO.")
    squashfs = [p for p in paths if p.lower().endswith((".squashfs", ".sfs"))]
    if not squashfs:
        raise SystemExit("Nenhuma imagem SquashFS encontrada na ISO Mint.")
    grub = [p for p in paths if p.lower().endswith("grub.cfg")]
    efi = [p for p in paths if "/efi/" in p.lower() and p.lower().endswith((".efi", ".efi.signed"))]
    bios = [p for p in paths if "isolinux" in p.lower() or "syslinux" in p.lower()]
    casper = [p for p in squashfs if p.lower().startswith("/casper/")]
    if not casper:
        raise SystemExit("SquashFS não está em /casper; estrutura inesperada para a ISO Mint.")
    if not grub or not efi:
        raise SystemExit("Arquivos de boot GRUB/EFI não encontrados; interrompendo auditoria.")
    args.output.mkdir(parents=True, exist_ok=True)
    report = {"iso": iso.name, "size_bytes": iso.stat().st_size, "squashfs": squashfs,
              "casper_squashfs": casper, "grub_configs": grub, "efi_binaries": efi,
              "bios_boot_files": bios, "bios_boot_detected": bool(bios),
              "file_count": len(paths), "files": paths}
    (args.output / "iso-inventory.json").write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n")
    (args.output / "iso-inventory.txt").write_text("\n".join(paths) + "\n")
    metadata = [p for p in paths if p.lower().endswith(("grub.cfg", "isolinux.cfg", "syslinux.cfg",
        "filesystem.manifest", "filesystem.size", "filesystem.manifest-desktop", "mintsystem.conf"))]
    extract_dir = args.output / "metadata"
    extract_dir.mkdir(exist_ok=True)
    for index, path in enumerate(metadata):
        destination = extract_dir / f"{index:03d}-{Path(path).name}"
        subprocess.run(["xorriso", "-osirrox", "on", "-indev", str(iso), "-extract", path,
                        str(destination)], check=True, stdout=subprocess.PIPE,
                       stderr=subprocess.STDOUT, text=True)
    # Extract the first Casper filesystem image to a disposable audit directory.
    # This reads actual rootfs metadata without mounting or modifying the ISO.
    squashfs_dir = args.output / "squashfs"
    squashfs_dir.mkdir(exist_ok=True)
    rootfs_image = squashfs_dir / Path(casper[0]).name
    subprocess.run(["xorriso", "-osirrox", "on", "-indev", str(iso),
                    "-extract", casper[0], str(rootfs_image)],
                   check=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    (args.output / "squashfs-superblock.txt").write_text(
        run("unsquashfs", "-s", str(rootfs_image))
    )
    for internal, output_name in (
        ("etc/os-release", "rootfs-os-release.txt"),
        ("etc/linuxmint/info", "linuxmint-info.txt"),
        ("var/lib/dpkg/status", "dpkg-status.txt"),
    ):
        result = subprocess.run(["unsquashfs", "-cat", str(rootfs_image), internal],
                                check=False, text=True, stdout=subprocess.PIPE,
                                stderr=subprocess.PIPE)
        if result.returncode == 0:
            (args.output / output_name).write_text(result.stdout)
    # Record APT configuration and keyring paths from the actual Mint rootfs.
    internal_listing = run("unsquashfs", "-ll", str(rootfs_image))
    (args.output / "rootfs-file-list.txt").write_text(internal_listing)
    apt_paths = []
    for line in internal_listing.splitlines():
        candidate = line.split()[-1] if line.split() else ""
        if candidate.startswith("squashfs-root/"):
            candidate = candidate[len("squashfs-root/"):]
        if (candidate.startswith("etc/apt/sources.list") or
                candidate.startswith("etc/apt/sources.list.d/") or
                candidate.startswith("etc/apt/apt.conf.d/") or
                candidate.startswith("etc/apt/keyrings/") or
                candidate.startswith("usr/share/keyrings/") or
                candidate.startswith("etc/apt/trusted.gpg.d/")):
            if candidate.endswith("/") or candidate in apt_paths:
                continue
            apt_paths.append(candidate)
    apt_dir = args.output / "apt"
    apt_dir.mkdir(exist_ok=True)
    (apt_dir / "paths.txt").write_text("\n".join(sorted(apt_paths)) + "\n")
    for index, internal in enumerate(sorted(apt_paths)):
        if internal.endswith((".list", ".sources", ".conf")):
            result = subprocess.run(["unsquashfs", "-cat", str(rootfs_image), internal],
                                    check=False, text=True, stdout=subprocess.PIPE,
                                    stderr=subprocess.PIPE)
            if result.returncode == 0:
                (apt_dir / f"{index:03d}-{Path(internal).name}").write_text(result.stdout)

    # Produce a concise package inventory focused on Mint installer, desktop,
    # kernel, boot and repository integration; retain full dpkg status as evidence.
    status_file = args.output / "dpkg-status.txt"
    if status_file.is_file():
        paragraphs = status_file.read_text(errors="replace").split("\n\n")
        selected = []
        for paragraph in paragraphs:
            package = re.search(r"(?m)^Package: (.+)$", paragraph)
            if package and re.search(
                r"(mint|live-installer|ubiquity|calamares|casper|grub|linux-image|linux-generic|"
                r"xfce|lightdm|apt|unattended-upgrades|flatpak|snapd)",
                package.group(1), re.IGNORECASE
            ):
                selected.append(paragraph)
        (args.output / "package-inventory-focus.txt").write_text("\n\n".join(selected) + "\n")

    os_release = args.output / "rootfs-os-release.txt"
    if not os_release.is_file() or "ID=linuxmint" not in os_release.read_text():
        raise SystemExit("O rootfs extraído não declara ID=linuxmint; base inesperada.")

    # The SquashFS copy is temporary and must not inflate the uploaded audit artifact.
    rootfs_image.unlink(missing_ok=True)

    print(f"ISO: {iso.name} ({iso.stat().st_size} bytes)")
    print(f"Arquivos: {len(paths)}; SquashFS: {len(squashfs)}; EFI: {len(efi)}")
    print(f"BIOS legacy detectado: {'sim' if bios else 'não confirmado'}")
    print(f"Metadados extraídos: {len(metadata)}")
    print(f"Relatório: {args.output / 'iso-inventory.json'}")
    return 0

if __name__ == "__main__":
    raise SystemExit(main())
