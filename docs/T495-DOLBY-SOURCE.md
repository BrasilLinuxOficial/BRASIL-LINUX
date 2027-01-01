# T495 audio tuning source archive

The T495 tuning source used for local analysis is the Lenovo Realtek audio driver
package **R12AR18W**, version **6.0.9354.1**, for ThinkPad T495/T495s/X395.

## Official source

- Lenovo driver page: https://pcsupport.lenovo.com/ca/en/products/laptops-and-netbooks/thinkpad-t-series-laptops/thinkpad-t495-type-20nj-20nk/downloads/driver-list/component?name=Audio&id=3AA7F1C4-5B2A-453C-9CE2-B8FCDA8B69BA
- Installer filename: `r12ar18w.exe`
- Lenovo-published installer SHA-256: `4a5299794e2a7a5225a04aa128fd2cfdec7b8ee9b422d47fe320c22dd232d43c`
- Reported version: `6.0.9354.1`

The official Lenovo page identifies this package for ThinkPad T495 machine types
20NJ/20NK and lists the same version and checksum.

## Local extracted archive used for the audit

The user supplied an extracted ZIP for analysis. Its identity is recorded here
so future work can distinguish it from the original EXE:

- Filename: `r12ar18w-extraido.zip`
- Size: `142536838` bytes
- Entries: `572`
- ZIP integrity test: passed
- SHA-256: `3ad4a99613d1c4f646488d85d964d7723e148fabfc06b35e8fee6233fb04786f`

The XML used for the T495 ALC257 / Lenovo subsystem `17AA:5125` analysis is:

```text
code$GetExtractPath$/Source/ThirdParty/Dolby/ext_thinkpad_AIO_rtk_rs5_19h1_v5.204.651.25/HDAUDIO_DEV_0257_SUBSYS_17AA5125_PCI_SUBSYS_512517AA.xml
```

## Redistribution

The extracted package contains proprietary Lenovo/Realtek/Dolby binaries,
executables, catalogs and tuning data. The archive and proprietary payloads are
intentionally **not stored in this public repository**. Obtain the original
installer from Lenovo and verify its SHA-256 before extracting it locally.
Do not add the installer, extracted ZIP, DLLs, catalogs or vendor XML to this
repository or to the Brasil-Linux ISO without explicit redistribution rights.

This record is provenance and integrity metadata only. It does not grant a
license to redistribute vendor material and does not imply that Dolby DSP has
been reproduced on Linux.
