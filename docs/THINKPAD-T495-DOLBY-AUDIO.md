# ThinkPad T495 — Dolby DAX3 audio compatibility

> **Platform scope:** this is the audio-specific companion to [the full T495 platform compatibility plan](THINKPAD-T495-COMPATIBILITY.md). That document covers CPU, graphics, networking, input devices, power management, ports, firmware and physical validation. This file covers only Dolby/DAX3 audio.


## Status

Research and integration design only. This document does not claim that Dolby processing is implemented, that the original Windows APO is reproduced bit-for-bit, or that audio has been validated on physical T495 hardware.

Target hardware identified from the user's Windows driver inventory:

- Model: Lenovo ThinkPad T495, Ryzen 7 PRO configuration (exact CPU SKU still to be confirmed by Linux hardware report).
- HDA codec: Realtek ALC257 (10EC:0257).
- HDA subsystem: 17AA:5125.
- Matching tuning file: HDAUDIO_DEV_0257_SUBSYS_17AA5125_PCI_SUBSYS_512517AA.xml.
- Driver package directory: dax3_ext_rtk_lenovo_jp.inf_amd64_9c3768a03dcc0680.
- Dolby UI reported version 3.30201.210, tuning version 50, dated 2019-02-13.
- Windows UI showed Music selected and a 10-band graphic EQ. The tuning XML, rather than UI screenshots, is the source of truth for device correction and profile parameters.

The XML and related vendor files are user-provided proprietary driver configuration. Keep them outside the public repository and outside distributable ISO images. Generate local presets on the user's machine or from a separately supplied local file. Do not commit vendor XML, extracted binary assets, impulse responses, or generated presets until redistribution rights and project licenses have been reviewed.

## Repository audit

### Primary conversion candidate: speaker-tuning-to-easyeffects

Repository: https://github.com/antoinecellerier/speaker-tuning-to-easyeffects

Reviewed revision: `fd1a6c50a6e146f8644850d389a91317a8ce13f5` (MIT).

This is no longer merely an unverified generic candidate: its corpus and issue tracker contain a physical ThinkPad T495 report with the exact Realtek ALC257 / subsystem `17AA:5125`. The report identifies a T495 Type 20NK, confirms a matching Lenovo tuning XML and shows that the converter can parse it. However, the reporter described the generated sound as tinny/robotic with clipping-like distortion at ordinary listening volume. The maintainer's subsequent offline analysis found a severe tuning-specific response shape and a profile-selection mismatch. This is direct evidence that successful parsing or FIR verification does **not** establish perceptual equivalence to Windows Dolby. Important limitation: upstream issue #46 used driver package `v5.204.651.25`; the user-supplied archive in this project came from a differently named package directory. Matching codec/subsystem and XML filename do not prove byte-identical tuning data. Upstream research explicitly notes that one subsystem ID can ship different tuning contents in different driver packages. The numeric curve and `default_profile` findings below are therefore a warning and comparison target, not verified measurements of the exact local archive.

Important T495-specific findings in upstream issue #46 and its research notes:

