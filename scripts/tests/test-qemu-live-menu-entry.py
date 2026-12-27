#!/usr/bin/env python3
"""Unit tests for locating and detecting the BRASIL 6.18 GRUB menu entry."""

from __future__ import annotations

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from qemu_live_menu_entry import find_brasil_kernel_row, has_boot_menu_entries


class BrasilKernelMenuEntryTests(unittest.TestCase):
    def test_actual_ocr_with_inserted_space_in_kernel_version(self) -> None:
        menu = """Live system (6.18)
Live system (6.18 fail-safe mode)
Live system, kernel 6.12.122+deb13-amdo4
Live system, kernel 6.12.122+deb13-amded (fail-safe mode)
Live system, kernel 6.18. 71-brasil
Live system, kernel 6.18.71-brasil (fail-safe mode)
Utilities...
"""
        self.assertEqual(find_brasil_kernel_row(menu), 5)

    def test_exact_kernel_version(self) -> None:
        self.assertEqual(
            find_brasil_kernel_row("Live system (amd64)\nLive system, kernel 6.18.71-brasil\n"),
            2,
        )

    def test_fail_safe_entry_is_not_selected(self) -> None:
        self.assertIsNone(
            find_brasil_kernel_row("Live system, kernel 6.18.71-brasil (fail-safe mode)\n")
        )

    def test_debian_fallback_is_not_selected(self) -> None:
        self.assertIsNone(
            find_brasil_kernel_row("Live system, kernel 6.12.122+deb13-amd64\n")
        )

    def test_no_menu_returns_none(self) -> None:
        self.assertIsNone(find_brasil_kernel_row("Utilities...\n"))

    def test_live_menu_entries_are_detected(self) -> None:
        self.assertTrue(has_boot_menu_entries(
            "Live system (6.18)\nLive system, kernel 6.18.71-brasil\nUtilities...\n"
        ))

    def test_utilities_row_alone_still_means_menu_is_visible(self) -> None:
        self.assertTrue(has_boot_menu_entries("Utilities...\n"))

    def test_grub_help_footer_without_options_is_not_a_visible_menu(self) -> None:
        post_selection_screen = """Debian GNU/Linux none (trixie)
amd64

enter: boot, 'e': options, 'c': cmd-line
"""
        self.assertFalse(has_boot_menu_entries(post_selection_screen))


if __name__ == "__main__":
    unittest.main()
