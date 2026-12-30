#!/usr/bin/env python3
"""Regression tests for generated BRASIL Xfwm4 window decorations."""
from __future__ import annotations

import importlib.util
from pathlib import Path
import re
import tempfile

ROOT = Path(__file__).resolve().parents[2]
GENERATOR = ROOT / "scripts/generate-brasil-xfwm-theme.py"
SPEC = importlib.util.spec_from_file_location("brasil_xfwm_generator", GENERATOR)
if SPEC is None or SPEC.loader is None:
    raise SystemExit("Não foi possível carregar o gerador Xfwm4.")
MODULE = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(MODULE)


def read_xpm(path: Path) -> tuple[int, int, list[str]]:
    source = path.read_text(encoding="ascii")
    quoted = re.findall(r'^"([^"]*)",?$', source, flags=re.MULTILINE)
    if not quoted:
        raise SystemExit(f"XPM sem strings válidas: {path}")
    width, height, color_count, cpp = map(int, quoted[0].split())
    if cpp != 1:
        raise SystemExit(f"XPM deve usar um caractere por pixel: {path}")
    rows = quoted[1 + color_count : 1 + color_count + height]
    if len(rows) != height or any(len(row) != width for row in rows):
        raise SystemExit(f"Dimensões ou linhas XPM inconsistentes: {path}")
    return width, height, rows