- In upstream issue #46's driver package, the XML declares `<default_profile>music</default_profile>`, but the converter's bare/default selection is the first profile, `dynamic`. It reports the mismatch; it does not silently honor the XML default. The `dynamic` profile has MI-steering flags that the static Linux chain cannot reproduce. Upstream analysis considers `music` the more defensible static comparison for that file. We have not verified that the local archive has the same default-profile value or identical MI-steering data; inspect the converter report for the actual file before choosing.
- In the upstream issue #46 file, the audio-optimizer curve reaches +12 dB at 141 Hz and has roughly 23.7 dB peak-to-peak spread. The midrange is deeply attenuated relative to that peak (about 19 dB down at 844 Hz and 23.5 dB down at 1031 Hz in the cited analysis). Peak-normalizing the FIR does not remove this tonal shape. Do not transfer those numbers to the project's archive until its exact XML contents are compared.
- In the upstream issue #46 file, the regulator leaves the strongest low-frequency boost bands at a 0 dB threshold, while the XML also applies a +9 dB volume boost on most profiles. The converter warns about boosts that reach the declared gain rail on bands not covered by the regulator. Treat the same warning on the local archive as a stop-and-review condition, but confirm its values from the local dry-run rather than assuming they match the other package.
- The converter models selected DAX blocks but does not reproduce every adaptive/proprietary stage. Its own research notes explicitly leave parts of DAX behavior unimplemented or approximated. It must not be described as bit-for-bit Dolby APO reproduction.
- The T495 issue was closed specifically due to lack of further activity, not because the reporter confirmed a fix. The maintainer proposed isolating the convolver, disabling the volume boost, and trying the declared `music` profile, but the thread contains no follow-up result for those experiments. The maintainer's notes still describe the T495 gain-rail tuning as unheard on their own hardware. The original negative listening result therefore remains unresolved; issue closure is not a certification of matching Windows audio.

References:
- Device report: https://github.com/antoinecellerier/speaker-tuning-to-easyeffects/issues/46
- T495 gain-rail analysis: https://github.com/antoinecellerier/speaker-tuning-to-easyeffects/blob/fd1a6c50a6e146f8644850d389a91317a8ce13f5/docs/research/loudness-and-limiting.md#r-gain-rail-tuning
- Cross-device gain-rail findings: https://github.com/antoinecellerier/speaker-tuning-to-easyeffects/blob/fd1a6c50a6e146f8644850d389a91317a8ce13f5/docs/cross-device-findings.md

CLI behavior verified from the pinned source:
- `--list` lists endpoints and profiles.
- `--profile music` explicitly selects the `music` profile. Upstream issue #46's package declared it as the default; the local archive's `<default_profile>` must be verified from its own dry-run.
- `--dry-run` computes and reports the preset without writing files.
- `--skip-ee-check` skips the post-run EasyEffects environment check, useful when generating on a machine without EasyEffects installed.
- `--output-dir` and `--irs-dir` redirect generated files; never rely on the default user EasyEffects folders for this experiment.
- `--all-profiles` is not the right first test: each eligible profile can produce multiple IEQ voicings (Balanced, Detailed, Warm), so it can create substantially more than eight files.

Decision: retain this converter as the primary *analysis* tool, not as an automatic installation path. Start with an explicit `music` dry-run and inspect every warning, gain-rail message, response table and profile report. Only then consider writing temporary files for independent inspection. Do not enable autoload, install into EasyEffects, or activate a PipeWire filter-chain at this stage.

### ThinkPad-specific reference: thinkpad-linux-audio

Repository: https://github.com/mister2d/thinkpad-linux-audio

The README describes a reproducible pipeline that extracts Lenovo DAX3 tuning and creates EasyEffects presets. The published pre-generated assets are for ThinkPad Z16 Gen 1, not T495. Its README says the generation pipeline can be applied to other models covered by the same Lenovo driver package, but the target must be verified by subsystem ID.

Important engineering finding from its documentation:

- The "Dolby originals" preset set is intended as a faithful translation reference.
- Its "enhanced" set deliberately removes the multiband compressor because the upstream author reports that the Windows DAX3 APO's content classifier is not reproduced on Linux and that the stage can cause audible artifacts.
- The enhanced set substitutes other processing stages. Those substitutions are subjective enhancements, not faithful Dolby reproduction.

License/provenance: the repository describes its scripts/docs as MIT, but also states that derived audio assets carry Lenovo distribution terms. Do not copy its generated IRS or preset assets into BRASIL without a separate rights review.

Decision: use its documented pipeline and stage analysis as a second implementation/reference. Do not reuse Z16 presets on the T495.

### DSP runtime: EasyEffects

Repository: https://github.com/wwmm/easyeffects

