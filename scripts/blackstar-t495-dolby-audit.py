#!/usr/bin/env python3
"""Read-only audit of the Lenovo T495 DAX3 XML; never generates or enables DSP."""
from __future__ import annotations
import argparse, json, os, subprocess, sys, xml.etree.ElementTree as ET
from pathlib import Path

EXPECTED_NAME = "HDAUDIO_DEV_0257_SUBSYS_17AA5125_PCI_SUBSYS_512517AA.xml"
FLAG_PATHS = {
    "ieq": ".//tuning-cp/ieq-enable",
    "audio_optimizer": ".//tuning-vlldp/audio-optimizer-enable",
    "regulator": ".//tuning-vlldp/regulator-speaker-dist-enable",
    "volume_leveler": ".//tuning-cp/volume-leveler-enable",
    "dialog_enhancer": ".//tuning-cp/dialog-enhancer-enable",
    "surround": ".//tuning-cp/surround-decoder-enable",
    "graphic_eq": ".//tuning-cp/geq-enable",
    "bass_enhancer": ".//tuning-cp/bass-enhancer-enable",
}

def flag(profile: ET.Element, path: str):
    node = profile.find(path)
    if node is None or node.get("value") not in {"0", "1"}:
        return None
    return node.get("value") == "1"

def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("xml", type=Path, help="local Lenovo tuning XML")
    args = ap.parse_args()
    detector = Path(__file__).with_name("blackstar-t495-dolby-detect.sh")
    gate = subprocess.run(["bash", str(detector)], text=True, capture_output=True,
                          env=os.environ.copy(), check=False)
    if gate.returncode:
        print(gate.stdout or gate.stderr, file=sys.stderr, end="")
        print("ABORT: live T495 codec/subsystem was not confirmed.", file=sys.stderr)
        return 2
    source = args.xml.expanduser().resolve()
    if source.name != EXPECTED_NAME:
        print(f"ABORT: expected exact device XML filename: {EXPECTED_NAME}", file=sys.stderr)
        return 3
    try:
        root = ET.parse(source).getroot()
    except (ET.ParseError, OSError) as exc:
        print(f"ABORT: cannot parse XML: {exc}", file=sys.stderr)
        return 4
    if root.tag != "device_data":
        print(f"ABORT: unexpected XML root {root.tag!r}; expected 'device_data'.", file=sys.stderr)
        return 5
    matches = [e for e in root.findall(".//endpoint")
               if (e.get("type"), e.get("operating_mode")) == ("internal_speaker", "normal")]
    if len(matches) != 1:
        print("ABORT: expected exactly one internal_speaker/normal endpoint.", file=sys.stderr)
        return 6
    profiles = []
    for p in matches[0].findall("profile"):
        name = p.get("type")
        if not name:
            print("ABORT: unnamed profile in target endpoint.", file=sys.stderr)
            return 7
        profiles.append({"name": name, "flags": {k: flag(p, v) for k, v in FLAG_PATHS.items()}})
    if not profiles:
        print("ABORT: target endpoint contains no profiles.", file=sys.stderr)
        return 8
    default = root.find("setting/default_profile")
    default_name = default.get("value") if default is not None else None
    if default_name and default_name not in [p["name"] for p in profiles]:
        print("ABORT: declared default_profile is absent from the endpoint.", file=sys.stderr)
        return 9
    print(json.dumps({
        "hardware_gate": "passed; processing remains disabled",
        "source_file": source.name,
        "endpoint": {"type": "internal_speaker", "operating_mode": "normal", "profiles": profiles},
        "declared_default_profile": default_name,
        "policy": "read-only: no conversion, installation, routing or DSP activation",
    }, indent=2, ensure_ascii=False))
    print("NOTICE: null means the XML flag is absent or not a 0/1 value; no default is inferred.")
    return 0

if __name__ == "__main__":
    raise SystemExit(main())
