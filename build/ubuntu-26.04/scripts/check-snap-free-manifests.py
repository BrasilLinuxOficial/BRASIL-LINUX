#!/usr/bin/env python3
"""Enforce BRASIL-LINUX's no-Snap package policy on APT manifests."""

from __future__ import annotations

import argparse
import sys
from pathlib import Path

FORBIDDEN = {
    "snap",
    "snapd",
    "snap-confine",
    "snapd-xdg-open",
    "snapd-desktop-integration",
    "snap-store",
    "gnome-software-plugin-snap",
    "ubuntu-desktop-bootstrap",
    "gir1.2-snapd-2",
    "libsnapd-glib1",
    # Ubuntu Resolute transitional DEBs install these applications as Snaps.
    "firefox",
    "thunderbird",
}


def packages_from(paths: list[Path]) -> set[str]:
    packages: set[str] = set()
    for path in paths:
        for raw in path.read_text(encoding="utf-8").splitlines():
            line = raw.split("#", 1)[0].strip()
            if line:
                packages.add(line.split()[0])
    return packages


def is_forbidden(package: str) -> bool:
    return package in FORBIDDEN or "snapd" in package.lower()


def violations(packages: set[str]) -> set[str]:
    return {package for package in packages if is_forbidden(package)}


def self_test() -> None:
    cases = [
        ({"xfce4", "flatpak"}, set()),
        ({"snapd"}, {"snapd"}),
        ({"firefox", "thunderbird"}, {"firefox", "thunderbird"}),
        ({"snap-store", "ubuntu-desktop-bootstrap"}, {"snap-store", "ubuntu-desktop-bootstrap"}),
        ({"gnome-software-plugin-snap"}, {"gnome-software-plugin-snap"}),
        ({"gir1.2-snapd-2", "libsnapd-glib1"}, {"gir1.2-snapd-2", "libsnapd-glib1"}),
    ]
    for packages, expected in cases:
        actual = violations(packages)
        if actual != expected:
            raise AssertionError(f"{packages}: esperado {expected}, recebido {actual}")
    print(f"Política Snap-free: {len(cases)} testes aprovados.")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("manifests", nargs="*", type=Path)
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()

    if args.self_test:
        self_test()
    if not args.manifests:
        return 0 if args.self_test else parser.error("informe ao menos um manifesto")

    try:
        found = violations(packages_from(args.manifests))
    except (OSError, UnicodeError) as error:
        print(f"Falha ao ler manifesto: {error}", file=sys.stderr)
        return 2

    if found:
        print("BLOQUEADO: pacotes Snap ou DEBs transitórios proibidos: " +
              ", ".join(sorted(found)), file=sys.stderr)
        return 1

    print(f"Manifestos aprovados pela política Snap-free: {len(args.manifests)}.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