EasyEffects is a maintained PipeWire effects application with convolver, equalizer, compressor, limiter and auto-volume plugins. It is a suitable optional interactive runtime for generated presets. It is not a DAX3 parser and does not itself supply Lenovo's device-specific tuning.

Decision: optional GUI/runtime path, not a mandatory system dependency until physical tests establish value. Avoid enabling EasyEffects and a separate PipeWire filter-chain simultaneously; that would double-process audio.

### DSP engine reference: JamesDSP for Linux

Repository: https://github.com/Audio4Linux/JDSP4Linux

This is a PipeWire/PulseAudio effects processor. It may be useful for comparing DSP capabilities and user-interface ideas, but it is not the preferred DAX3 XML converter.

Decision: research/reference only; do not install alongside EasyEffects by default.

### Acoustic measurement reference: linux-thinkpad-speaker-improvements

Repository: https://github.com/shuhaowu/linux-thinkpad-speaker-improvements

This project documents a measurement/impulse-response approach to improving ThinkPad speaker output. Its model-specific assets must not be treated as T495 calibration. The methodology may help validate the resulting T495 profile through repeatable measurements and listening comparisons.

Decision: use as a validation-method reference, not as a source of T495 presets.

### Other projects previously surfaced

- DA4Linux: the previously shared repository URL could not be verified as a publicly accessible GitHub repository during this audit (GitHub API returned 404). Do not make it a build dependency or claim verified compatibility until a working canonical repository URL and license are confirmed.
- OpenDolby, SpatialWire, PipeWireController, FxLinux and similar DSP tools remain exploratory. None is required for the first T495 proof of concept.

## Proposed BRASIL architecture

1. Hardware detection: require DMI identity `ThinkPad T495` and match the active ALSA/HDA codec/subsystem pair `10EC:0257` + `17AA:5125`. The read-only helper `scripts/blackstar-t495-dolby-detect.sh` checks both. This establishes eligibility only; it does not select or activate DSP.
2. Local source import: accept the matching Lenovo XML as a local input. Never fetch it automatically from Windows paths without the user's explicit action.
3. Conversion: run a pinned, reviewed version of speaker-tuning-to-easyeffects in an isolated, unprivileged process. Capture converter version, input SHA-256, diagnostics and generated output metadata.
4. Independent review: compare the generated output with the documented stages and, where feasible, generate a second reference result using the thinkpad-linux-audio pipeline. Differences must be explained; do not average or merge filters blindly.
5. Runtime: initially support one processing path at a time: EasyEffects preset OR PipeWire filter-chain. Provide a clear disable/rollback path.
6. Profiles: expose only modes that can be mapped from the T495 XML. Do not invent profile curves based solely on the Windows UI labels.
7. Safety: preserve headroom, validate filter/plugin availability before activation, avoid clipping, keep a clean bypass, and do not modify ALSA UCM, kernel parameters or codec verbs as part of this feature.
8. Privacy/licensing: vendor XML, generated FIR/IRS data and presets stay local by default. Public repository contains scripts, tests, documentation and metadata only unless redistribution is explicitly cleared.

## Implementation phases and acceptance criteria

### Phase A — source and parser validation

- [x] Obtain the exact T495 XML from the user-provided archive in the working environment.
- [x] Validate XML well-formedness for all five XML files in the archive.
- [x] Identify the device endpoint, profile names, sample rate, channel count and per-profile enable flags. Keep any source hash local; do not publish it if it can identify a proprietary file supplied privately.
- [ ] Inspect the full numerical transfer functions, FIR and dynamics/limiter mapping against converter output.
- [ ] Run the upstream converter in a temporary directory as a normal user. The current upstream revision reviewed is fd1a6c50a6e146f8644850d389a91317a8ce13f5; this is a review pin, not yet a tested BRASIL dependency.
- [x] Confirm the supplied filename encodes DEV_0257 and SUBSYS_17AA5125. Important: passing a file path directly selects that file; it does not independently prove that the running Linux machine has matching hardware. Hardware matching must be checked separately before activation.
- [ ] Inspect generated output schema and ensure no other device's tuning was selected.
- [ ] Document unsupported fields and conversion warnings.

