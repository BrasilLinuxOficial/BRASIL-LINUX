#!/usr/bin/env python3
"""Find and validate the BRASIL Linux 6.18 row in GRUB OCR output.

Tesseract may insert spaces into version strings (for example,
"6.18. 71-brasil"). Whitespace is removed for matching while row counting
continues to use the original Live system lines. Fail-safe entries are never
selected.
"""

from __future__ import annotations

import re
import sys
from pathlib import Path


LIVE_ROW = re.compile(r"\blive\s+system\b", re.IGNORECASE)
BRASIL_KERNEL = re.compile(r"kernel6\.18\.[0-9]+-brasil", re.IGNORECASE)
FAIL_SAFE = re.compile(r"fail-?safe", re.IGNORECASE)
UTILITIES_ROW = re.compile(r"^\s*utilities\b", re.IGNORECASE)


def find_brasil_kernel_row(text: str) -> int | None:
    row = 0
    for line in text.splitlines():
        if not LIVE_ROW.search(line):
            continue
        row += 1
        normalized = re.sub(r"\s+", "", line).lower()
        if FAIL_SAFE.search(normalized):
            continue
        if BRASIL_KERNEL.search(normalized):
            return row
    return None


def has_boot_menu_entries(text: str) -> bool:
    """Return true only when OCR still contains an actual menu option.

    The GRUB help footer (for example, "enter: boot" or "cmd-line") can
    remain visible after the menu entries disappear while the selected
    kernel starts. It must not be used as evidence that the menu is active.
    """
    return any(
        LIVE_ROW.search(line) or UTILITIES_ROW.search(line)
        for line in text.splitlines()
    )


def main() -> int:
    menu_visibility_mode = len(sys.argv) == 3 and sys.argv[1] == "--menu-visible"
    if not menu_visibility_mode and len(sys.argv) != 2:
        print(
            f"Uso: {Path(sys.argv[0]).name} [--menu-visible] <arquivo-ocr>",
            file=sys.stderr,
        )
        return 2

    ocr_path = Path(sys.argv[2] if menu_visibility_mode else sys.argv[1])
    try:
        ocr_text = ocr_path.read_text(encoding="utf-8", errors="replace")
    except OSError as exc:
        print(f"Não foi possível ler OCR do menu: {exc}", file=sys.stderr)
        return 2

    if menu_visibility_mode:
        return 0 if has_boot_menu_entries(ocr_text) else 1

    row = find_brasil_kernel_row(ocr_text)
    if row is None:
        return 1
    print(row)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
