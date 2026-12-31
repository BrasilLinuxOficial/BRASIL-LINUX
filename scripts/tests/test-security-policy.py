#!/usr/bin/env python3
"""Guard the private security-disclosure path and keep public bug reporting safe."""

from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[2]
POLICY = ROOT / "SECURITY.md"
PRIVATE_FORM = ROOT / ".github" / "VULNERABILITY_REPORT.yml"
PUBLIC_FORM = ROOT / ".github" / "ISSUE_TEMPLATE" / "bug_report.yml"
SECURITY_DOC = ROOT / "docs" / "SECURITY.md"
BUG_DOC = ROOT / "docs" / "BUG-REPORTING.md"
README = ROOT / "README.md"
ROADMAP = ROOT / "ROADMAP.md"


def fail(message: str) -> None:
    print(message, file=sys.stderr)
    raise SystemExit(1)


policy = POLICY.read_text(encoding="utf-8")
for marker in (
    "Report a vulnerability",
    "Private vulnerability reporting",
    ".github/VULNERABILITY_REPORT.yml",
    "Se o botão privado não estiver disponível",
    "não envie detalhes da vulnerabilidade",
    "não há atualmente prazo de resposta garantido",
):
    if marker.casefold() not in policy.casefold():
        fail(f"SECURITY.md is missing the disclosure safeguard: {marker}")

if re.search(r"[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}", policy, re.IGNORECASE):
    fail("SECURITY.md must not invent or publish an unverified security email address.")
if "issues/new?" in policy or "mailto:" in policy.casefold():
    fail("SECURITY.md must not direct vulnerability details to a public issue or unverified email.")

private_form = PRIVATE_FORM.read_text(encoding="utf-8")
field_ids = re.findall(r"(?m)^\s*id:\s*([A-Za-z0-9_-]+)\s*$", private_form)
if len(field_ids) != len(set(field_ids)):
    fail("Private vulnerability form contains duplicate field IDs.")
for field in ("summary", "component", "affected_version", "impact", "reproduction", "proof_of_concept"):
    if field not in field_ids:
        fail(f"Private vulnerability form is missing field: {field}")
for marker in ("Private vulnerability reporting", "não transforma uma issue pública em privada", "SECURITY.md"):
    if marker.casefold() not in private_form.casefold():
        fail(f"Private vulnerability form is missing its privacy warning: {marker}")

public_form = PUBLIC_FORM.read_text(encoding="utf-8")
for marker in (
    "Não use issues públicas para comunicar vulnerabilidades de segurança.",
    "SECURITY.md",
    "não inclua detalhes",
):
    if marker.casefold() not in public_form.casefold():
        fail(f"Public bug form is missing security-routing guidance: {marker}")

security_doc = SECURITY_DOC.read_text(encoding="utf-8")
for marker in ("SECURITY.md", "Private vulnerability reporting", "botão **Report a vulnerability**"):
    if marker.casefold() not in security_doc.casefold():
        fail(f"Security documentation is missing the private-reporting policy: {marker}")
if "Até existir canal dedicado, reporte vulnerabilidades ao mantenedor em privado." in security_doc:
    fail("Security documentation still refers to an unspecified private contact.")

bug_doc = BUG_DOC.read_text(encoding="utf-8")
if "SECURITY.md" not in bug_doc or "issue pública" not in bug_doc.casefold():
    fail("Bug-reporting guide must distinguish private security reports from public issues.")

readme = README.read_text(encoding="utf-8")
if "[Política para reporte privado de vulnerabilidades](SECURITY.md)" not in readme:
    fail("README must link directly to the repository security policy.")

roadmap = ROADMAP.read_text(encoding="utf-8")
if "[x] Publicar `SECURITY.md`" not in roadmap or "[ ] Habilitar e testar Private vulnerability reporting" not in roadmap:
    fail("Roadmap must distinguish the published policy from the pending GitHub setting.")

print("Private security-disclosure policy, private form and public issue safeguards pass.")