### Phase B — reproducibility and automated tests

- [ ] Add sanitized fixture XML created specifically for tests; do not use Lenovo's proprietary XML as a public fixture.
- [ ] Test wrong codec/subsystem rejection.
- [ ] Test malformed XML, missing profiles, empty filter arrays and unsupported fields.
- [ ] Test deterministic conversion metadata and output structure.
- [ ] Validate all referenced LV2 plugins before writing or activating a PipeWire filter.
- [ ] Add a static check that prevents vendor XML, IRS, WAV, FLAC and generated proprietary presets from entering the repository accidentally.

### Phase C — physical T495 validation

- [ ] Confirm Linux codec and subsystem with alsa-info, lspci and /proc/asound.
- [ ] Record baseline playback with processing bypassed.
- [ ] Compare original Windows Dolby Music mode with Linux converted profile using the same lossless test material, volume and output route.
- [ ] Test every profile individually; verify clipping/headroom and audible artifacts.
- [ ] Measure CPU use, latency and xruns.
- [ ] Test internal speakers, headphones, HDMI and USB audio to ensure the tuning only attaches to the internal speaker sink.
- [ ] Verify suspend/resume and service restart behavior.
- [ ] Keep hardware validation marked pending until a real T495 report is supplied.

### Phase D — product integration

- [ ] Decide between EasyEffects and PipeWire filter-chain based on physical validation.
- [ ] Add a T495-specific opt-in installer/profile selector with dry-run and uninstall.
- [ ] Add KDE controls only after the underlying profile lifecycle is stable.
- [ ] Integrate optional dependencies in the laptop profile, not the universal desktop package set.
- [ ] Keep the Machinist/X99 profile independent.

## Current decision

Proceed with a documentation-first, opt-in T495 audio investigation. The first experiment is a no-write default-profile dry-run followed by a separate `--profile music` dry-run with the pinned upstream converter. An independent T495 report for the same codec/subsystem found audible problems with the generated preset, and upstream analysis identified a gain-rail/profile-selection hazard. The user's archive came from a differently named driver package, so its exact tuning values/default profile must be verified locally. Do not generate all profiles or install/activate any filter until both dry-run outputs are reviewed. No Dolby package, proprietary asset, audio filter or default audio-routing change is added to the ISO at this stage.

This feature is separate from the Machinist MR9A PRO audit PR. It must not alter or merge that PR.


## Inspection of the user-supplied archive

The supplied ZIP contains 572 archive entries, including 101 XML files. The exact device XML was independently parsed and has root element device_data and nine profile entries with these type values:

- dynamic
- movie
- music
- game
- voice
- personalize_user1
- personalize_user2
- personalize_user3
- off

The device XML contains per-profile DAX3 parameters including dialog enhancer, IEQ, graphic EQ, bass enhancer/extraction, regulator, virtualizer and audio-optimizer settings. Its audio-optimizer structure contains 20-band gain arrays for multiple channel labels. The presence of those fields does not mean every stage is enabled or populated with non-zero values; each profile's enable flags and values must be parsed individually.

The matching device XML was successfully parsed as XML during this audit. This is **not** yet a successful conversion by the upstream converter: that converter has not been executed against this archive in the current build environment. No EasyEffects preset or PipeWire configuration has been generated or installed.

The user-facing Dolby app displayed a 10-band graphic equalizer. This is a UI control and must not be confused with the separate 20-band arrays present in the device XML. Profile-stage flags in this document were re-parsed from the exact local XML and are recorded in the detailed findings below. They are source observations only, not approval of a Linux preset.

Archive contents:
- exact ALC257 / 17AA5125 device XML;
- Lenovo operator information;
- operator settings;
- Dolby default settings;
- a generic headphone tuning XML.

The archive also contains a generic headphone tuning XML. It is not evidence of a T495-specific headphone calibration. The device XML is the relevant source for the internal-speaker profile. Do not assume the generic headphone file belongs to the T495.

