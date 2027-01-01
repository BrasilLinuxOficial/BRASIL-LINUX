#!/usr/bin/env python3
"""Stage Linux Mint-style APT pinning for build-time and installed-system use."""

from __future__ import annotations
import argparse, os, sys, tempfile
from pathlib import Path

POLICY = """# BRASIL-LINUX: Linux Mint-style APT pin; block Snap at build and runtime.
# Packages that require snapd must be replaced with native DEB alternatives.
Package: snapd
Pin: release a=*
Pin-Priority: -10
"""
RUNTIME = Path("includes.chroot/etc/apt/preferences.d/nosnap.pref")
BUILD_TIME = Path("archives/brasil-linux-nosnap.pref.chroot")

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
        if os.path.exists(temporary): os.unlink(temporary)

def install(config: Path) -> tuple[Path, Path]:
    if not config.is_dir(): raise FileNotFoundError(f"Diretório config inexistente: {config}")
    runtime, build_time = config / RUNTIME, config / BUILD_TIME
    data = POLICY.encode("utf-8")
    atomic_write(runtime, data)
    atomic_write(build_time, data)
    for path in (runtime, build_time):
        if path.read_bytes() != data: raise ValueError(f"Política APT incompleta: {path}")
    return runtime, build_time

def self_test() -> None:
    import tempfile
    with tempfile.TemporaryDirectory() as temporary:
        config = Path(temporary)
        runtime, build_time = install(config)
        expected = POLICY.encode("utf-8")
        assert runtime.read_bytes() == expected and build_time.read_bytes() == expected
        install(config)
        assert runtime.read_bytes() == build_time.read_bytes()
        runtime.unlink(); runtime.symlink_to("/tmp/unsafe")
        try: install(config)
        except ValueError: pass
        else: raise AssertionError("Link simbólico deveria ser rejeitado.")
    print("Política APT Mint: build, runtime, idempotência e proteção symlink aprovados.")

def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("config", nargs="?", type=Path)
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()
    if args.self_test: self_test()
    if args.config is None: return 0 if args.self_test else parser.error("informe o diretório config")
    try:
        runtime, build_time = install(args.config.resolve())
    except (OSError, UnicodeError, ValueError) as error:
        print(f"Falha ao instalar política APT no-Snap: {error}", file=sys.stderr); return 1
    print(f"Política APT build: {build_time}")
    print(f"Política APT live/instalado: {runtime}")
    return 0

if __name__ == "__main__": raise SystemExit(main())
