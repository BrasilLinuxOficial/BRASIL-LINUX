#!/usr/bin/env python3
"""Unit tests for scripts/qemu-screen-check.py."""
from __future__ import annotations

import importlib.util
from pathlib import Path
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
SPEC = importlib.util.spec_from_file_location("qemu_screen_check", ROOT / "scripts" / "qemu-screen-check.py")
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


def make_plasma_panel_frame() -> bytes:
    width = 100
    height = 100
    pixels = bytearray(bytes((0, 0, 0)) * (width * height))

    # Dark KDE panel across the bottom of an otherwise black desktop.
    panel_top = height - height // 12
    for y in range(panel_top, height):
        for x in range(width):
            offset = (y * width + x) * 3
            pixels[offset:offset + 3] = bytes((35, 35, 35))

    # Multicolor launcher/task icons on the left and system-tray/clock details
    # on the right, as in the actual Plasma screenshot from the failed smoke test.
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
                # Slight per-pixel variation supplies antialiased icon detail.
                color = tuple(max(0, min(255, c - row * 3 - col * 2)) for c in palette)
                x = start_x + col
                y = panel_top + 1 + row
                offset = (y * width + x) * 3
                pixels[offset:offset + 3] = bytes(color)

    return make_ppm(width, height, bytes(pixels), comments=True)


class QemuScreenCheckTests(unittest.TestCase):
    def test_black_frame_with_only_cursor_is_not_visible_desktop(self) -> None:
        pixels = bytes((0, 0, 0)) * 9990 + bytes((255, 255, 255)) * 10
        with tempfile.TemporaryDirectory() as temp:
            path = Path(temp) / "black-with-cursor.ppm"
            path.write_bytes(make_ppm(100, 100, pixels))
            result = MODULE.analyze_ppm(path)
        self.assertFalse(result["visible"])
        self.assertLess(result["visible_ratio"], 0.01)
        self.assertFalse(result["panel_region"]["visible"])

    def test_visible_desktop_pixels_pass(self) -> None:
        pixels = bytes((0, 0, 0)) * 7000 + bytes((45, 90, 160)) * 3000
        with tempfile.TemporaryDirectory() as temp:
            path = Path(temp) / "desktop.ppm"
            path.write_bytes(make_ppm(100, 100, pixels, comments=True))
            result = MODULE.analyze_ppm(path)
        self.assertTrue(result["visible"])
        self.assertEqual(result["visible_pixels"], 3000)

    def test_kde_panel_with_icons_passes_on_black_wallpaper(self) -> None:
        with tempfile.TemporaryDirectory() as temp:
            path = Path(temp) / "plasma-panel-on-black-desktop.ppm"
            path.write_bytes(make_plasma_panel_frame())
            result = MODULE.analyze_ppm(path)
        self.assertFalse(result["center_visible"])
        self.assertTrue(result["panel_region"]["visible"])
        self.assertGreaterEqual(result["panel_region"]["distinct_color_bins"], 12)
        self.assertGreaterEqual(result["panel_region"]["active_columns"], 2)
        self.assertTrue(result["visible"])

    def test_plain_bottom_stripe_without_ui_details_is_not_visible_desktop(self) -> None:
        # A solid bright strip must not satisfy the KDE-panel fallback.
        pixels = bytes((0, 0, 0)) * (100 * 90) + bytes((35, 70, 110)) * (100 * 10)
        with tempfile.TemporaryDirectory() as temp:
            path = Path(temp) / "plain-panel-stripe.ppm"
            path.write_bytes(make_ppm(100, 100, pixels))
            result = MODULE.analyze_ppm(path)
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