### Risk review against the exact recovered tuning

The original XML exposes a material headroom risk that must be resolved before any preset is accepted:

- The active `tuning-vlldp/audio-optimizer-bands` contains 20 left/right gains. Its largest raw entries are `192`; the converter's documented scale interprets these as +12.0 dB. This is a strongly non-flat correction, not a small EQ.
- The active `music` profile also declares `volmax-boost=144`; the converter interprets this as +9.0 dB. The XML itself does not specify a Linux-safe placement for that gain.
- In `tuning-vlldp/regulator-tuning`, `threshold_high` has special non-zero entries only in five of twenty bands (indices 4–8); the other high thresholds are 0 dBFS. `threshold_low` is a separate 20-band array and `isolated_band` marks five bands. These fields must be assessed together; counting only the exceptional `threshold_high` entries does not describe the whole limiter behavior or prove that arbitrary positive gain is safe.
- The upstream converter's report for the same exact hardware (ThinkPad T495, ALC257, subsystem 17AA:5125) describes tinny/robotic sound and clipping-like distortion. The reporter used the same Lenovo tuning XML family. This is directly relevant evidence, not a hardware validation of our own machine: [upstream issue #46](https://github.com/antoinecellerier/speaker-tuning-to-easyeffects/issues/46).

**Decision:** do not accept the converter's default `music` output or apply the +9 dB `volmax-boost` as-is. Do not enable the audio-optimizer curve and static loudness boost together until the converter's exact math, limiter placement, peak headroom and output attenuation have been independently reviewed. The first experimental candidate, if we proceed, must be generated offline with static loudness boost disabled and conservative pre-attenuation; it still requires measured playback and user listening on the T495. This document does not claim that such a candidate has been generated or tested.

The XML's `tuning-cp/audio-optimizer-enable=0` and `tuning-vlldp/audio-optimizer-enable=1` are separate layer flags. Do not collapse them into one generic switch. Likewise, `tuning-cp/regulator-speaker-dist-enable=0` and `tuning-vlldp/regulator-speaker-dist-enable=1` belong to different processing layers.


### Read-only numerical-array audit

The local audit helper now also emits the raw integer arrays for each profile's `tuning-vlldp/audio-optimizer-bands` (`gain_l`, `gain_r`) and `tuning-vlldp/regulator-tuning` (`threshold_high`, `threshold_low`, `isolated_band`). Present arrays must contain exactly 20 comma-separated integers; malformed values or unexpected lengths abort the audit. Missing arrays remain `null` and are not synthesized. Values are deliberately kept in source units: this report does not convert them to dB, merge DSP layers, normalize the curve, or generate a preset.


### Converter math clarification (pinned upstream revision)

Review of the pinned upstream parser (`fd1a6c50a6e146f8644850d389a91317a8ce13f5`) refines the interpretation of `volmax-boost`: the converter parses it as a loudness-maximiser ceiling above the volume-leveler's output target, with the fixed-point scale 1/16 dB. Thus `144` parses as +9 dB, but it is not necessarily inserted as a naked +9 dB output gain. The converter's current default `--volmax-slot input-gain` routes that gain before the per-band regulator; `--volmax-slot output-gain` selects the older post-regulator placement for A/B comparison. `--disable volmax` removes the stage. Neither placement is documented as Dolby's original Linux mapping by Lenovo, and the existence of a regulator does not prove that every boosted band is safely constrained.

The converter's documented chain is also important: the IEQ and audio-optimizer curves are combined into one FIR convolver; the per-band speaker regulator is a separate multiband-compressor stage; the volume leveler is a separate autogain stage; and a brickwall limiter is a final safety net. In the reviewed parser, the regulator reads both `threshold_high` and `threshold_low`, and also reads `isolated_band` for the coupled-bands mapping (enabled by default in this revision unless explicitly disabled). It additionally reads stress, distortion-slope and timbre-preservation fields; overdrive and relaxation are parsed for visibility but are not mapped to an LSP plugin parameter. This is more nuanced than treating only `threshold_high` as the limiter. These stages remain approximations of selected DAX blocks, not the original adaptive APO. Consequently, do not add the +9 dB and +12 dB figures as if they were a single scalar gain, and do not infer safety from the final limiter alone. A no-write `music` dry-run must be inspected with the actual local archive before any output is considered.

