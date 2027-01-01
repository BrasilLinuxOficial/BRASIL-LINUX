#!/usr/bin/env python3
"""Enable Ubuntu's multiverse component in an existing APT root.

Run once in the live filesystem and again against the Calamares target root.
Only Ubuntu archive entries are changed; third-party sources are left alone.
"""
from __future__ import annotations

import re
import sys
from pathlib import Path
from urllib.parse import urlparse

UBUNTU_HOSTS = {
    "archive.ubuntu.com",
    "security.ubuntu.com",
    "ports.ubuntu.com",
    "old-releases.ubuntu.com",
    "mirrors.ubuntu.com",
}


def is_ubuntu_uri(value: str) -> bool:
    return any(
        (urlparse(uri).hostname or "").lower() in UBUNTU_HOSTS
        for uri in value.split()
    )


def update_deb822(path: Path) -> bool:
    original = path.read_text()
    paragraphs = re.split(r"(\n\s*\n)", original)
    changed = False
    for index in range(0, len(paragraphs), 2):
        paragraph = paragraphs[index]
        if not paragraph.strip():
            continue
        uri_match = re.search(r"(?im)^URIs:\s*(.+(?:\n[ \t].+)*)", paragraph)
        if not uri_match or not is_ubuntu_uri(" ".join(uri_match.group(1).split())):
            continue
        components = re.search(r"(?im)^Components:\s*(.*)$", paragraph)
        if components:
            values = components.group(1).split()
            if "multiverse" not in values:
                replacement = "Components: " + " ".join(values + ["multiverse"])
                paragraph = paragraph[:components.start()] + replacement + paragraph[components.end():]
                paragraphs[index] = paragraph
                changed = True
        else:
            paragraphs[index] = paragraph.rstrip() + "\nComponents: main restricted universe multiverse"
            changed = True
    if changed:
        path.write_text("".join(paragraphs))
    return changed


def update_legacy_list(path: Path) -> bool:
    original = path.read_text()
    output = []
    changed = False
    pattern = re.compile(r"^(\s*deb(?:-src)?\s+(?:\[[^]]*\]\s+)?)(\S+)(\s+)(\S+)(\s+)(.*)$")
    for line in original.splitlines(keepends=True):
        ending = "\n" if line.endswith("\n") else ""
        body = line[:-1] if ending else line
        match = pattern.match(body)
        if not match or not is_ubuntu_uri(match.group(2)):
            output.append(line)
            continue
        components = match.group(6).split()
        if "multiverse" not in components:
            components.append("multiverse")
            body = "".join(match.group(i) for i in range(1, 6)) + " ".join(components)
            changed = True
        output.append(body + ending)
    if changed:
        path.write_text("".join(output))
    return changed


def main() -> int:
    if len(sys.argv) != 2:
        print(f"Uso: {Path(sys.argv[0]).name} ROOTFS", file=sys.stderr)
        return 2
    root = Path(sys.argv[1]).resolve()
    apt_dir = root / "etc/apt"
    if not apt_dir.is_dir():
        print(f"ERRO: diretório APT não encontrado: {apt_dir}", file=sys.stderr)
        return 1

    changed = []
    for directory, pattern, updater in (
        (apt_dir / "sources.list.d", "*.sources", update_deb822),
        (apt_dir / "sources.list.d", "*.list", update_legacy_list),
        (apt_dir, "sources.list", update_legacy_list),
    ):
        if directory.is_dir():
            for source in sorted(directory.glob(pattern)):
                if source.is_file() and not source.is_symlink() and updater(source):
                    changed.append(str(source.relative_to(root)))

    if changed:
        print("Multiverse habilitado em: " + ", ".join(changed))
    else:
        print("Nenhuma alteração necessária: multiverse já está ativo ou não há fontes Ubuntu reconhecidas.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