def read_xpm_colors(path: Path) -> dict[str, str]:
    source = path.read_text(encoding="ascii")
    quoted = re.findall(r'^"([^"]*)",?
    MODULE.generate(directory, variant)
    check_theme_contrast(variant, directory)
    for shape in ("top-left", "top-right", "bottom-left", "bottom-right"):
        for state in ("active", "inactive"):
            path = directory / f"{shape}-{state}.xpm"
            width, height, rows = read_xpm(path)
            if shape == "top-left" and rows[0][0] != ".":
                raise SystemExit(f"Canto superior esquerdo sem transparência: {path}")
            if shape == "top-right" and rows[0][width - 1] != ".":
                raise SystemExit(f"Canto superior direito sem transparência: {path}")
            if shape == "bottom-left" and rows[height - 1][0] != ".":
                raise SystemExit(f"Canto inferior esquerdo sem transparência: {path}")
            if shape == "bottom-right" and rows[height - 1][width - 1] != ".":
                raise SystemExit(f"Canto inferior direito sem transparência: {path}")

    # Xfwm4 tiles side and bottom strips to fill arbitrary window sizes.
    # Only the physical outside edge may use the border color; borders on the
    # opposite edge or on each tile's first/last row create visible seams.
    for shape, outside_edge in (("left", "left"), ("right", "right"), ("bottom", "bottom")):
        for state in ("active", "inactive"):
            path = directory / f"{shape}-{state}.xpm"
            width, height, rows = read_xpm(path)
            if shape == "left":
                if any(row[-1] == "A" for row in rows):
                    raise SystemExit(f"Emenda interna na borda direita da textura esquerda: {path}")
                if any(pixel == "A" for pixel in rows[-1][1:]):
                    raise SystemExit(f"Emenda horizontal na textura lateral esquerda: {path}")
                if "B" in rows[0]:
                    raise SystemExit(f"Realce superior repetido na textura lateral esquerda: {path}")
            elif shape == "right":
                if any(row[0] == "A" for row in rows):
                    raise SystemExit(f"Emenda interna na borda esquerda da textura direita: {path}")
                if any(pixel == "A" for pixel in rows[-1][:-1]):
                    raise SystemExit(f"Emenda horizontal na textura lateral direita: {path}")
                if "B" in rows[0]:
                    raise SystemExit(f"Realce superior repetido na textura lateral direita: {path}")
            else:
                if any(row[0] == "A" or row[-1] == "A" for row in rows[:-1]):
                    raise SystemExit(f"Emenda vertical na textura inferior: {path}")
                if any(pixel == "A" for row in rows[:-1] for pixel in row):
                    raise SystemExit(f"Borda interna repetida na textura inferior: {path}")
                if "B" in rows[0]:
                    raise SystemExit(f"Realce repetido na textura inferior: {path}")
            if outside_edge == "bottom" and any(pixel != "A" for pixel in rows[-1]):
                raise SystemExit(f"Borda externa inferior descontínua: {path}")
            if outside_edge == "left" and any(row[0] != "A" for row in rows):
                raise SystemExit(f"Borda externa esquerda descontínua: {path}")
            if outside_edge == "right" and any(row[-1] != "A" for row in rows):
                raise SystemExit(f"Borda externa direita descontínua: {path}")
            if shape in {"left", "right"} and len(set(rows)) != 1:
                raise SystemExit(
                    f"Textura lateral reinicia o gradiente e gera emendas horizontais: {path}"
                )
            if shape == "bottom" and any(len(set(row)) != 1 for row in rows):
                raise SystemExit(
                    f"Textura inferior varia horizontalmente e gera emendas verticais: {path}"
                )

    for kind in ("close", "hide", "maximize", "maximize-toggled", "menu"):
        expected_size = 16 if kind == "menu" else 20
        rasters = {}
        for state in ("active", "inactive", "prelight", "pressed"):
            path = directory / f"{kind}-{state}.xpm"
            if not path.is_file():
                raise SystemExit(f"Estado {state} ausente para botão {kind}: {path}")
            width, height, rows = read_xpm(path)
            if (width, height) != (expected_size, expected_size):
                raise SystemExit(f"Dimensão incorreta para {kind}-{state}: {width}x{height}")
            pad = 2 if kind == "menu" else 1
            center = expected_size // 2
            for x, y in (
                (pad, center),
                (expected_size - pad - 1, center),
                (center, pad),
                (center, expected_size - pad - 1),
            ):
                if rows[y][x] == ".":
                    raise SystemExit(f"Borda com falha no meio do botão {kind}-{state}: {path}")
            if rows[pad][pad] != ".":
                raise SystemExit(f"Canto arredondado deveria ser transparente: {path}")
            rasters[state] = rows

        if kind == "menu":
            if any("I" in row for row in rasters["active"]):
                raise SystemExit("O menu Xfwm4 não deve desenhar um falso ícone sobre o ícone real da aplicação.")
            continue

        # Verify that top-to-bottom gradients stay upright for active, hover,
        # and pressed states. The pressed artwork must not be rotated 180°.
        top_y = 3
        bottom_y = expected_size - 4
        top_symbols = {
            "active": ("J" if kind == "close" else "C"),
            "inactive": "F",
            "prelight": ("W" if kind == "close" else "S"),
            "pressed": ("a" if kind == "close" else "P"),
        }
        bottom_symbols = {
            "active": ("L" if kind == "close" else "E"),
            "inactive": "H",
            "prelight": ("Y" if kind == "close" else "U"),
            "pressed": ("c" if kind == "close" else "R"),
        }
        for state in ("active", "inactive", "prelight", "pressed"):
            sample_x = center + 4
            if rasters[state][top_y][sample_x] != top_symbols[state]:
                raise SystemExit(f"Gradiente superior incorreto em {kind}-{state}.")
            if rasters[state][bottom_y][sample_x] != bottom_symbols[state]:
                raise SystemExit(f"Gradiente invertido/inconsistente em {kind}-{state}.")

    menu_width, menu_height, _ = read_xpm(directory / "menu-active.xpm")
    if (menu_width, menu_height) != (16, 16):
        raise SystemExit("A área do ícone do aplicativo no título deve ser 16x16 px.")


with tempfile.TemporaryDirectory(prefix="brasil-xfwm-test-") as temp:
    base = Path(temp)
    check_variant("light", base / "light")
    check_variant("dark", base / "dark")

print("Xfwm4 BRASIL: contraste WCAG AA nos títulos e glifos dos botões claro/escuro, laterais sem emendas, base uniforme, bordas contínuas e cantos arredondados aprovados.")
, source, flags=re.MULTILINE)
    width, height, color_count, cpp = map(int, quoted[0].split())
    if cpp != 1:
        raise SystemExit(f"XPM deve usar um caractere por pixel: {path}")
    colors = {}
    for definition in quoted[1 : 1 + color_count]:
        match = re.fullmatch(r"(.?) c (.+)", definition)
        if match is None:
            raise SystemExit(f"Definição de cor XPM inválida: {path}")
        colors[match.group(1)] = match.group(2)
    return colors


def luminance(color: str) -> float:
    values = [int(color[index : index + 2], 16) / 255 for index in (1, 3, 5)]
    linear = [
        value / 12.92 if value <= 0.04045 else ((value + 0.055) / 1.055) ** 2.4
        for value in values
    ]
    return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]


