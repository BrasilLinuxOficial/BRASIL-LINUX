#!/usr/bin/env python3
"""Compare Calamares-style sequential extraction with Curtin's layered view.

This test uses the actual SquashFS layers extracted from the official Xubuntu
ISO. It requires root, mount(8), rsync, and a kernel with squashfs + overlayfs.
"""
from __future__ import annotations

import argparse
import os
from pathlib import Path
import shutil
import subprocess
import tempfile


def run(command: list[str]) -> None:
    print("+", " ".join(command), flush=True)
    subprocess.run(command, check=True)


def mounted(image: Path, mountpoint: Path) -> None:
    mountpoint.mkdir()
    run(["mount", "-t", "squashfs", "-o", "loop,ro", str(image), str(mountpoint)])


def copy_tree(source: Path, destination: Path, *, calamares: bool) -> None:
    destination.mkdir(parents=True, exist_ok=True)
    if calamares:
        args = [
            "rsync", "-aHAXSr", "--numeric-ids",
            "--filter=-x trusted.overlay.*",
            str(source) + "/", str(destination) + "/",
        ]
    else:
        # Match Curtin's copy_to_target metadata-preserving behavior.
        args = [
            "rsync", "-aXHAS", "--numeric-ids", "--one-file-system",
            str(source) + "/", str(destination) + "/",
        ]
    run(args)


def compare(reference: Path, candidate: Path) -> None:
    result = subprocess.run(
        [
            "rsync", "-aHAXS", "--numeric-ids", "--checksum",
            "--dry-run", "--delete", "--itemize-changes", "--quiet", "--out-format=%i %n%L",
            str(reference) + "/", str(candidate) + "/",
        ],
        check=True,
        text=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
    )
    differences = [line for line in result.stdout.splitlines() if line.strip()]
    if differences:
        print("Diferenças entre a visão fsimage-layered e a extração sequencial:")
        print("\n".join(differences[:300]))
        raise SystemExit(1)
    print("OK: extração sequencial equivalente à visão em camadas nos atributos verificados.")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("base", type=Path, help="minimal.squashfs")
    parser.add_argument("desktop", type=Path, help="minimal.standard.squashfs")
    args = parser.parse_args()

    if os.geteuid() != 0:
        raise SystemExit("Este teste precisa executar como root para montar SquashFS e OverlayFS.")
    for image in (args.base, args.desktop):
        if not image.is_file() or image.stat().st_size == 0:
            raise SystemExit(f"Imagem ausente ou vazia: {image}")
    for binary in ("mount", "umount", "rsync"):
        if shutil.which(binary) is None:
            raise SystemExit(f"Comando obrigatório ausente: {binary}")

    mounts: list[Path] = []
    with tempfile.TemporaryDirectory(prefix="brasil-xubuntu-layer-test-") as tmp:
        root = Path(tmp)
        base_mount = root / "base"
        desktop_mount = root / "desktop"
        merged_mount = root / "merged"
        try:
            mounted(args.base.resolve(), base_mount)
            mounts.append(base_mount)
            mounted(args.desktop.resolve(), desktop_mount)
            mounts.append(desktop_mount)

            # Curtin's LayeredSourceHandler reverses the discovered stack:
            # newest layer first, then its parent/base layers.
            merged_mount.mkdir()
            run([
                "mount", "-t", "overlay", "overlay",
                "-o", f"lowerdir={desktop_mount}:{base_mount}",
                str(merged_mount),
            ])
            mounts.append(merged_mount)

            reference = root / "curtin-visible-tree"
            sequential = root / "calamares-sequential-tree"
            copy_tree(merged_mount, reference, calamares=False)

            # Calamares unpackfs processes entries in order. The base is first
            # and the desktop layer is copied over it second.
            copy_tree(base_mount, sequential, calamares=True)
            copy_tree(desktop_mount, sequential, calamares=True)
            compare(reference, sequential)
        finally:
            for mountpoint in reversed(mounts):
                subprocess.run(["umount", str(mountpoint)], check=False)


if __name__ == "__main__":
    main()
