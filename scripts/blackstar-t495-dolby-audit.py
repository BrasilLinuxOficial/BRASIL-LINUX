#!/usr/bin/env python3
"""Read-only audit of the Lenovo T495 DAX3 XML; never generates or enables DSP."""
from __future__ import annotations
import argparse, json, os, subprocess, sys, xml.etree.ElementTree as ET
from pathlib import Path

EXPECTED_NAME = "HDAUDIO_DEV_0257_SUBSYS_17AA5125_PCI_SUBSYS_512517AA.xml"
FLAG_PATHS = {
    "ieq": ".//tuning-cp/ieq-enable",
    "audio_optimizer": ".//tuning-vlldp/audio-optimizer-enable",
    "regulator": ".//tuning-cp/regulator-enable",
    "speaker_distortion_protection": ".//tuning-vlldp/regulator-speaker-dist-enable",
    "volume_leveler": ".//tuning-cp/volume-leveler-enable",
    "dialog_enhancer": ".//tuning-cp/dialog-enhancer-enable",
    "surround": ".//tuning-cp/surround-decoder-enable",
    "graphic_eq": ".//tuning-cp/graphic-equalizer-enable",
    "bass_enhancer": ".//tuning-cp/bass-enhancer-enable",
}

def flag(profile: ET.Element, path: str):
    node = profile.find(path)
    if node is None or node.get("value") not in {"0", "1"}:
        return None
    return node.get("value") == "1"

def integer_array(profile: ET.Element, path: str, expected: int = 20):
    node = profile.find(path)
    if node is None:
        return None
    preset = node.get("preset")
    if preset is not None:
        if node.get("value") is not None:
            raise ValueError(f"{path}: array cannot declare both preset and value")
        return {"preset": preset}
    raw = node.get("value")
    if raw is None:
        raise ValueError(f"{path}: expected a value array or preset reference")
    try:
        values = [int(item.strip()) for item in raw.split(",")]
    except ValueError as exc:
        raise ValueError(f"{path}: non-integer array member") from exc
    if len(values) != expected:
        raise ValueError(f"{path}: expected {expected} values, found {len(values)}")
    return {"values": values}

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
        ieq_curve = p.find("tuning-cp/ieq-bands-set")
        try:
            optimizer = {
                "gain_l": integer_array(p, "tuning-vlldp/audio-optimizer-bands/gain_l"),
                "gain_r": integer_array(p, "tuning-vlldp/audio-optimizer-bands/gain_r"),
            }
            regulator = {
                "threshold_high": integer_array(p, "tuning-vlldp/regulator-tuning/threshold_high"),
                "threshold_low": integer_array(p, "tuning-vlldp/regulator-tuning/threshold_low"),
                "isolated_band": integer_array(p, "tuning-vlldp/regulator-tuning/isolated_band"),
            }
        except ValueError as exc:
            print(f"ABORT: invalid tuning array in profile {name!r}: {exc}", file=sys.stderr)
            return 10
        volmax = p.find("tuning-cp/volmax-boost")
        volmax_raw = None
        if volmax is not None and volmax.get("value") is not None:
            try:
                volmax_raw = int(volmax.get("value"))
            except ValueError:
                print(f"ABORT: invalid volmax-boost in profile {name!r}.", file=sys.stderr)
                return 11
        ao_values = [
            value
            for channel in optimizer.values() if channel is not None
            for value in channel.get("values", [])
        ]
        ao_extrema = {
            "minimum_raw": min(ao_values) if ao_values else None,
            "maximum_raw": max(ao_values) if ao_values else None,
        }
        ao_enabled = flag(p, FLAG_PATHS["audio_optimizer"]) is not False
        profiles.append({
            "name": name,
            "flags": {k: flag(p, v) for k, v in FLAG_PATHS.items()},
            "ieq_curve": ieq_curve.get("preset") if ieq_curve is not None else None,
            "audio_optimizer_raw": optimizer,
            "audio_optimizer_extrema_raw": ao_extrema,
            "volmax_boost_raw": volmax_raw,
            "headroom_review_required": bool(
                ao_enabled and (
                    (ao_extrema["maximum_raw"] is not None and ao_extrema["maximum_raw"] > 0)
                    or (volmax_raw is not None and volmax_raw > 0)
                )
            ),
            "speaker_regulator_raw": regulator,
        })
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
        "source_metadata": {
            "product": (root.find("setting/product").get("value") if root.find("setting/product") is not None else None),
            "sku": (root.find("setting/sku").get("value") if root.find("setting/sku") is not None else None),
            "operator": (root.find("setting/operator").get("value") if root.find("setting/operator") is not None else None),
            "tuning_version": (root.find("tuning_version").get("value") if root.find("tuning_version") is not None else None),
            "tuning_date": (root.find("tuning_date").get("value") if root.find("tuning_date") is not None else None),
        },
        "endpoint": {
            "type": "internal_speaker", "operating_mode": "normal",
            "sample_rate_hz": matches[0].get("fs"),
            "channels": matches[0].get("ch_count"),
            "profiles": profiles,
        },
        "declared_default_profile": default_name,
        "policy": "read-only: no conversion, installation, routing or DSP activation",
    }, indent=2, ensure_ascii=False))
    print("NOTICE: null means the XML flag is absent or not a 0/1 value; no default is inferred.")
    return 0

if __name__ == "__main__":
    raise SystemExit(main())
