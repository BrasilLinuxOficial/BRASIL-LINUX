#!/usr/bin/env python3
"""Generate original BRASIL Classico Xfwm4 theme assets using only Python stdlib.

Copyright 2026 BRASIL Linux Project
SPDX-License-Identifier: GPL-3.0-or-later
"""
from __future__ import annotations

import argparse
from pathlib import Path
import re


PALETTE = {
    "transparent": ".",
    "border": "A",
    "highlight": "B",
    "blue_top": "C",
    "blue_mid": "D",
    "blue_bottom": "E",
    "inactive_top": "F",
    "inactive_mid": "G",
    "inactive_bottom": "H",
    "white": "I",
    "red_top": "J",
    "red_mid": "K",
    "red_bottom": "L",
    "red_border": "M",
    "dark": "N",
}

COLORS = {
    ".": "None",
    "A": "#0b3d63",
    "B": "#e3f8ff",
    "C": "#a1dcf7",
    "D": "#398fbd",
    "E": "#15527f",
    "F": "#e9f2f8",
    "G": "#acc5d5",
    "H": "#71899b",
    "I": "#ffffff",
    "J": "#ff9a9a",
    "K": "#dc3434",
    "L": "#9d101b",
    "M": "#710b16",
    "N": "#17364d",
}

LIGHT_COLORS = COLORS

DARK_COLORS = {
    ".": "None",
    "A": "#0b2232",
    "B": "#93dafa",
    "C": "#649fc0",
    "D": "#2c6382",
    "E": "#153c56",
    "F": "#697d8a",
    "G": "#475967",
    "H": "#2e3c48",
    "I": "#ffffff",
    "J": "#ffaaaa",
    "K": "#e34f54",
    "L": "#9e1d28",
    "M": "#6d111d",
    "N": "#162b3a",
}


def blend_row(y: int, height: int, active: bool) -> str:
    ratio = y / max(1, height - 1)
    if active:
        return "C" if ratio < 0.18 else "D" if ratio < 0.72 else "E"
    return "F" if ratio < 0.18 else "G" if ratio < 0.72 else "H"


def frame_piece(width: int, height: int, active: bool, shape: str) -> list[str]:
    pixels: list[str] = []
    radius = 4 if shape in {"top-left", "top-right"} else 0
    for y in range(height):
        row = []
        fill = blend_row(y, height, active)
        for x in range(width):
            transparent = False
            if shape == "top-left" and x < radius and y < radius:
                transparent = (radius - x - 1) ** 2 + (radius - y - 1) ** 2 > radius * radius
            elif shape == "top-right" and x >= width - radius and y < radius:
                transparent = (x - (width - radius)) ** 2 + (radius - y - 1) ** 2 > radius * radius
            if transparent:
                row.append(".")
            elif y == 0:
                row.append("B")
            elif (shape != "title" and (x == 0 or x == width - 1)) or y == height - 1:
                row.append("A")
            else:
                row.append(fill)
        pixels.append("".join(row))
    return pixels


def button_pixels(kind: str, state: str, size: int = 24) -> list[str]:
    pixels = [["." for _ in range(size)] for _ in range(size)]
    pressed = state == "pressed"
    if kind == "close":
        fill_top, fill_mid, fill_bottom, border = "J", "K", "L", "M"
    else:
        fill_top, fill_mid, fill_bottom, border = "C", "D", "E", "A"
    if state == "inactive":
        fill_top, fill_mid, fill_bottom, border = "F", "G", "H", "A"
    pad = 2 if kind == "menu" else 1
    for y in range(pad, size - pad):
        for x in range(pad, size - pad):
            corner = min(x - pad, y - pad, size - pad - 1 - x, size - pad - 1 - y)
            if corner < 2 and (x - pad in {0, 1} or y - pad in {0, 1} or x >= size - pad - 2 or y >= size - pad - 2):
                if corner == 0:
                    continue
            if y == pad or x == pad or x == size - pad - 1 or y == size - pad - 1:
                pixels[y][x] = border
            else:
                ratio = (y - pad) / max(1, size - 2 * pad - 1)
                pixels[y][x] = fill_top if ratio < 0.25 else fill_mid if ratio < 0.75 else fill_bottom
    if pressed:
        pixels = [list(reversed(row)) for row in reversed(pixels)]

    def put(x: int, y: int, char: str = "I") -> None:
        if 0 <= x < size and 0 <= y < size:
            pixels[y][x] = char

    center = size // 2
    if kind == "close":
        for offset in range(-4, 5):
            put(center + offset, center + offset)
            put(center + offset, center - offset)
            put(center + offset + 1, center + offset)
            put(center + offset + 1, center - offset)
    elif kind == "hide":
        for x in range(center - 5, center + 5):
            put(x, center + 3)
            put(x, center + 4)
    elif kind == "maximize":
        for x in range(center - 4, center + 5):
            put(x, center - 5)
            put(x, center + 4)
        for y in range(center - 5, center + 5):
            put(center - 4, y)
            put(center + 4, y)
    elif kind == "maximize-toggled":
        for x in range(center - 3, center + 6):
            put(x, center - 5)
            put(x, center + 4)
        for y in range(center - 5, center + 5):
            put(center - 3, y)
            put(center + 5, y)
        for x in range(center - 6, center + 2):
            put(x, center - 2)
        for y in range(center - 2, center + 5):
            put(center - 6, y)
    elif kind == "menu":
        for y in (center - 4, center, center + 4):
            for x in range(center - 5, center + 6):
                put(x, y)
    return ["".join(row) for row in pixels]


