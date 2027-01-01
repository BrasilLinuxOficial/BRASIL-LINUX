#!/usr/bin/env python3
"""Read-only structural audit of an Xubuntu Desktop ISO before customization."""
from __future__ import annotations

import argparse
import re
import shutil
import subprocess
import sys
from pathlib import Path


def run_xorriso(iso: Path, *arguments: str) -> str:
    command = ["xorriso", "-indev", str(iso), *arguments]
    result = subprocess.run(command, text=True, stdout=subprocess.PIPE,
                            stderr=subprocess.STDOUT, check=False)
    if result.returncode:
        raise RuntimeError(
            f"xorriso falhou ({result.returncode}) em {' '.join(arguments)}:\n"
            f"{result.stdout[-5000:]}"
        )
    return result.stdout


def extract_paths(output: str) -> set[str]:
    paths: set[str] = set()
    for line in output.splitlines():
        match = re.search(r"'(/[^']*)'\s*$", line)
        if match:
            paths.add(match.group(1))
    return paths


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Inspeciona ISO Xubuntu sem extrair nem alterar a imagem."
    )
    parser.add_argument("iso", type=Path, help="ISO Xubuntu Desktop 26.04 amd64")
    args = parser.parse_args()
    iso = args.iso.expanduser().resolve()

    if not iso.is_file():
        parser.error(f"ISO não encontrada: {iso}")
    if shutil.which("xorriso") is None:
        parser.error("xorriso não encontrado; instale o pacote xorriso.")

    try:
        listing = run_xorriso(iso, "-find", "/casper", "-type", "f", "-exec", "lsdl")
        el_torito = run_xorriso(iso, "-report_el_torito", "plain")
        system_area = run_xorriso(iso, "-report_system_area", "plain")
    except RuntimeError as error:
        print(f"ERRO: {error}", file=sys.stderr)
        return 1

    paths = extract_paths(listing)
    casper_files = sorted(path for path in paths if path.startswith("/casper/"))
    squashfs = [path for path in casper_files if path.endswith(".squashfs")]
    squashfs_names = {Path(path).name for path in squashfs}
    required_layers = {
        "minimal.squashfs",
        "minimal.standard.squashfs",
        "minimal.standard.live.squashfs",
    }
    kernels = [path for path in casper_files if Path(path).name in {"vmlinuz", "vmlinuz.efi"}]
    initrds = [path for path in casper_files if Path(path).name.startswith("initrd")]
    install_sources = "/casper/install-sources.yaml" in paths

    print(f"ISO: {iso}")
    print(f"Arquivos identificados em /casper: {len(casper_files)}")
    print("\nCamadas SquashFS:")
    for path in squashfs:
        print(f"  {path}")
    print("Camadas Xubuntu 26.04 esperadas: " + (
        "completas" if required_layers.issubset(squashfs_names)
        else "incompletas"
    ))
    print("Descritor de fontes de instalação: " + ("presente" if install_sources else "ausente"))
    print("\nKernel:")
    for path in kernels:
        print(f"  {path}")
    print("\nInitrd:")
    for path in initrds:
        print(f"  {path}")

    firmware_entries = {
        match.group(1).upper()
        for match in re.finditer(
            r"El Torito boot img\s*:\s*\d+\s+(BIOS|UEFI)\b",
            el_torito,
            flags=re.IGNORECASE,
        )
    }

    print("\nResumo de boot El Torito:")
    print(el_torito.strip() or "(sem informações)")
    print("Entradas de firmware identificadas: " + (", ".join(sorted(firmware_entries)) or "nenhuma"))
    print("\nResumo da área de sistema (MBR/GPT):")
    print(system_area.strip() or "(sem informações)")

    problems = []
    if not squashfs:
        problems.append("nenhuma camada .squashfs encontrada em /casper")
    for layer in sorted(required_layers - squashfs_names):
        problems.append(f"camada obrigatória ausente: /casper/{layer}")
    if not install_sources:
        problems.append("descritor /casper/install-sources.yaml não encontrado")
    if not kernels:
        problems.append("kernel vmlinuz não identificado em /casper")
    if not initrds:
        problems.append("initrd não identificado em /casper")
    if not el_torito.strip():
        problems.append("xorriso não retornou metadados El Torito")
    for firmware in ("BIOS", "UEFI"):
        if firmware not in firmware_entries:
            problems.append(f"entrada de boot El Torito {firmware} não identificada")

    if problems:
        print("\nPENDÊNCIAS:")
        for problem in problems:
            print(f"  - {problem}")
        return 2

    print("\nPré-inspeção estrutural concluída. Isso NÃO comprova boot UEFI/BIOS.")
    print("A ISO original não foi modificada.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
