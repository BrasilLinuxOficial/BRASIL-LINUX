#!/usr/bin/env python3
"""Apply BRASIL-LINUX policy and package manifests to generated Xubuntu layers.

Run after livecd-rootfs auto/config and before auto/build. The official Xubuntu
Seeds remain upstream-owned; this script edits only the disposable build tree.
"""

from __future__ import annotations

import argparse
import sys
from pathlib import Path

FORBIDDEN = {
    "snap", "snapd", "snap-confine", "snapd-xdg-open",
    "snapd-desktop-integration", "snap-store",
    "gnome-software-plugin-snap", "ubuntu-desktop-bootstrap",
    "firefox", "thunderbird",
}
# chrony conflicts with the selected systemd-timesyncd time-daemon provider.
EXCLUDED_CONFLICTS = {"chrony"}

PASSES = {
    "minimal": "livecd-rootfs.list.chroot_minimal",
    "desktop": "livecd-rootfs.list.chroot_minimal.standard",
}
MANIFESTS = {
    "minimal": ("base-live.list.chroot",),
    "desktop": (
        "desktop.list.chroot",
        "installer-calamares.list.chroot",
        "target-common.list",
    ),
}


def read_packages(path: Path) -> list[str]:
    result: list[str] = []
    for raw in path.read_text(encoding="utf-8").splitlines():
        line = raw.split("#", 1)[0].strip()
        if line:
            package = line.split()[0]
            if package.startswith("brasil-"):
                # BRASIL packages are injected only after their signed Ubuntu
                # repository is available; do not silently source them from
                # an unrelated archive.
                continue
            if package not in result:
                result.append(package)
    return result


def package_name(line: str) -> str:
    return line.split("#", 1)[0].strip().split()[0]


def forbidden(package: str) -> bool:
    return package in FORBIDDEN


def prepare(config: Path, manifests: Path) -> dict[str, int]:
    lists = config / "package-lists"
    if not lists.is_dir():
        raise FileNotFoundError(f"Diretório de listas ausente: {lists}")

    # livecd-rootfs emits both .full and per-layer snaplists. The layered
    # builder treats absent snaplists as an empty Snap set.
    removed_snaplists = 0
    for path in lists.glob("*.snaplist*"):
        if path.is_file():
            path.unlink()
            removed_snaplists += 1

    # Remove transitional DEBs and Snap integration packages from any APT
    # list generated from upstream seeds.
    sanitized = 0
    for path in lists.glob("*.list.chroot*"):
        if not path.is_file():
            continue
        kept: list[str] = []
        for raw in path.read_text(encoding="utf-8").splitlines():
            stripped = raw.strip()
            if not stripped or stripped.startswith("#"):
                kept.append(raw)
                continue
            name = package_name(raw)
            if forbidden(name) or name in EXCLUDED_CONFLICTS:
                sanitized += 1
                continue
            kept.append(raw)
        path.write_text("\n".join(kept).rstrip() + "\n", encoding="utf-8")

    injected: dict[str, int] = {}
    for layer, generated_name in PASSES.items():
        destination = lists / generated_name
        if not destination.is_file():
            raise FileNotFoundError(
                f"livecd-rootfs não gerou a lista esperada: {destination}"
            )
        existing = {
            package_name(line)
            for line in destination.read_text(encoding="utf-8").splitlines()
            if line.strip() and not line.lstrip().startswith("#")
        }
        # The desktop SquashFS is layered on top of the minimal SquashFS.
        # Packages already present in the base layer are inherited by the
        # desktop layer and must not be listed/installed a second time.
        if layer == "desktop":
            base_layer = lists / PASSES["minimal"]
            if not base_layer.is_file():
                raise FileNotFoundError(
                    f"Camada base obrigatória ausente: {base_layer}"
                )
            existing.update(
                package_name(line)
                for line in base_layer.read_text(encoding="utf-8").splitlines()
                if line.strip() and not line.lstrip().startswith("#")
            )
        additions: list[str] = []
        for manifest_name in MANIFESTS[layer]:
            manifest = manifests / manifest_name
            for package in read_packages(manifest):
                if forbidden(package):
                    raise ValueError(f"Pacote proibido no manifesto {manifest}: {package}")
                if package not in existing:
                    additions.append(package)
                    existing.add(package)
        with destination.open("a", encoding="utf-8") as stream:
            if additions:
                stream.write("\n# BRASIL-LINUX layer additions\n")
                stream.write("\n".join(additions) + "\n")
        injected[layer] = len(additions)

    # Final invariant over every generated APT list and Snap list.
    violations: list[str] = []
    for path in lists.iterdir():
        if not path.is_file():
            continue
        if ".snaplist" in path.name:
            violations.append(f"lista Snap residual: {path.name}")
        if ".list.chroot" in path.name:
            for number, raw in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
                if raw.strip() and not raw.lstrip().startswith("#"):
                    name = package_name(raw)
                    if forbidden(name) or name in EXCLUDED_CONFLICTS:
                        violations.append(f"{path.name}:{number}: {name}")
    if violations:
        raise ValueError("Composição não Snap-free:\n" + "\n".join(violations))

    return {
        "snaplists_removed": removed_snaplists,
        "apt_entries_removed": sanitized,
        "minimal_packages_added": injected["minimal"],
        "desktop_packages_added": injected["desktop"],
    }


