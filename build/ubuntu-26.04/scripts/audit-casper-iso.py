#!/usr/bin/env python3
"""Audit every distributable Casper SquashFS embedded in a BRASIL-LINUX ISO."""

from __future__ import annotations

import argparse
import importlib.util
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path


HERE = Path(__file__).resolve().parent
SPEC = importlib.util.spec_from_file_location(
    "audit_casper_layers", HERE / "audit-casper-layers.py"
)
if SPEC is None or SPEC.loader is None:
    raise ImportError("não foi possível carregar audit-casper-layers.py")
MODULE = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(MODULE)


def run_xorriso(iso: Path, *arguments: str) -> str:
    result = subprocess.run(
        ["xorriso", "-indev", str(iso), *arguments],
        text=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        check=False,
    )
    if result.returncode:
        raise RuntimeError(
            f"xorriso falhou ({result.returncode}): {result.stdout[-4000:]}"
        )
    return result.stdout


def casper_squashfs_paths(output: str) -> list[str]:
    paths = set()
    for line in output.splitlines():
        match = re.search(r"'(/casper/[^']+\.squashfs)'\\s*$", line)
        if match:
            paths.add(match.group(1))
    return sorted(paths)


def audit_iso(iso: Path) -> int:
    if not iso.is_file() or iso.is_symlink() or iso.stat().st_size == 0:
        raise ValueError(f"ISO ausente, vazia ou não regular: {iso}")
    if shutil.which("xorriso") is None:
        raise RuntimeError("xorriso não encontrado")
    if shutil.which("unsquashfs") is None:
        raise RuntimeError("unsquashfs não encontrado")

    listing = run_xorriso(
        iso, "-find", "/casper", "-type", "f", "-exec", "lsdl"
    )
    paths = casper_squashfs_paths(listing)
    if not paths:
        raise ValueError("nenhuma imagem SquashFS encontrada em /casper")

    failures = []
    with tempfile.TemporaryDirectory(prefix="brasil-casper-iso-audit-") as temporary:
        root = Path(temporary)
        layers = []
        for index, path in enumerate(paths):
            destination = root / f"layer-{index:02d}-{Path(path).name}"
            extracted = subprocess.run(
                [
                    "xorriso", "-osirrox", "on", "-indev", str(iso),
                    "-extract", path, str(destination),
                ],
                text=True,
                stdout=subprocess.PIPE,
                stderr=subprocess.STDOUT,
                check=False,
            )
            if extracted.returncode or not destination.is_file():
                failures.append(
                    f"{path}: extração falhou ({extracted.returncode}): "
                    f"{extracted.stdout[-3000:]}"
                )
                continue
            layers.append((Path(path).name, destination))

        work = root / "expanded"
        work.mkdir()
        for name, image in layers:
            findings = MODULE.inspect_layer(name, image, work)
            if findings:
                failures.extend(findings)
            else:
                print(f"{name}: aprovada na auditoria Snap-free.")

    if failures:
        print("BLOQUEADO: auditoria Snap-free da ISO falhou:", file=sys.stderr)
        print("\\n".join(f"- {item}" for item in failures), file=sys.stderr)
        return 1
    print(f"ISO aprovada: {len(paths)} camada(s) Casper extraída(s) e auditada(s).")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("iso", type=Path)
    args = parser.parse_args()
    try:
        return audit_iso(args.iso.expanduser().resolve())
    except (OSError, RuntimeError, ValueError) as error:
        print(f"ERRO: {error}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    raise SystemExit(main())
