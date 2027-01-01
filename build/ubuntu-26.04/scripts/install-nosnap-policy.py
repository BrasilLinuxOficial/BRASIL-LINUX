#!/usr/bin/env python3
"""Stage the Linux Mint-style APT Snap block in the final live/installed root."""

from __future__ import annotations
import argparse, os, sys, tempfile
from pathlib import Path

POLICY = """# BRASIL-LINUX: Linux Mint-style APT pin; block Snap at runtime.
Package: snapd
Pin: release a=*
Pin-Priority: -10
"""
RUNTIME = Path("includes.chroot/etc/apt/preferences.d/nosnap.pref")

def atomic_write(destination: Path, data: bytes) -> None:
    if destination.is_symlink():
        raise ValueError(f"Recusando substituir link simbólico: {destination}")
    destination.parent.mkdir(parents=True, exist_ok=True)
    fd, temporary = tempfile.mkstemp(prefix=f".{destination.name}.", dir=destination.parent)
    try:
        with os.fdopen(fd, "wb") as stream:
            stream.write(data)
        os.chmod(temporary, 0o644)
        os.replace(temporary, destination)
    finally:
        if os.path.exists(temporary):
            os.unlink(temporary)

def install(config: Path) -> Path:
    if not config.is_dir():
        raise FileNotFoundError(f"Diretório config inexistente: {config}")
    runtime = config / RUNTIME
    data = POLICY.encode("utf-8")
    atomic_write(runtime, data)
    if runtime.read_bytes() != data:
        raise ValueError(f"Política APT incompleta: {runtime}")
    # Do not create config/archives/*.pref.chroot: livecd-rootfs materialized
    # it as a nested preferences.d/preferences.d path in the previous ISO.
    return runtime

def self_test() -> None:
    import tempfile
    with tempfile.TemporaryDirectory() as temporary:
        config = Path(temporary)
        runtime = install(config)
        expected = POLICY.encode("utf-8")
        assert runtime.read_bytes() == expected
        install(config)
        assert runtime.read_bytes() == expected
        assert not (config / "archives").exists()
        runtime.unlink()
        runtime.symlink_to("/tmp/unsafe")
        try:
            install(config)
        except ValueError:
            pass
        else:
            raise AssertionError("Link simbólico deveria ser rejeitado.")
    print("Política APT Mint: runtime, idempotência, ausência de arquivo aninhado e proteção symlink aprovados.")

def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("config", nargs="?", type=Path)
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()
    if args.self_test:
        self_test()
    if args.config is None:
        return 0 if args.self_test else parser.error("informe o diretório config")
    try:
        runtime = install(args.config.resolve())
    except (OSError, UnicodeError, ValueError) as error:
        print(f"Falha ao instalar política APT no-Snap: {error}", file=sys.stderr)
        return 1
    print(f"Política APT live/instalado: {runtime}")
    return 0

if __name__ == "__main__":
    raise SystemExit(main())
