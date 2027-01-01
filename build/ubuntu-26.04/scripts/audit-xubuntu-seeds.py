#!/usr/bin/env python3
"""Audit Xubuntu seed files for Snap declarations without modifying upstream seeds."""

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

SNAP_ENTRY = re.compile(r"^\s*\*\s+snap:([^\s#]+)", re.IGNORECASE)
DEFAULT_SEEDS = ("desktop-minimal", "desktop", "live")


def find_snap_entries(seed_dir: Path) -> list[tuple[Path, int, str]]:
    entries: list[tuple[Path, int, str]] = []
    for seed_name in DEFAULT_SEEDS:
        seed = seed_dir / seed_name
        if not seed.is_file():
            raise FileNotFoundError(f"Seed obrigatório ausente: {seed}")
        for number, line in enumerate(seed.read_text(encoding="utf-8").splitlines(), 1):
            match = SNAP_ENTRY.match(line)
            if match:
                entries.append((seed, number, match.group(1)))
    return entries


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("seed_dir", type=Path)
    parser.add_argument(
        "--require-snap-free",
        action="store_true",
        help="retorna erro se qualquer seed declarar um snap",
    )
    args = parser.parse_args()

    try:
        entries = find_snap_entries(args.seed_dir)
    except (OSError, UnicodeError) as error:
        print(f"Erro ao ler Seeds: {error}", file=sys.stderr)
        return 2

    if entries:
        print(f"Encontradas {len(entries)} declarações Snap nas Seeds Xubuntu:")
        for path, number, snap in entries:
            print(f"{path.name}:{number}: {snap}")
        if args.require_snap_free:
            print("BLOQUEADO: a composição upstream não é Snap-free.", file=sys.stderr)
            return 1
        print("Auditoria informativa: esta composição NÃO está aprovada para build.")
        return 0

    print("Seeds desktop-minimal/desktop/live sem declarações Snap.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
