#!/usr/bin/env python3
"""Guard the public bug-report flow against duplicate or unsafe templates."""

from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[2]
TEMPLATE_DIR = ROOT / ".github" / "ISSUE_TEMPLATE"
FORM_PATH = TEMPLATE_DIR / "bug_report.yml"

bug_templates = sorted(
    path.name
    for path in TEMPLATE_DIR.glob("bug_report.*")
    if path.is_file()
)
if bug_templates != ["bug_report.yml"]:
    print(
        "Expected exactly one bug-report template (bug_report.yml); "
        f"found: {', '.join(bug_templates) or '(none)'}",
        file=sys.stderr,
    )
    raise SystemExit(1)

form = FORM_PATH.read_text(encoding="utf-8")
required_text = (
    "Este repositório é público",
    "Não use issues públicas para comunicar vulnerabilidades de segurança.",
    "id: diagnostic",
    "id: screenshot",
)
for marker in required_text:
    if marker not in form:
        print(f"Bug-report form is missing required privacy/support marker: {marker}", file=sys.stderr)
        raise SystemExit(1)

if form.count("type: upload") != 2:
    print("Bug-report form must retain the diagnostic and screenshot upload fields.", file=sys.stderr)
    raise SystemExit(1)

field_ids = re.findall(r"(?m)^\s*id:\s*([A-Za-z0-9_-]+)\s*$", form)
if len(field_ids) != len(set(field_ids)):
    print("Bug-report form contains duplicate field IDs.", file=sys.stderr)
    raise SystemExit(1)

print("Bug-report template is unique and retains privacy and upload safeguards.")