## Detailed T495 XML findings (local inspection)

The exact HDAUDIO_DEV_0257_SUBSYS_17AA5125_PCI_SUBSYS_512517AA.xml was parsed from the user-supplied archive. Its metadata identifies DAX 3, tuning version 50, dated 2019-02-13, and the DolbyAudioPremium SKU. The endpoint is internal_speaker, operating mode normal, 48,000 Hz, two channels. The pinned upstream converter's T495 issue #46 independently identifies this same codec/subsystem and matching XML filename in a Lenovo T495 report; that report is a valuable external cross-check, not proof that the exact archive/package revision is byte-identical.

The nine profiles are dynamic, movie, music, game, voice, personalize_user1, personalize_user2, personalize_user3 and off. The global constants include 20 frequency bands for the IEQ curves (balanced, detailed, warm) and separate 20-element arrays for graphic-EQ values. These are not the same control as the 10-band EQ shown in the Windows UI.

Profile flags confirmed by parsing the exact local XML (values below refer to the named XML sections, not inferred Linux DSP behavior):

- The XML declares `<default_profile value="music"/>`; this is verified locally, not borrowed from upstream issue #46.
- In `tuning-cp`, the `music` profile has IEQ enabled with `ieq_balanced`, volume-leveler enabled, regulator enabled, dialog enhancer disabled, surround decoder disabled, graphic equalizer disabled and bass enhancer disabled.
- In `tuning-vlldp`, `music` has audio optimizer enabled and `regulator-speaker-dist-enable` enabled. This is a separate control from `tuning-cp/regulator-enable`. The latter is enabled in all nine profiles, including `off`; therefore it must not be used as a synonym for active speaker-distortion protection.
- The `music` profile's `tuning-cp/volmax-boost` is `144`. Its scale and safe Linux headroom mapping are not established by this audit; do not convert it to a gain value or apply it directly.
- The `off` profile has audio optimizer and speaker-distortion protection disabled in `tuning-vlldp`, while the generic `tuning-cp/regulator-enable` flag remains set. This confirms why reporting only one generic “regulator” flag is misleading.
- The `graphic-equalizer-enable` element is the actual XML tag. It is not named `geq-enable`; the parser and tests now use the exact tag.
- The audio optimizer contains distinct 20-element left/right gain arrays under `tuning-vlldp`. These are not a plain graphic EQ and must not be applied as one.

The exact file reports DAX 3 / DolbyAudioPremium, tuning version 50, date 2019-02-13, internal_speaker/normal, 48 kHz and two channels. The declared default profile and the profile-stage flags above are now direct local observations. None of these observations proves that the proprietary processing stages can be reproduced by EasyEffects or PipeWire.
These flags are source observations, not proof that the Linux conversion will reproduce the Windows APO. The XML's presence of regulator, virtualizer, optimizer or multiband-related parameters does not prove the corresponding Linux stage is enabled or semantically equivalent.

## Reproducible local conversion procedure

This procedure deliberately starts with a no-write diagnostic. The T495 tuning has a documented gain-rail/profile-selection issue in upstream issue #46, so do not begin with `--all-profiles`, `--autoload`, or installation.

Run as an ordinary user. Keep the Lenovo XML outside the BRASIL checkout.

1. Confirm the live codec before treating the output as T495-specific:

```bash
grep -H -E '^(Codec:|Subsystem Id:)' /proc/asound/card*/codec#*
```

