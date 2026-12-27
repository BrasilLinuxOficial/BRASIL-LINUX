#!/usr/bin/env python3
"""Find the one-based GRUB row for the BRASIL Linux 6.18 live kernel.

Tesseract may insert spaces into version strings (for example,
"6.18. 71-brasil"). Whitespace is removed for matching while row counting
continues to use the original Live system lines. Fail-safe entries are never
selected by this helper.
"""

from __future__ import annotations

import re
import sys
from pathlib import Path


LIVE_ROW = re.compile(r"\blive\s+system\b", re.IGNORECASE)
BRASIL_KERNEL = re.compile(r"kernel6\.18\.[0-9]+-brasil", re.IGNORECASE)
FAIL_SAFE = re.compile(r"fail-?safe", re.IGNORECASE)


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


def main() -> int:
    if len(sys.argv) != 2:
        print(f"Uso: {Path(sys.argv[0]).name} <arquivo-ocr>", file=sys.stderr)
        return 2
    ocr_path = Path(sys.argv[1])
    try:
        ocr_text = ocr_path.read_text(encoding="utf-8", errors="replace")
    except OSError as exc:
        print(f"Não foi possível ler OCR do menu: {exc}", file=sys.stderr)
        return 2
    row = find_brasil_kernel_row(ocr_text)
    if row is None:
        return 1
    print(row)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
