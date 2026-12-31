#!/usr/bin/env python3
"""Unit tests for selecting the Debian-signed Live GRUB default."""

from __future__ import annotations

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from qemu_live_menu_entry import find_debian_kernel_row, has_boot_menu_entries


class DebianKernelMenuEntryTests(unittest.TestCase):
    def test_default_entry_is_the_debian_amd64_kernel(self) -> None:
        menu = """Live system (amd64)
Live system (amd64 fail-safe mode)
Live system, kernel 6.12.122+deb13-amd64
Live system, kernel 6.12.122+deb13-amd64 (fail-safe mode)
Live system, kernel 6.18.71-brasil
Live system, kernel 6.18.71-brasil (fail-safe mode)
Utilities...
"""
        self.assertEqual(find_debian_kernel_row(menu), 1)

    def test_ocr_misreads_six_as_accented_e_in_architecture_label(self) -> None:
        # Captured QEMU UEFI OCR rendered the visible "amd64" label as "amdé4".
        # Accept this single common OCR substitution without relaxing the
        # Debian-kernel or fail-safe selection rules.
        menu = """Live system (amdé4)
Live system (amdé4 fail-safe mode)
Utilities...
"""
        self.assertEqual(find_debian_kernel_row(menu), 1)
        self.assertIsNone(
            find_debian_kernel_row("Live system (amdé4 fail-safe mode)\\n")
        )

    def test_ocr_missing_leading_live_word_still_selects_debian_default(self) -> None:
        # Captured Tesseract output from the QEMU #312 screenshot: the GUI
        # clearly shows "Live system (amd64)", but OCR drops "Live" in rows.
        menu = """Live
Live
Live
Live
Live
Live

Debian GNU/Linux none (trixie)
amd64

linux: 6.18.71-5 6.12.122-1

system (amd64)
system (amd64 fail-safe mode)
system, kernel 6.12.122+deb13-amdo4
system, kernel 6.12.122+deb13-amdé4 (fail-safe mode)
system, kernel 6.18.71-brasil
system, kernel 6.18.71-brasil (fail-safe mode)
Utilities...
enter: boot
"""
        self.assertEqual(find_debian_kernel_row(menu), 1)
        self.assertTrue(has_boot_menu_entries(menu))

    def test_ocr_missing_live_word_does_not_select_fail_safe_default(self) -> None:
        self.assertIsNone(find_debian_kernel_row("system (amd64 fail-safe mode)"))

    def test_debian_fail_safe_entry_is_not_selected(self) -> None:
        self.assertIsNone(
            find_debian_kernel_row("Live system (amd64 fail-safe mode)\n")
        )

    def test_custom_brasil_kernel_is_not_the_debian_default(self) -> None:
        self.assertIsNone(
            find_debian_kernel_row("Live system, kernel 6.18.71-brasil\n")
        )

    def test_no_menu_returns_none(self) -> None:
        self.assertIsNone(find_debian_kernel_row("Utilities...\n"))

    def test_live_menu_entries_are_detected(self) -> None:
        self.assertTrue(has_boot_menu_entries(
            "Live system (amd64)\nLive system, kernel 6.18.71-brasil\nUtilities...\n"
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