Proceed only when the relevant Realtek codec reports ALC257 / vendor 0x10ec device 0x0257 and subsystem 0x17aa5125. If the codec dump does not expose the subsystem, stop and collect `alsa-info.sh --no-upload` for manual review; do not infer a match from the laptop model name.

2. Fetch the reviewed upstream revision and create an isolated Python environment:

```bash
git clone https://github.com/antoinecellerier/speaker-tuning-to-easyeffects.git /tmp/blackstar-t495-converter
cd /tmp/blackstar-t495-converter
git checkout --detach fd1a6c50a6e146f8644850d389a91317a8ce13f5
python3 -m venv .venv
. .venv/bin/activate
python -m pip install numpy scipy
```

The converter's required runtime libraries are NumPy and SciPy; Rich/argcomplete are optional. Avoid installing its full development requirements file for this one-off diagnostic because it also includes test tooling.

3. List the XML endpoint/profile inventory:

```bash
python dolby_to_easyeffects.py "/absolute/path/to/HDAUDIO_DEV_0257_SUBSYS_17AA5125_PCI_SUBSYS_512517AA.xml" --list
```

4. Run a no-write dry-run using the converter's default profile first. This reveals which profile it selects and whether the actual local XML declares a different default:

```bash
python dolby_to_easyeffects.py "/absolute/path/to/HDAUDIO_DEV_0257_SUBSYS_17AA5125_PCI_SUBSYS_512517AA.xml" \
  --dry-run --skip-ee-check
```

Save the complete terminal output. If `music` is present, run a second diagnostic explicitly selecting it:

```bash
python dolby_to_easyeffects.py "/absolute/path/to/HDAUDIO_DEV_0257_SUBSYS_17AA5125_PCI_SUBSYS_512517AA.xml" \
  --profile music --dry-run --skip-ee-check
```

Stop if there are parse errors, unexpected profile selection, unexplained warnings, gain-rail/unprotected-band warnings, or output values that cannot be reconciled with the **local** XML. Review the reported AO curve, IEQ curve, regulator thresholds, volume boost, declared default profile and any stages marked approximated/not reproduced. Do not “fix” a warning by guessing a gain offset or disabling protection. The `music` run is a comparison because upstream issue #46 used it as the XML default; it is not assumed to be the local archive's default.

5. Only after both dry-runs are reviewed, generate a temporary, non-installed copy of the selected profile's voicings for structural inspection:

```bash
mkdir -p /tmp/blackstar-t495-output/presets /tmp/blackstar-t495-output/irs
python dolby_to_easyeffects.py "/absolute/path/to/HDAUDIO_DEV_0257_SUBSYS_17AA5125_PCI_SUBSYS_512517AA.xml" \
  --profile music --output-dir /tmp/blackstar-t495-output/presets \
  --irs-dir /tmp/blackstar-t495-output/irs --skip-ee-check
find /tmp/blackstar-t495-output -type f -printf '%P %s bytes\\n' | sort
```

This example creates the `music` profile's available IEQ voicings (normally Balanced, Detailed and Warm). If the local dry-run shows that `music` is not the intended profile, replace it with the profile selected for the controlled comparison. It writes only under `/tmp`; it does not enable autoload, install into EasyEffects, or change PipeWire. The converter's successful exit status is not acceptance. Inspect JSON schema, IRS integrity, filter stages, peak/headroom, and all diagnostics. Never activate these files before independent listening/clipping tests on the actual T495.

## Converter and alternate-pipeline comparison

The primary converter accepts a Dolby tuning XML as a positional input and parses its endpoint/profile data. Its discovery code can match a tuning filename against detected codec/subsystem identifiers, but supplying a path directly bypasses that discovery step; BRASIL must independently verify 10EC:0257 plus 17AA:5125 before any activation. Its documented EasyEffects path targets version 8.x and generates FIR/IRS data plus a preset; its PipeWire route has a separate plugin dependency set. The reviewed upstream branch head was fd1a6c50a6e146f8644850d389a91317a8ce13f5 (MIT license). No upstream code is vendored into BRASIL yet.