def self_test() -> None:
    import tempfile

    with tempfile.TemporaryDirectory() as temporary:
        root = Path(temporary)
        config = root / "config"
        lists = config / "package-lists"
        manifests = root / "manifests"
        lists.mkdir(parents=True)
        manifests.mkdir()
        (lists / "livecd-rootfs.list.chroot_minimal").write_text(
            "systemd-sysv\nsnapd\ngir1.2-snapd-2\n", encoding="utf-8"
        )
        (lists / "livecd-rootfs.list.chroot_minimal.standard").write_text(
            "xfce4\nfirefox\n", encoding="utf-8"
        )
        (lists / "livecd-rootfs.snaplist.chroot_minimal.full").write_text(
            "fixture\n", encoding="utf-8"
        )
        (manifests / "base-live.list.chroot").write_text(
            "casper\nlinux-generic\nca-certificates\n", encoding="utf-8"
        )
        (manifests / "desktop.list.chroot").write_text(
            "thunar\nflatpak\n", encoding="utf-8"
        )
        (manifests / "installer-calamares.list.chroot").write_text(
            "calamares\n", encoding="utf-8"
        )
        (manifests / "target-common.list").write_text(
            "bluez\nca-certificates\nbrasil-release\n", encoding="utf-8"
        )
        result = prepare(config, manifests)
        assert result == {
            "snaplists_removed": 1,
            "apt_entries_removed": 3,
            "minimal_packages_added": 2,
            "desktop_packages_added": 3,
        }, result
        assert "snapd" not in (lists / PASSES["minimal"]).read_text()
        assert "gir1.2-snapd-2" in (lists / PASSES["minimal"]).read_text()
        assert "chrony" not in (lists / PASSES["minimal"]).read_text()
        assert "firefox" not in (lists / PASSES["desktop"]).read_text()
        desktop_text = (lists / PASSES["desktop"]).read_text()
        assert "brasil-release" not in desktop_text
        assert "ca-certificates" not in desktop_text, "Pacote herdado da camada base foi duplicado."
        assert not list(lists.glob("*.snaplist*"))
    print("Preparação das camadas Xubuntu: teste de integração aprovado.")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--config", type=Path)
    parser.add_argument(
        "--manifests",
        type=Path,
        default=Path(__file__).resolve().parents[1] / "packages",
    )
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()
    if args.self_test:
        self_test()
    if args.config is None:
        return 0 if args.self_test else parser.error("--config é obrigatório")
    try:
        result = prepare(args.config.resolve(), args.manifests.resolve())
    except (OSError, UnicodeError, ValueError) as error:
        print(f"Falha ao preparar camadas Xubuntu: {error}", file=sys.stderr)
        return 1
    for key, value in result.items():
        print(f"{key}={value}")
    print("Camadas preparadas; prossiga com livecd-rootfs auto/build.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
