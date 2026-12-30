#!/usr/bin/env python3
"""Unit tests for scripts/qemu-screen-check.py."""
from __future__ import annotations

import importlib.util
from pathlib import Path
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
SPEC = importlib.util.spec_from_file_location(
    "qemu_screen_check", ROOT / "scripts" / "qemu-screen-check.py"
)
if SPEC is None or SPEC.loader is None:
    raise RuntimeError("Unable to load qemu-screen-check.py")
MODULE = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(MODULE)


def make_ppm(width: int, height: int, pixels: bytes, *, comments: bool = False) -> bytes:
    header = (
        f"P6\r\n# QEMU screen fixture\r\n{width} {height}\r\n255\r\n"
        if comments
        else f"P6\n{width} {height}\n255\n"
    ).encode()
    return header + pixels


def make_panel_pixels(width: int, height: int, pixels: bytearray) -> None:
    # Distinct launcher, task, tray and clock details distributed along panel.
    panel_top = height - height // 12
    palettes = [
        (240, 80, 55),
        (45, 155, 235),
        (65, 190, 105),
        (245, 190, 45),
        (165, 105, 220),
        (60, 205, 195),
        (230, 115, 175),
        (180, 205, 225),
    ]
    clusters = (4, 20, 80, 90)
    for cluster_index, start_x in enumerate(clusters):
        for row in range(5):
            for col in range(5):
                palette = palettes[(row * 3 + col + cluster_index) % len(palettes)]
                color = tuple(max(0, min(255, c - row * 3 - col * 2)) for c in palette)
                x = start_x + col
                y = panel_top + 1 + row
                offset = (y * width + x) * 3
                pixels[offset:offset + 3] = bytes(color)


def make_xfce_frame(*, include_panel: bool) -> bytes:
    width = 100
    height = 100
    pixels = bytearray(bytes((0, 0, 0)) * (width * height))

    # Visible wallpaper/content in the central 80% of the desktop.
    for y in range(10, 90):
        for x in range(10, 90):
            color = (
                35 + (x * 2) % 150,
                45 + (y * 2) % 150,
                90 + ((x + y) * 3) % 150,
            )
            offset = (y * width + x) * 3
            pixels[offset:offset + 3] = bytes(color)

    if include_panel:
        panel_top = height - height // 12
        for y in range(panel_top, height):
            for x in range(width):
                offset = (y * width + x) * 3
                pixels[offset:offset + 3] = bytes((35, 35, 35))
        make_panel_pixels(width, height, pixels)

    return make_ppm(width, height, bytes(pixels), comments=True)


def make_panel_only_frame() -> bytes:
    width = 100
    height = 100
    pixels = bytearray(bytes((0, 0, 0)) * (width * height))
    panel_top = height - height // 12
    for y in range(panel_top, height):
        for x in range(width):
            offset = (y * width + x) * 3
            pixels[offset:offset + 3] = bytes((35, 35, 35))
    make_panel_pixels(width, height, pixels)
    return make_ppm(width, height, bytes(pixels), comments=True)


class QemuScreenCheckTests(unittest.TestCase):
    def analyze(self, name: str, payload: bytes) -> dict[str, object]:
        with tempfile.TemporaryDirectory() as temp:
            path = Path(temp) / name
            path.write_bytes(payload)
            return MODULE.analyze_ppm(path)

    def test_visible_desktop_and_panel_pass(self) -> None:
        result = self.analyze("xfce-desktop.ppm", make_xfce_frame(include_panel=True))
        self.assertTrue(result["visible"])
        self.assertTrue(result["center_visible"])
        self.assertTrue(result["panel_region"]["visible"])

    def test_black_desktop_with_colorful_panel_is_rejected(self) -> None:
        result = self.analyze("black-desktop-panel.ppm", make_panel_only_frame())
        self.assertFalse(result["center_visible"])
        self.assertTrue(result["panel_region"]["visible"])
        self.assertFalse(result["visible"])

    def test_visible_desktop_without_panel_is_rejected(self) -> None:
        result = self.analyze("desktop-without-panel.ppm", make_xfce_frame(include_panel=False))
        self.assertTrue(result["center_visible"])
        self.assertFalse(result["panel_region"]["visible"])
        self.assertFalse(result["visible"])

    def test_black_frame_with_only_cursor_is_not_visible_desktop(self) -> None:
        pixels = bytes((0, 0, 0)) * 9990 + bytes((255, 255, 255)) * 10
        result = self.analyze("black-with-cursor.ppm", make_ppm(100, 100, pixels))
        self.assertFalse(result["visible"])
        self.assertLess(result["visible_ratio"], 0.01)
        self.assertFalse(result["panel_region"]["visible"])

    def test_plain_bottom_stripe_without_ui_details_is_not_visible_desktop(self) -> None:
        # A solid bright strip must not satisfy the panel requirement.
        pixels = bytes((0, 0, 0)) * (100 * 90) + bytes((35, 70, 110)) * (100 * 10)
        result = self.analyze("plain-panel-stripe.ppm", make_ppm(100, 100, pixels))
        self.assertGreater(result["visible_ratio"], 0.01)
        self.assertEqual(result["center_visible_ratio"], 0.0)
        self.assertFalse(result["panel_region"]["visible"])
        self.assertFalse(result["visible"])

    def test_malformed_raster_is_rejected(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            path = Path(temp) / "truncated.ppm"
            path.write_bytes(make_ppm(10, 10, bytes((0, 0, 0)) * 12))
            with self.assertRaises(ValueError):
                MODULE.analyze_ppm(path)


if __name__ == "__main__":
    unittest.main()