The ThinkPad-specific reference documents a generation path from Lenovo's driver package and supports locating DEV_0257 files by subsystem ID. However, its published assets are Z16 Gen 1 only. Its helper script's built-in known-ID list does not contain the T495 subsystem 17AA5125; therefore its helper's known-device message cannot validate this T495. The generic generator can search the extracted driver tree for SUBSYS_17AA5125, but the script clones the converter's moving default branch and its optional --install copies generated files directly into EasyEffects. Do not use that installation mode in BRASIL. For a reproducible comparison, pin both source revisions, generate into isolated temporary directories, and keep installation disabled.

Execution status: the source ZIP was available and inspected locally, but the current execution environment could not resolve github.com for cloning the converter repository. Consequently, neither converter has been run against the T495 XML, and no generated presets, IRS files, or PipeWire configuration are claimed. The upstream converter revision above is recorded for a later reproducible run; no network-dependent build step or proprietary asset was added to the ISO.


## Current detector implementation

The repository now contains `scripts/blackstar-t495-dolby-detect.sh`. Run it from the checkout with:

```bash
bash scripts/blackstar-t495-dolby-detect.sh
```

It requires the DMI product name/version to identify ThinkPad T495 and at least one readable ALSA HDA codec dump to report both Realtek vendor/device `10EC:0257` and subsystem `17AA:5125`. It is read-only and exits non-zero if either identity check fails or the codec inventory is unavailable. It does not inspect or import the proprietary XML, generate presets, install EasyEffects, start services, select an audio sink, or alter routing.

The helper is an eligibility gate only. Automatic profile selection and activation remain deliberately unimplemented until the exact local XML has been converted and reviewed, the generated chain passes headroom/clipping inspection, and physical T495 listening plus sink-isolation and rollback tests pass. A matching hardware ID must never cause DSP to turn on by itself at this stage.


### Local profile comparison: dynamic versus music

A second read-only comparison of the exact XML from the supplied archive found that the entire `tuning-vlldp` subtree is byte-for-byte equivalent after XML canonicalization in the `dynamic` and `music` profiles (and also in movie, game and the three personalization profiles). In particular, the 20-band left/right audio-optimizer arrays and all three regulator arrays are identical between local `dynamic` and `music`. This is a local source comparison, not a claim that the resulting sound is identical.

The meaningful differences between those two profiles are in `tuning-cp` and other DAX control blocks: `music` enables IEQ with `ieq_balanced`, while `dynamic` enables additional dialog-enhancer, surround-decoder and MI-steering controls. Those adaptive/steering controls are not fully represented by the static Linux conversion. The converter's default-first-profile behavior can therefore select a materially different processing mode from the XML's declared `music` default even though the speaker-correction arrays are shared.

The local XML also confirms that `music` is not simply a less aggressive speaker correction: its shared audio-optimizer and speaker-regulator data remain enabled. Choosing `music` avoids some of the extra dynamic-mode blocks, but it does **not** remove the +12 dB AO peaks, the +9 dB volmax parameter, or the need to inspect limiter/headroom behavior. Keep the explicit `--profile music --dry-run` comparison, and do not treat profile selection alone as a safety fix.


### Explicit headroom-review signal in the local auditor

The read-only auditor now reports each profile's raw audio-optimizer minimum/maximum, the raw `volmax-boost` value when present, and `headroom_review_required`. That flag is deliberately conservative: it becomes true when the audio-optimizer flag is not explicitly `0` (including absent or malformed/unknown values) and either a positive optimizer value or positive volmax value is present. Only an explicit disabled state suppresses the optimizer-based warning. This fail-closed behavior prevents an unrecognized XML flag from being mistaken for a safe bypass. It is a review gate, not a clipping prediction, a limiter simulation, or a dBFS measurement. The auditor does not infer safe attenuation from these source values and does not write or activate any DSP. Regression tests cover the positive optimizer/volmax case.
