#!/usr/bin/env python3
"""Exercise the XFCE Zenity selection and legacy KDialog fallback."""
from __future__ import annotations

import importlib.util
import os
import pathlib
import subprocess
from unittest.mock import patch

ROOT = pathlib.Path(__file__).resolve().parents[2]
APP = ROOT / "scripts" / "blackstar-bug-report.py"
ISSUE_FORM = ROOT / ".github" / "ISSUE_TEMPLATE" / "bug_report.yml"
BRANDING_CONTROL = ROOT / "build" / "brasil-xfce-branding" / "control"

spec = importlib.util.spec_from_file_location("brasil_bug_report", APP)
if spec is None or spec.loader is None:
    raise SystemExit("Could not load the BRASIL bug reporter module.")
reporter = importlib.util.module_from_spec(spec)
spec.loader.exec_module(reporter)


def exercise_dialog(
    desktop: str,
    available: dict[str, str],
    args: list[str],
    expected_binary: str,
    expected_mode: str,
) -> None:
    commands: list[list[str]] = []

    def fake_run(command: list[str], **_kwargs: object) -> subprocess.CompletedProcess[str]:
        commands.append(command)
        return subprocess.CompletedProcess(command, 0, stdout="selected\n", stderr="")

    with patch.dict(os.environ, {"XDG_CURRENT_DESKTOP": desktop}, clear=False):
        with patch.object(reporter.shutil, "which", side_effect=lambda name: available.get(name)):
            with patch.object(reporter.subprocess, "run", side_effect=fake_run):
                result = reporter.dialog(args)

    assert result == "selected"
    assert len(commands) == 1
    assert commands[0][0] == expected_binary, commands[0]
    assert expected_mode in commands[0], commands[0]


def main() -> int:
    both_backends = {"kdialog": "/usr/bin/kdialog", "zenity": "/usr/bin/zenity"}
    zenity_cases = [
        (["--yesno", "Confirmar?"], "--question"),
        (["--menu", "Onde?", "desktop", "Área de trabalho"], "--list"),
        (["--inputbox", "Título"], "--entry"),
        (["--textbox", "/tmp/report-summary.txt", "760", "520"], "--text-info"),
        (["--msgbox", "Concluído"], "--info"),
        (["--sorry", "Erro"], "--error"),
    ]
    for args, expected_mode in zenity_cases:
        exercise_dialog("XFCE", both_backends, args, "/usr/bin/zenity", expected_mode)

    # KDialog remains a compatibility fallback for older KDE-based installations.
    exercise_dialog(
        "KDE",
        both_backends,
        ["--msgbox", "Compatibilidade"],
        "/usr/bin/kdialog",
        "--title",
    )
    # XFCE prefers Zenity, but must still work if only KDialog is installed.
    exercise_dialog(
        "XFCE",
        {"kdialog": "/usr/bin/kdialog"},
        ["--msgbox", "Fallback KDialog no XFCE"],
        "/usr/bin/kdialog",
        "--title",
    )
    exercise_dialog(
        "",
        {"zenity": "/usr/bin/zenity"},
        ["--msgbox", "Fallback GTK"],
        "/usr/bin/zenity",
        "--info",
    )

    assert reporter.COMPONENTS["plasma"] == "Área de trabalho XFCE / sessão"
    issue_options = ISSUE_FORM.read_text(encoding="utf-8")
    assert f"- {reporter.COMPONENTS['plasma']}" in issue_options
    assert "KDE Plasma / área de trabalho" not in issue_options
    depends_line = next(
        line for line in BRANDING_CONTROL.read_text(encoding="utf-8").splitlines()
        if line.startswith("Depends:")
    )
    dependency_names = {
        item.strip().split(" ", 1)[0]
        for item in depends_line.partition(":")[2].split(",")
    }
    assert "zenity" in dependency_names

    print("XFCE selects Zenity for all dialogs; KDialog fallback and issue-form labels pass.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
