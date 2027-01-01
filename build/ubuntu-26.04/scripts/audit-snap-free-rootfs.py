#!/usr/bin/env python3
"""Audit a prepared Ubuntu rootfs/build tree for Snap packages and integration."""

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

FORBIDDEN_PACKAGES = {
    "snapd", "snap-confine", "snapd-xdg-open",
    "snapd-desktop-integration", "snap-store",
    "gnome-software-plugin-snap", "ubuntu-desktop-bootstrap",
    "firefox", "thunderbird",
}
FORBIDDEN_TEXT = re.compile(
    r"snapd(?:\.seeded\.service|\.service|\.socket)?|"
    r"snap-store|snapd-desktop-integration|"
    r"ubuntu-desktop-bootstrap|gnome-software-plugin-snap",
    re.IGNORECASE,
)
SNAP_PATHS = (
    "var/lib/snapd",
    "var/snap",
    "snap",
    "usr/lib/snapd",
    "etc/systemd/system/snapd.seeded.service",
)


def dpkg_packages(status_file: Path) -> set[str]:
    if not status_file.is_file():
        return set()
    packages: set[str] = set()
    for paragraph in status_file.read_text(encoding="utf-8", errors="replace").split("\n\n"):
        fields = dict(
            line.split(": ", 1)
            for line in paragraph.splitlines()
            if ": " in line and not line.startswith((" ", "\t"))
        )
        if fields.get("Status", "").endswith(" installed"):
            name = fields.get("Package", "")
            if name:
                packages.add(name)
    return packages


def audit(root: Path) -> list[str]:
    findings: list[str] = []
    status = root / "var/lib/dpkg/status"
    installed = dpkg_packages(status)
    for package in sorted(installed & FORBIDDEN_PACKAGES):
        findings.append(f"pacote instalado: {package}")

    for relative in SNAP_PATHS:
        path = root / relative
        if path.exists() or path.is_symlink():
            findings.append(f"caminho Snap presente: /{relative}")

    # Scan text configuration, service units, hooks and generated snap lists.
    for path in root.rglob("*"):
        if not path.is_file() or path.is_symlink():
            continue
        if path.suffix in {".png", ".jpg", ".jpeg", ".svg", ".so", ".a", ".deb", ".gz", ".xz", ".zst", ".squashfs"}:
            continue
        try:
            if path.stat().st_size > 2_000_000:
                continue
            text = path.read_text(encoding="utf-8")
        except (OSError, UnicodeError):
            continue
        if path.name.endswith(".snaplist") and text.strip():
            findings.append(f"lista de Snaps gerada não vazia: {path.relative_to(root)}")
        for number, line in enumerate(text.splitlines(), 1):
            if FORBIDDEN_TEXT.search(line):
                findings.append(f"referência Snap: {path.relative_to(root)}:{number}: {line.strip()[:180]}")
    return sorted(set(findings))


def self_test() -> None:
    import tempfile

    with tempfile.TemporaryDirectory() as temporary:
        root = Path(temporary)
        (root / "var/lib/dpkg").mkdir(parents=True)
        (root / "var/lib/dpkg/status").write_text(
            "Package: xfce4\nStatus: install ok installed\n\n"
            "Package: snapd\nStatus: install ok installed\n\n"
        )
        assert any("pacote instalado: snapd" in item for item in audit(root))
        (root / "var/lib/dpkg/status").write_text(
            "Package: xfce4\nStatus: install ok installed\n\n"
        )
        (root / "etc/systemd/system").mkdir(parents=True)
        (root / "etc/systemd/system/example.service").write_text(
            "Wants=snapd.seeded.service\n"
        )
        assert any("snapd.seeded.service" in item for item in audit(root))
        (root / "etc/systemd/system/example.service").unlink()
        (root / "var/lib/snapd").mkdir()
        assert any("caminho Snap presente" in item for item in audit(root))
        (root / "var/lib/snapd").rmdir()
        (root / "var/lib/dpkg/status").write_text(
            "Package: xfce4\nStatus: install ok installed\n\n"
        )
        assert audit(root) == []
    print("Auditoria de rootfs Snap-free: 4 cenários aprovados.")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("root", nargs="?", type=Path)
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()
    if args.self_test:
        self_test()
    if args.root is None:
        return 0 if args.self_test else parser.error("informe a raiz do rootfs")
    if not args.root.is_dir():
        print(f"Raiz de rootfs inexistente: {args.root}", file=sys.stderr)
        return 2
    findings = audit(args.root)
    if findings:
        print("BLOQUEADO: a árvore contém componentes/referências Snap:", file=sys.stderr)
        print("\n".join(f"- {item}" for item in findings), file=sys.stderr)
        return 1
    print(f"Rootfs aprovado na auditoria Snap-free: {args.root}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
