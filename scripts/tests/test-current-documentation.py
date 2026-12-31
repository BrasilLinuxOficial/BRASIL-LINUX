#!/usr/bin/env python3
"""Keep build, test and release checklists synchronized with the current ISO."""
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[2]


def fail(message: str) -> None:
    print(message, file=sys.stderr)
    raise SystemExit(1)


build_guide = (ROOT / "docs/BUILDING.md").read_text(encoding="utf-8")
for marker in (
    ".github/workflows/iso-base.yml",
    "Build BRASIL Linux ISO (experimental; Calamares principal)",
    "scripts/build-base-iso.sh",
    "brasil-linux-calamares-amd64-experimental",
    "reuse_iso_run_id",
    "UEFI",
    "Secure Boot",
):
    if marker not in build_guide:
        fail(f"Build guide is missing current workflow detail: {marker}")

for obsolete in (
    "Build base ISO (experimental)",
    "brasil-linux-base-amd64-experimental",
    "qemu_diagnostic",
    "executa BIOS, UEFI e UEFI Secure Boot",
    "esquema de cores do Plasma",
):
    if obsolete in build_guide:
        fail(f"Build guide still contains obsolete workflow detail: {obsolete}")

testing_guide = (ROOT / "docs/TESTING.md").read_text(encoding="utf-8")
for marker in (
    "### Última candidata com smoke test aprovado — #460",
    "53016424363",
    "eb641a995b7f8357e92653b26d6e4e9414c12631",
    "1f0a1e4f664f1d394447cbe99318b63681fa845fcf9302e049b79ea05bc7814d",
    "18350823730",
    "18350504608",
    "Boot físico",
    "instalação Calamares desta candidata permanecem pendentes",
):
    if marker not in testing_guide:
        fail(f"Testing guide is missing current ISO 460 evidence/limits: {marker}")

if "### Última candidata com smoke test aprovado — #456" in testing_guide:
    fail("Testing guide still identifies ISO 456 as the latest candidate.")

checklist = (ROOT / "docs/CHECKLISTS.md").read_text(encoding="utf-8")
for marker in (
    "### Candidata XFCE atual — ISO #460",
    "53016424363",
    "eb641a995b7f8357e92653b26d6e4e9414c12631",
    "18350823730",
    "1f0a1e4f664f1d394447cbe99318b63681fa845fcf9302e049b79ea05bc7814d",
    "Validação física da ISO #460",
    "Instalação Calamares da ISO #460",
    "pelo menos 40 GiB",
    "A #460 continua experimental.",
):
    if marker not in checklist:
        fail(f"Checklist is missing current ISO 460 status or gate: {marker}")

for obsolete in (
    "Selecionar KDE Plasma como desktop do protótipo",
    "Validar boot BIOS e UEFI em QEMU até userspace/login",
    "Confirmar build e evidências no commit pós-merge atual",
    "workaround",
):
    if obsolete in checklist:
        fail(f"Checklist still contains obsolete or misleading status: {obsolete}")

build_iso_guide = (ROOT / "docs/BUILDING-ISO.md").read_text(encoding="utf-8")
if "Na revisão de 31 de dezembro de 2026" not in build_iso_guide:
    fail("ISO build guide has a stale Debian point-release review date.")
if "https://www.debian.org/News/2026/20261121.pt.html" not in build_iso_guide:
    fail("ISO build guide is missing the official Debian 13.8 announcement.")

print("Build, test and release checklists match the current XFCE Calamares ISO candidate and validation gates.")
