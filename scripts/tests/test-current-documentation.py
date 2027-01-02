#!/usr/bin/env python3
"""Ensure user-facing documentation and APT archive target the sole Mint 27 product."""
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

for marker in ("Instalador Live", "Snap/snapd", "Flatpak", "Google Chrome"):
    if marker not in readme:
        fail(f"README is missing product policy: {marker}")

for marker in ("build/mint-27/", "verify-mint-27-base.yml", "test-mint-rootfs.yml"):
    if marker not in build:
        fail(f"Build guide is missing the active Mint workflow: {marker}")

for marker in ("cinco", "instalação", "flatpak"):
    if marker not in testing.lower():
        fail(f"Testing guide is missing user-confirmed validation detail: {marker}")

for obsolete_path in (
    "docs/archive/T495-TLP-PD-DEBIAN-HISTORY.md",
    "docs/archive/THINKPAD-T495-DEBIAN-13-HISTORY.md",
    "build/ubuntu-26.04",
    "build/ubuntu-26.04/README.md",
    "docs/BUILDING-ISO.md",
    "docs/BASE-COMPARISON.md",
    "docs/INSTALLER-PROTOTYPE.md",
    "docs/BLUEZ-OBEX.md",
    "docs/KDE-CPU-PERFORMANCE-CONTROLS.md",
    "docs/XFCE-OFFLINE-INSTALL.md",
    "docs/T495-TLP-PD-TEST-PLAN.md",
    "scripts/configure-ptbr-defaults.sh",
    "scripts/tests/test-ptbr-localization.sh",
    "scripts/tests/test-video-acceleration-manifest.sh",
    "scripts/tests/test-firmware-manifest.sh",
    "scripts/tests/test-fwupd-package.sh",
    "docs/decisions/0001-base-system.md",
    "docs/decisions/0001-ubuntu-26.04-lts-base.md",
    "docs/decisions/0003-provisional-base-and-architecture.md",
    "docs/decisions/UBUNTU-26.04-SQUASHFS-LAYERING.md",
):
    if (ROOT / obsolete_path).exists():
        fail(f"Obsolete base documentation remains: {obsolete_path}")

for marker in ("Calamares", "Debian Trixie", "trixie-security", "live-build"):
    if marker in architecture:
        fail(f"Architecture still describes an obsolete base/tool: {marker}")


# Active product documentation must not retain implementation instructions from
# the removed Debian/Calamares/KDE product line. The obsolete Debian product
# archives are removed rather than maintained as a second distribution track.
active_product_docs = (
    "docs/BRANDING.md",
    "docs/DESKTOP-ENVIRONMENTS.md",
    "docs/FLATPAK-FLATHUB.md",
    "docs/HARDWARE-OPTIMIZATION.md",
    "docs/LOCALIZATION-PT-BR.md",
    "docs/MR9A-PRO.md",
    "docs/NVIDIA-GRAPHICS-DRIVERS.md",
    "docs/OPTIMIZATION.md",
    "docs/POWER-MANAGEMENT.md",
    "docs/STABILITY-POLICY.md",
    "docs/THINKPAD-T495-COMPATIBILITY.md",
    "docs/TROUBLESHOOTING.md",
    "docs/VIDEO-ACCELERATION.md",
    "docs/WINDOWS-COMPATIBILITY.md",
    "docs/XFCE-CLASSIC-DESKTOP.md",
)
for relative in active_product_docs:
    content = (ROOT / relative).read_text(encoding="utf-8")
    for marker in ("Debian Trixie", "trixie-security", "live-build", "Calamares", "KDE Discover"):
        if marker in content:
            fail(f"Active product guide {relative} still contains obsolete base guidance: {marker}")

apt_builder = (ROOT / "scripts/build-apt-repository.sh").read_text(encoding="utf-8")
for marker in ('dists/resolute', 'Suite "resolute";', 'Codename "resolute";'):
    if marker not in apt_builder:
        fail(f"APT archive builder is missing Mint/Ubuntu suite metadata: {marker}")
if "trixie" in apt_builder.lower():
    fail("APT archive builder still targets the obsolete Debian suite.")

# The repository must publish exactly the packages actually built by the Mint
# package recipe; removed Debian/KDE-only packages must not reappear.
package_builder = (ROOT / "scripts/build-brasil-packages.sh").read_text(encoding="utf-8")
expected_repo_packages = (
    "brasil-release",
    "brasil-wallpaper",
    "brasil-xfce-branding",
    "brasil-t495-power",
    "brasil-linux-archive-keyring",
    "brasil-security-updates",
)
for package in expected_repo_packages:
    if f"build_package \"$" not in package_builder or package not in package_builder:
        fail(f"Package builder does not produce repository package: {package}")
expected_line = next((line for line in apt_builder.splitlines() if line.startswith("EXPECTED_PACKAGES=")), "")
for package in expected_repo_packages:
    if package not in expected_line:
        fail(f"APT repository package allowlist is missing: {package}")
for obsolete_package in ("brasil-t495-power-kde", "brasil-bluez-obex-policy"):
    if obsolete_package in expected_line:
        fail(f"APT repository still expects removed legacy package: {obsolete_package}")
if len(expected_line.split("(")[-1].split(")")[0].split()) != len(expected_repo_packages):
    fail("APT repository package allowlist count does not match package builder.")

print("Documentation and APT archive consistently target Linux Mint 27 Xfce / Ubuntu 26.04 LTS.")
