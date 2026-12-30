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
    "D": "#78b5d2",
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
    "P": "#2b7298",
    "Q": "#205977",
    "R": "#153f57",
    "S": "#d1efff",
    "T": "#86c9ea",
    "U": "#3d8db7",
    "V": "#a4d9f3",
    "W": "#ffc4c4",
    "X": "#c84e58",
    "Y": "#c32c38",
    "Z": "#7a1520",
    "a": "#b9232d",
    "b": "#8f1822",
    "c": "#65101a",
    "d": "#460b13",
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
    "K": "#c53b45",
    "L": "#9e1d28",
    "M": "#6d111d",
    "N": "#162b3a",
    "P": "#1e526d",
    "Q": "#173e55",
    "R": "#102d40",
    "S": "#9edaf3",
    "T": "#426b82",
    "U": "#285e7b",
    "V": "#80c3e2",
    "W": "#ffc0c0",
    "X": "#c84e58",
    "Y": "#ae2631",
    "Z": "#711923",
    "a": "#a91f2b",
    "b": "#821722",
    "c": "#5b111a",
    "d": "#3f0b12",
}


def blend_row(y: int, height: int, active: bool) -> str:
    ratio = y / max(1, height - 1)
    if active:
        return "C" if ratio < 0.18 else "D" if ratio < 0.72 else "E"
    return "F" if ratio < 0.18 else "G" if ratio < 0.72 else "H"


def frame_piece(width: int, height: int, active: bool, shape: str) -> list[str]:
    pixels: list[str] = []
    radius = 4
    corners = {"top-left", "top-right", "bottom-left", "bottom-right"}

    def outside_rounded_corner(x: int, y: int) -> bool:
        if shape not in corners:
            return False

        if shape == "top-left":
            corner_x, corner_y = x, y
        elif shape == "top-right":
            corner_x, corner_y = width - 1 - x, y
        elif shape == "bottom-left":
            corner_x, corner_y = x, height - 1 - y
        else:
            corner_x, corner_y = width - 1 - x, height - 1 - y

        if corner_x >= radius or corner_y >= radius:
            return False
        dx = radius - 1 - corner_x
        dy = radius - 1 - corner_y
        return dx * dx + dy * dy > (radius - 1) ** 2

    # Xfwm4 tiles left/right frame strips vertically. A vertical gradient
    # inside a 22px strip restarts at every tile and appears as periodic
    # horizontal dashes. Use a fixed bevel across the 5px width instead, so
    # every repeated row is pixel-identical and the outer edge stays seamless.
    if shape in {"left", "right"}:
        side_palette = ("A", "C", "D", "E", "N") if active else ("A", "F", "G", "H", "N")
        if shape == "right":
            side_palette = tuple(reversed(side_palette))
        if width != len(side_palette):
            raise ValueError(f"unexpected Xfwm4 {shape} strip width: {width}")
        return ["".join(side_palette) for _ in range(height)]

    for y in range(height):
        row = []
        fill = blend_row(y, height, active)
        for x in range(width):
            if outside_rounded_corner(x, y):
                row.append(".")
            elif shape in {"title", "top-left", "top-right"} and y == 0:
                row.append("B")
            elif shape == "left" and x == 0:
                row.append("A")
            elif shape == "right" and x == width - 1:
                row.append("A")
            elif shape == "bottom" and y == height - 1:
                row.append("A")
            elif shape == "top-left" and (x == 0 or y == height - 1):
                row.append("A")
            elif shape == "top-right" and (x == width - 1 or y == height - 1):
                row.append("A")
            elif shape == "bottom-left" and (x == 0 or y == height - 1):
                row.append("A")
            elif shape == "bottom-right" and (x == width - 1 or y == height - 1):
                row.append("A")
            else:
                row.append(fill)
        pixels.append("".join(row))
    return pixels