def contrast_ratio(foreground: str, background: str) -> float:
    first = luminance(foreground)
    second = luminance(background)
    return (max(first, second) + 0.05) / (min(first, second) + 0.05)


def check_theme_contrast(variant: str, directory: Path) -> None:
    themerc = dict(
        line.split("=", 1)
        for line in (directory / "themerc").read_text(encoding="utf-8").splitlines()
        if "=" in line
    )
    for state in ("active", "inactive"):
        width, height, rows = read_xpm(directory / f"title-1-{state}.xpm")
        colors = read_xpm_colors(directory / f"title-1-{state}.xpm")
        center_symbol = rows[height // 2][width // 2]
        background = colors[center_symbol]
        foreground = themerc[f"{state}_text_color"]
        ratio = contrast_ratio(foreground, background)
        if ratio < 4.5:
            raise SystemExit(
                f"Contraste insuficiente no título {variant}/{state}: {ratio:.2f}:1."
            )

    for kind in ("close", "hide", "maximize", "maximize-toggled"):
        for state in ("active", "inactive", "prelight", "pressed"):
            if variant == "light":
                glyph_symbol = (
                    "I"
                    if state == "pressed" or (kind == "close" and state != "inactive")
                    else "N"
                )
            else:
                glyph_symbol = "I"
            if kind == "close":
                background_symbol = {
                    "active": "K",
                    "inactive": "G",
                    "prelight": "X",
                    "pressed": "b",
                }[state]
            else:
                background_symbol = {
                    "active": "D",
                    "inactive": "G",
                    "prelight": "T",
                    "pressed": "Q",
                }[state]
            path = directory / f"{kind}-{state}.xpm"
            colors = read_xpm_colors(path)
            if glyph_symbol not in colors or background_symbol not in colors:
                raise SystemExit(f"Paleta de botão incompleta: {path}")
            ratio = contrast_ratio(colors[glyph_symbol], colors[background_symbol])
            if ratio < 4.5:
                raise SystemExit(
                    f"Contraste insuficiente no botão {variant}/{kind}/{state}: {ratio:.2f}:1."
                )

def check_variant(variant: str, directory: Path) -> None:
    MODULE.generate(directory, variant)
    for shape in ("top-left", "top-right", "bottom-left", "bottom-right"):
        for state in ("active", "inactive"):
            path = directory / f"{shape}-{state}.xpm"
            width, height, rows = read_xpm(path)
            if shape == "top-left" and rows[0][0] != ".":
                raise SystemExit(f"Canto superior esquerdo sem transparência: {path}")
            if shape == "top-right" and rows[0][width - 1] != ".":
                raise SystemExit(f"Canto superior direito sem transparência: {path}")
            if shape == "bottom-left" and rows[height - 1][0] != ".":
                raise SystemExit(f"Canto inferior esquerdo sem transparência: {path}")
            if shape == "bottom-right" and rows[height - 1][width - 1] != ".":
                raise SystemExit(f"Canto inferior direito sem transparência: {path}")

    # Xfwm4 tiles side and bottom strips to fill arbitrary window sizes.
    # Only the physical outside edge may use the border color; borders on the
    # opposite edge or on each tile's first/last row create visible seams.
    for shape, outside_edge in (("left", "left"), ("right", "right"), ("bottom", "bottom")):
        for state in ("active", "inactive"):
            path = directory / f"{shape}-{state}.xpm"
            width, height, rows = read_xpm(path)
            if shape == "left":
                if any(row[-1] == "A" for row in rows):
                    raise SystemExit(f"Emenda interna na borda direita da textura esquerda: {path}")
                if any(pixel == "A" for pixel in rows[-1][1:]):
                    raise SystemExit(f"Emenda horizontal na textura lateral esquerda: {path}")
                if "B" in rows[0]:
                    raise SystemExit(f"Realce superior repetido na textura lateral esquerda: {path}")
            elif shape == "right":
                if any(row[0] == "A" for row in rows):
                    raise SystemExit(f"Emenda interna na borda esquerda da textura direita: {path}")
                if any(pixel == "A" for pixel in rows[-1][:-1]):
                    raise SystemExit(f"Emenda horizontal na textura lateral direita: {path}")
                if "B" in rows[0]:
                    raise SystemExit(f"Realce superior repetido na textura lateral direita: {path}")
            else:
                if any(row[0] == "A" or row[-1] == "A" for row in rows[:-1]):
                    raise SystemExit(f"Emenda vertical na textura inferior: {path}")
                if any(pixel == "A" for row in rows[:-1] for pixel in row):
                    raise SystemExit(f"Borda interna repetida na textura inferior: {path}")
                if "B" in rows[0]:
                    raise SystemExit(f"Realce repetido na textura inferior: {path}")
            if outside_edge == "bottom" and any(pixel != "A" for pixel in rows[-1]):
                raise SystemExit(f"Borda externa inferior descontínua: {path}")
            if outside_edge == "left" and any(row[0] != "A" for row in rows):
                raise SystemExit(f"Borda externa esquerda descontínua: {path}")
            if outside_edge == "right" and any(row[-1] != "A" for row in rows):
                raise SystemExit(f"Borda externa direita descontínua: {path}")
            if shape in {"left", "right"} and len(set(rows)) != 1:
                raise SystemExit(
                    f"Textura lateral reinicia o gradiente e gera emendas horizontais: {path}"
                )
            if shape == "bottom" and any(len(set(row)) != 1 for row in rows):
                raise SystemExit(
                    f"Textura inferior varia horizontalmente e gera emendas verticais: {path}"
                )

    for kind in ("close", "hide", "maximize", "maximize-toggled", "menu"):
        expected_size = 16 if kind == "menu" else 20
        rasters = {}
        for state in ("active", "inactive", "prelight", "pressed"):
            path = directory / f"{kind}-{state}.xpm"
            if not path.is_file():
                raise SystemExit(f"Estado {state} ausente para botão {kind}: {path}")
            width, height, rows = read_xpm(path)
            if (width, height) != (expected_size, expected_size):
                raise SystemExit(f"Dimensão incorreta para {kind}-{state}: {width}x{height}")
            pad = 2 if kind == "menu" else 1
            center = expected_size // 2
            for x, y in (
                (pad, center),
                (expected_size - pad - 1, center),
                (center, pad),
                (center, expected_size - pad - 1),
            ):
                if rows[y][x] == ".":
                    raise SystemExit(f"Borda com falha no meio do botão {kind}-{state}: {path}")
            if rows[pad][pad] != ".":
                raise SystemExit(f"Canto arredondado deveria ser transparente: {path}")
            rasters[state] = rows

        if kind == "menu":
            if any("I" in row for row in rasters["active"]):
                raise SystemExit("O menu Xfwm4 não deve desenhar um falso ícone sobre o ícone real da aplicação.")
            continue

        # Verify that top-to-bottom gradients stay upright for active, hover,
        # and pressed states. The pressed artwork must not be rotated 180°.
        top_y = 3
        bottom_y = expected_size - 4
        top_symbols = {
            "active": ("J" if kind == "close" else "C"),
            "inactive": "F",
            "prelight": ("W" if kind == "close" else "S"),
            "pressed": ("a" if kind == "close" else "P"),
        }
        bottom_symbols = {
            "active": ("L" if kind == "close" else "E"),
            "inactive": "H",
            "prelight": ("Y" if kind == "close" else "U"),
            "pressed": ("c" if kind == "close" else "R"),
        }
        for state in ("active", "inactive", "prelight", "pressed"):
            sample_x = center + 4
            if rasters[state][top_y][sample_x] != top_symbols[state]:
                raise SystemExit(f"Gradiente superior incorreto em {kind}-{state}.")
            if rasters[state][bottom_y][sample_x] != bottom_symbols[state]:
                raise SystemExit(f"Gradiente invertido/inconsistente em {kind}-{state}.")

    menu_width, menu_height, _ = read_xpm(directory / "menu-active.xpm")
    if (menu_width, menu_height) != (16, 16):
        raise SystemExit("A área do ícone do aplicativo no título deve ser 16x16 px.")


with tempfile.TemporaryDirectory(prefix="brasil-xfwm-test-") as temp:
    base = Path(temp)
    check_variant("light", base / "light")
    check_variant("dark", base / "dark")

print("Xfwm4 BRASIL: laterais constantes ao longo da repetição vertical, base uniforme ao longo da repetição horizontal, bordas externas contínuas, cantos arredondados e botões claros/escuros aprovados.")
