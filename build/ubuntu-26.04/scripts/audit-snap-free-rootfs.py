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
    "firefox", "thunderbird", "gir1.2-snapd-2", "libsnapd-glib-2-1",
}
FORBIDDEN_TEXT = re.compile(
    r"snapd(?=$|[./\\s])|"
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
CONFIG_ROOTS = (
    "etc",
    "lib/systemd",
    "usr/lib/systemd",
    "usr/lib/snapd",
    "usr/share/applications",
)
IGNORED_SUFFIXES = {
    ".png", ".jpg", ".jpeg", ".svg", ".so", ".a", ".deb",
    ".gz", ".xz", ".zst", ".squashfs",
}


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


def relevant_text_files(root: Path):
    """Yield only runtime configuration and generated build lists, not docs."""
    seen: set[Path] = set()
    for relative in CONFIG_ROOTS:
        directory = root / relative
        if not directory.exists():
            continue
        for path in directory.rglob("*"):
            if path.is_file() and not path.is_symlink() and path not in seen:
                seen.add(path)
                yield path
    # live-build generated lists may be placed in several temporary locations.
    for path in root.rglob("*"):
        if not path.is_file() or path.is_symlink() or path in seen:
            continue
        if ".snaplist" in path.name or ".removal-list" in path.name or ".list.chroot" in path.name:
            yield path


def audit(root: Path) -> list[str]:
    findings: list[str] = []
    installed = dpkg_packages(root / "var/lib/dpkg/status")
    for package in sorted(installed):
        if package in FORBIDDEN_PACKAGES:
            findings.append(f"pacote instalado: {package}")

    for relative in SNAP_PATHS:
        path = root / relative
        if path.exists() or path.is_symlink():
            findings.append(f"caminho Snap presente: /{relative}")

    for path in relevant_text_files(root):
        try:
            if path.stat().st_size > 2_000_000:
                continue
            text = path.read_text(encoding="utf-8")
        except (OSError, UnicodeError):
            continue
        relative = path.relative_to(root)
        if ".snaplist" in path.name and text.strip():
            findings.append(f"lista de Snaps gerada não vazia: {relative}")
        for number, line in enumerate(text.splitlines(), 1):
            # The canonical APT pin is required to block snapd. It is policy,
            # not runtime integration, and must remain in the image.
            if (
                relative == Path("etc/apt/preferences.d/nosnap.pref")
                and line.strip() == "Package: snapd"
            ):
                continue
            if FORBIDDEN_TEXT.search(line):
                findings.append(
                    f"referência Snap: {relative}:{number}: {line.strip()[:180]}"
                )
    return sorted(set(findings))


def self_test() -> None:
    import tempfile

    with tempfile.TemporaryDirectory() as temporary:
        root = Path(temporary)
        status = root / "var/lib/dpkg/status"
        status.parent.mkdir(parents=True)
        status.write_text(
            "Package: xfce4\nStatus: install ok installed\n\n"
            "Package: snapd\nStatus: install ok installed\n\n"            "Package: gir1.2-snapd-2\nStatus: install ok installed\n\n"

        )
        findings = audit(root)
        assert any("pacote instalado: snapd" in item for item in findings)
        assert any("pacote instalado: gir1.2-snapd-2" in item for item in findings)

        status.write_text("Package: xfce4\nStatus: install ok installed\n\n")
        service = root / "usr/lib/systemd/system/example.service"
        service.parent.mkdir(parents=True)
        service.write_text("Wants=snapd.seeded.service\n")
        assert any("snapd.seeded.service" in item for item in audit(root))
        service.unlink()

        generated = root / "var/lib/live-build/custom.snaplist.chroot_amd64"
        generated.parent.mkdir(parents=True)
        generated.write_text("fixture-snap\n")
        assert any("lista de Snaps gerada não vazia" in item for item in audit(root))
        generated.unlink()

        # Historical mentions in documentation must not fail a runtime audit.
        documentation = root / "usr/share/doc/example/README"
        documentation.parent.mkdir(parents=True)
        documentation.write_text("This package once integrated snapd.seeded.service.\n")
        assert audit(root) == []

        (root / "var/lib/snapd").mkdir()
        assert any("caminho Snap presente" in item for item in audit(root))
    print("Auditoria de rootfs Snap-free: 5 cenários aprovados.")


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