def button_pixels(
    kind: str,
    state: str,
    size: int | None = None,
    glyph_color: str = "I",
) -> list[str]:
    # The window icon is deliberately smaller: with show_app_icon=true,
    # Xfwm4 composites the application icon into the menu*.xpm allocation.
    if size is None:
        size = 16 if kind == "menu" else 20

    pixels = [["." for _ in range(size)] for _ in range(size)]
    pad = 2 if kind == "menu" else 1
    radius = 3 if kind == "menu" else 4

    if kind == "close":
        palettes = {
            "active": ("J", "K", "L", "M"),
            "inactive": ("F", "G", "H", "A"),
            "prelight": ("W", "X", "Y", "Z"),
            "pressed": ("a", "b", "c", "d"),
        }
    else:
        palettes = {
            "active": ("C", "D", "E", "A"),
            "inactive": ("F", "G", "H", "A"),
            "prelight": ("S", "T", "U", "V"),
            "pressed": ("P", "Q", "R", "A"),
        }

    top, middle, bottom, border = palettes[state]

    def outside_rounded_corner(x: int, y: int) -> bool:
        local_x = x - pad
        local_y = y - pad
        right_x = size - pad - 1 - x
        bottom_y = size - pad - 1 - y
        if local_x < radius and local_y < radius:
            dx, dy = radius - 1 - local_x, radius - 1 - local_y
        elif right_x < radius and local_y < radius:
            dx, dy = radius - 1 - right_x, radius - 1 - local_y
        elif local_x < radius and bottom_y < radius:
            dx, dy = radius - 1 - local_x, radius - 1 - bottom_y
        elif right_x < radius and bottom_y < radius:
            dx, dy = radius - 1 - right_x, radius - 1 - bottom_y
        else:
            return False
        return dx * dx + dy * dy > (radius - 1) ** 2

    for y in range(pad, size - pad):
        ratio = (y - pad) / max(1, size - 2 * pad - 1)
        fill = top if ratio < 0.25 else middle if ratio < 0.75 else bottom
        for x in range(pad, size - pad):
            if outside_rounded_corner(x, y):
                continue
            if x in {pad, size - pad - 1} or y in {pad, size - pad - 1}:
                pixels[y][x] = border
            elif y == pad + 1:
                pixels[y][x] = "B"
            else:
                pixels[y][x] = fill

    def put(x: int, y: int, char: str = glyph_color) -> None:
        if 0 <= x < size and 0 <= y < size:
            pixels[y][x] = char

    center = size // 2
    if kind == "close":
        # A crisp two-pixel X remains legible at standard 96-DPI scaling.
        for offset in range(-4, 5):
            put(center + offset, center + offset)
            put(center + offset + 1, center + offset)
            put(center + offset, center - offset)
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
        # Two offset outlines indicate the restore action, not a second maximize.
        for x in range(center - 2, center + 6):
            put(x, center - 5)
            put(x, center + 2)
        for y in range(center - 5, center + 3):
            put(center + 5, y)
        for x in range(center - 6, center + 2):
            put(x, center - 1)
            put(x, center + 6)
        for y in range(center - 1, center + 7):
            put(center - 6, y)
            put(center + 1, y)
    # menu*.xpm contains only the small rounded background; Xfwm4 draws the
    # real application icon over it when show_app_icon=true. A faux glyph here
    # would overlap the icon and make the titlebar look cluttered.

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
        for state in ("active", "inactive", "prelight", "pressed"):
            if variant == "light":
                glyph_color = "I" if state == "pressed" or (kind == "close" and state != "inactive") else "N"
            else:
                glyph_color = "I"
            write_xpm(
                output / f"{kind}-{state}.xpm",
                button_pixels(kind, state, glyph_color=glyph_color),
            )

    active_text_color = "#17364b" if variant == "light" else "#ffffff"
    inactive_text_color = "#17364b" if variant == "light" else "#e4eef5"
    themerc = f"""# Original BRASIL Classico Xfwm4 theme.
# GPL-3.0-or-later; generated by scripts/generate-brasil-xfwm-theme.py.
active_text_color={active_text_color}
inactive_text_color={inactive_text_color}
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
