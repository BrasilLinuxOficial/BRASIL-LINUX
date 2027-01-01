#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/dmi" "$TMP/asound/card0"
printf '%s\n' 'ThinkPad T495' >"$TMP/dmi/product_name"
printf '%s\n' 'ThinkPad T495' >"$TMP/dmi/product_version"
cat >"$TMP/asound/card0/codec#0" <<'EOF'
Codec: Realtek ALC257
Vendor Id: 0x10ec0257
Subsystem Id: 0x17aa5125
EOF
XML="$TMP/HDAUDIO_DEV_0257_SUBSYS_17AA5125_PCI_SUBSYS_512517AA.xml"
cat >"$XML" <<'EOF'
<device_data>
 <setting><default_profile value="music"/></setting>
 <endpoint type="internal_speaker" operating_mode="normal" fs="48000" ch_count="2">
  <profile type="dynamic"><tuning-cp><ieq-enable value="1"/></tuning-cp><tuning-vlldp><audio-optimizer-enable value="1"/><regulator-speaker-dist-enable value="1"/></tuning-vlldp></profile>
  <profile type="music"><tuning-cp><ieq-enable value="1"/><ieq-bands-set preset="ieq_balanced"/><volume-leveler-enable value="1"/><regulator-enable value="1"/><volmax-boost value="144"/><graphic-equalizer-enable value="0"/></tuning-cp><tuning-vlldp><audio-optimizer-enable value="1"/><regulator-speaker-dist-enable value="1"/><audio-optimizer-bands><gain_l value="0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19"/><gain_r value="0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19"/></audio-optimizer-bands><regulator-tuning><threshold_high value="0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0"/><threshold_low value="-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1"/><isolated_band value="0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0"/></regulator-tuning></tuning-vlldp></profile>
  <profile type="off"><tuning-vlldp><audio-optimizer-enable value="0"/><regulator-speaker-dist-enable value="0"/><regulator-tuning><threshold_high preset="array_20_zero"/><threshold_low preset="array_20_n192"/><isolated_band preset="array_20_zero"/></regulator-tuning></tuning-vlldp></profile>
 </endpoint>
</device_data>
EOF
output="$(BLACKSTAR_DMI_ROOT="$TMP/dmi" BLACKSTAR_ASOUND_ROOT="$TMP/asound" python3 "$ROOT/scripts/blackstar-t495-dolby-audit.py" "$XML")"
grep -Fq '"declared_default_profile": "music"' <<<"$output"
grep -Fq '"audio_optimizer": true' <<<"$output"
grep -Fq '"volume_leveler": true' <<<"$output"
grep -Fq '"regulator": true' <<<"$output"
grep -Fq '"speaker_distortion_protection": true' <<<"$output"
grep -Fq '"graphic_eq": false' <<<"$output"
grep -Fq '"ieq_curve": "ieq_balanced"' <<<"$output"
grep -Fq '"sample_rate_hz": "48000"' <<<"$output"
grep -Fq '"hardware_gate": "passed; processing remains disabled"' <<<"$output"
grep -Fq '"preset": "array_20_zero"' <<<"$output"
grep -Fq '"values": [' <<<"$output"
grep -Fq '"volmax_boost_raw": 144' <<<"$output"
grep -Fq '"maximum_raw": 19' <<<"$output"
grep -Fq '"headroom_review_required": true' <<<"$output"
grep -Fq '"audio_optimizer": false' <<<"$output"
grep -Fq '"speaker_distortion_protection": false' <<<"$output"
grep -Fq '"headroom_review_required": false' <<<"$output"
# Unknown optimizer state must not be treated as explicitly disabled.
sed -i 's/<audio-optimizer-enable value="1"\/>/<audio-optimizer-enable value="unknown"\/>/' "$XML"
unknown_output="$(BLACKSTAR_DMI_ROOT="$TMP/dmi" BLACKSTAR_ASOUND_ROOT="$TMP/asound" python3 "$ROOT/scripts/blackstar-t495-dolby-audit.py" "$XML")"
grep -Fq '"audio_optimizer": null' <<<"$unknown_output"
grep -Fq '"headroom_review_required": true' <<<"$unknown_output"
if BLACKSTAR_DMI_ROOT="$TMP/dmi" BLACKSTAR_ASOUND_ROOT="$TMP/asound" python3 "$ROOT/scripts/blackstar-t495-dolby-audit.py" "$TMP/wrong.xml" >/dev/null 2>&1; then
    echo "FAIL: wrong filename accepted." >&2
    exit 1
fi
sed -i 's/0x17aa5125/0x00000000/' "$TMP/asound/card0/codec#0"
if BLACKSTAR_DMI_ROOT="$TMP/dmi" BLACKSTAR_ASOUND_ROOT="$TMP/asound" python3 "$ROOT/scripts/blackstar-t495-dolby-audit.py" "$XML" >/dev/null 2>&1; then
    echo "FAIL: wrong subsystem accepted." >&2
    exit 1
fi
echo "PASS: T495 local XML audit, active/off profiles and hardware gate."
