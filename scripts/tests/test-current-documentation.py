#!/usr/bin/env python3
"""Ensure user-facing documentation describes the sole Mint 27 product."""
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[2]


def fail(message: str) -> None:
    print(message, file=sys.stderr)
    raise SystemExit(1)


readme = (ROOT / "README.md").read_text(encoding="utf-8")
roadmap = (ROOT / "ROADMAP.md").read_text(encoding="utf-8")
architecture = (ROOT / "docs/ARCHITECTURE.md").read_text(encoding="utf-8")
build = (ROOT / "docs/BUILDING.md").read_text(encoding="utf-8")
testing = (ROOT / "docs/TESTING.md").read_text(encoding="utf-8")
install = (ROOT / "docs/INSTALLATION.md").read_text(encoding="utf-8")

for name, content in (
    ("README", readme),
    ("ROADMAP", roadmap),
    ("architecture", architecture),
    ("build guide", build),
    ("testing guide", testing),
    ("installation guide", install),
):
    for marker in ("Linux Mint 27", "Ubuntu 26.04"):
        if marker not in content:
            fail(f"{name} does not identify the active Mint/Ubuntu base.")

for marker in ("Live Installer", "Snap/snapd", "Flatpak", "Google Chrome"):
    if marker not in readme:
        fail(f"README is missing product policy: {marker}")

for marker in ("build/mint-27/", "verify-mint-27-base.yml", "test-mint-rootfs.yml"):
    if marker not in build:
        fail(f"Build guide is missing the active Mint workflow: {marker}")

for marker in ("cinco", "instalação", "Flatpak"):
    if marker not in testing.lower():
        fail(f"Testing guide is missing user-confirmed validation detail: {marker}")

for obsolete_path in (
    "build/ubuntu-26.04/README.md",
    "docs/BUILDING-ISO.md",
    "docs/BASE-COMPARISON.md",
    "docs/decisions/0001-base-system.md",
    "docs/decisions/0001-ubuntu-26.04-lts-base.md",
    "docs/decisions/0003-provisional-base-and-architecture.md",
):
    if (ROOT / obsolete_path).exists():
        fail(f"Obsolete base documentation remains: {obsolete_path}")

for marker in ("Calamares", "Debian Trixie", "trixie-security", "live-build"):
    if marker in architecture:
        fail(f"Architecture still describes an obsolete base/tool: {marker}")

print("Documentation consistently describes Linux Mint 27 Xfce / Ubuntu 26.04 LTS.")
