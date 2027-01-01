#!/usr/bin/env python3
"""Extract and audit each distributable Casper SquashFS layer for Snap residue.

This is a post-build gate. It deliberately does not audit the temporary builder:
only the SquashFS files that would ship in the BRASIL-LINUX ISO are inspected.
"""

from __future__ import annotations

import argparse
import importlib.util
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path


# The source filename contains hyphens, so load it by path rather than as a
# normal Python module name. Keep the shared audit implementation in one place.
_audit_path = Path(__file__).with_name("audit-snap-free-rootfs.py")
_spec = importlib.util.spec_from_file_location("audit_snap_free_rootfs", _audit_path)
if _spec is None or _spec.loader is None:
    raise ImportError(f"não foi possível carregar a auditoria compartilhada: {_audit_path}")
_audit_module = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(_audit_module)
audit = _audit_module.audit


def inspect_layer(name: str, image: Path, work: Path) -> list[str]:
    if not image.is_file() or image.is_symlink() or image.stat().st_size == 0:
        return [f"{name}: imagem ausente, vazia ou não regular: {image}"]
    destination = work / name
    destination.mkdir(mode=0o700)
    result = subprocess.run(
        ["unsquashfs", "-no-progress", "-f", "-d", str(destination), str(image)],
        text=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        check=False,
    )
    if result.returncode:
        return [f"{name}: unsquashfs falhou ({result.returncode}): {result.stdout[-3000:]}"]
    return [f"{name}: {finding}" for finding in audit(destination)]


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--layer", action="append", required=True, metavar="NAME=IMAGE",
        help="camada Casper distribuível; repetir para cada SquashFS do ISO",
    )
    args = parser.parse_args()
    if shutil.which("unsquashfs") is None:
        parser.error("unsquashfs não encontrado; instale squashfs-tools")

    layers: list[tuple[str, Path]] = []
    names: set[str] = set()
    for value in args.layer:
        if "=" not in value:
            parser.error(f"camada inválida (esperado NAME=IMAGE): {value}")
        name, raw_path = value.split("=", 1)
        if not name or not raw_path or name in names or Path(name).name != name:
            parser.error(f"nome/caminho de camada inválido ou duplicado: {value}")
        names.add(name)
        layers.append((name, Path(raw_path).expanduser().resolve()))

    findings: list[str] = []
    with tempfile.TemporaryDirectory(prefix="brasil-casper-audit-") as temporary:
        work = Path(temporary)
        for name, image in layers:
            layer_findings = inspect_layer(name, image, work)
            if layer_findings:
                findings.extend(layer_findings)
            else:
                print(f"{name}: camada aprovada na auditoria Snap-free.")

    if findings:
        print("BLOQUEADO: resíduos Snap encontrados nas camadas distribuíveis:", file=sys.stderr)
        print("\n".join(f"- {finding}" for finding in findings), file=sys.stderr)
        return 1
    print(f"Auditoria Snap-free concluída: {len(layers)} camada(s) inspecionada(s).")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
