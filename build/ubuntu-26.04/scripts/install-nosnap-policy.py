#!/usr/bin/env python3
"""Install the Linux Mint-style APT pin that blocks snapd in a rootfs."""

from __future__ import annotations

import argparse
import os
import sys
import tempfile
from pathlib import Path

POLICY = """# BRASIL-LINUX: block Snap using the Linux Mint APT pinning policy.
# Packages that require snapd must be replaced with native DEB alternatives.
Package: snapd
Pin: release a=*
Pin-Priority: -10
"""
DESTINATION = Path("etc/apt/preferences.d/nosnap.pref")


def install(root: Path) -> Path:
    if not root.is_dir():
        raise FileNotFoundError(f"Raiz do rootfs inexistente: {root}")
    destination = root / DESTINATION
    if destination.is_symlink():
        raise ValueError(f"Recusando substituir link simbólico: {destination}")
    destination.parent.mkdir(parents=True, exist_ok=True)
    data = POLICY.encode("utf-8")
    fd, temporary = tempfile.mkstemp(
        prefix=".nosnap.pref.", dir=destination.parent
    )
    try:
        with os.fdopen(fd, "wb") as stream:
            stream.write(data)
        os.chmod(temporary, 0o644)
        os.replace(temporary, destination)
    finally:
        if os.path.exists(temporary):
            os.unlink(temporary)
    if destination.read_text(encoding="utf-8") != POLICY:
        raise ValueError("A política APT Snap não foi gravada integralmente.")
    return destination


def self_test() -> None:
    import tempfile

    assert "Package: snapd\n" in POLICY
    assert "Pin: release a=*\n" in POLICY
    assert "Pin-Priority: -10\n" in POLICY
    with tempfile.TemporaryDirectory() as temporary:
        root = Path(temporary)
        path = install(root)
        first = path.read_bytes()
        install(root)
        assert path.read_bytes() == first, "Instalação não idempotente."
        assert path.relative_to(root) == DESTINATION
        assert path.stat().st_mode & 0o777 == 0o644
        path.unlink()
        path.symlink_to("/tmp/unsafe")
        try:
            install(root)
        except ValueError:
            pass
        else:
            raise AssertionError("Link simbólico deveria ser rejeitado.")
    print("Política APT no-Snap: pin Mint, idempotência e proteção contra symlink aprovados.")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("rootfs", nargs="?", type=Path)
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()
    if args.self_test:
        self_test()
    if args.rootfs is None:
        return 0 if args.self_test else parser.error("informe a raiz do rootfs")
    try:
        path = install(args.rootfs.resolve())
    except (OSError, UnicodeError, ValueError) as error:
        print(f"Falha ao instalar política APT no-Snap: {error}", file=sys.stderr)
        return 1
    print(f"Política Linux Mint no-Snap instalada em: {path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