def write_xpm(path: Path, pixels: list[str]) -> None:
    if not pixels or not pixels[0]:
        raise ValueError(f"empty XPM raster: {path}")
    width = len(pixels[0])
    height = len(pixels)
    if any(len(row) != width for row in pixels):
        raise ValueError(f"inconsistent XPM row width: {path}")
    used = sorted({char for row in pixels for char in row})
    variable = re.sub(r"[^A-Za-z0-9_]", "_", path.stem)
    lines = ["/* XPM */", f"static char *{variable}[] = {{", f'"{width} {height} {len(used)} 1",']
    for char in used:
        lines.append(f'"{char} c {COLORS[char]}",')
    for index, row in enumerate(pixels):
        suffix = "," if index < len(pixels) - 1 else ""
        lines.append(f'"{row}"{suffix}')
    lines.append("};")
    path.write_text("\n".join(lines) + "\n", encoding="ascii")


def generate(output: Path, variant: str = "light") -> None:
    global COLORS
    COLORS = LIGHT_COLORS if variant == "light" else DARK_COLORS
    output.mkdir(parents=True, exist_ok=True)
    for state, active in (("active", True), ("inactive", False)):
        for shape, width, height in (
            ("top-left", 10, 28),
            ("top-right", 10, 28),
            ("left", 5, 22),
            ("right", 5, 22),
            ("bottom", 18, 5),
            ("bottom-left", 8, 8),
            ("bottom-right", 8, 8),
        ):
            write_xpm(output / f"{shape}-{state}.xpm", frame_piece(width, height, active, shape))
        for index, width in enumerate((28, 10, 10, 10, 10), start=1):
            write_xpm(output / f"title-{index}-{state}.xpm", frame_piece(width, 28, active, "title"))

    for kind in ("close", "hide", "maximize", "maximize-toggled", "menu"):
        states = ("active", "inactive", "pressed")
        if kind == "maximize-toggled":
            states = ("active", "inactive", "pressed")
        for state in states:
            write_xpm(output / f"{kind}-{state}.xpm", button_pixels(kind, state))

    themerc = """# Original BRASIL Classico Xfwm4 theme.
# GPL-3.0-or-later; generated by scripts/generate-brasil-xfwm-theme.py.
active_text_color=#ffffff
inactive_text_color=#e4eef5
title_shadow_active=frame
title_shadow_inactive=false
button_layout=O|HMC
button_offset=3
button_spacing=2
full_width_title=true
maximized_offset=2
show_app_icon=true
title_horizontal_offset=7
title_vertical_offset_active=2
title_vertical_offset_inactive=2
show_frame_shadow=true
show_popup_shadow=true
shadow_delta_height=4
shadow_delta_width=2
shadow_delta_x=1
shadow_delta_y=2
shadow_opacity=48
"""
    (output / "themerc").write_text(themerc, encoding="utf-8")
    (output / "README").write_text(
        "BRASIL Classico Xfwm4 theme. Original XPM frame and button art generated "
        "from the GPL-3.0-or-later source script in the BRASIL Linux repository.\n",
        encoding="utf-8",
    )


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path, help="directory for generated Xfwm4 theme")
    parser.add_argument("--variant", choices=("light", "dark"), default="light")
    args = parser.parse_args()
    try:
        generate(args.output, args.variant)
    except (OSError, ValueError) as exc:
        parser.error(str(exc))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
