.PHONY: build

# Build only from an authenticated Linux Mint 27 Xfce ISO.
# Example:
# make build MINT_ISO=/path/linuxmint-27-xfce-64bit.iso \
#   MINT_CHECKSUMS=/path/sha256sum.txt \
#   MINT_CHECKSUMS_SIG=/path/sha256sum.txt.gpg \
#   MINT_SIGNING_KEY=/path/linuxmint-signing-key.asc \
#   OUTPUT_ISO=/path/BRASIL-LINUX-27-Xfce-amd64.iso \
#   WORKDIR=/path/brasil-mint-build

MINT_ISO ?=
MINT_CHECKSUMS ?=
MINT_CHECKSUMS_SIG ?=
MINT_SIGNING_KEY ?=
OUTPUT_ISO ?=
WORKDIR ?=

build:
	@test -n "$(MINT_ISO)" || { echo "ERRO: informe MINT_ISO." >&2; exit 2; }
	@test -n "$(MINT_CHECKSUMS)" || { echo "ERRO: informe MINT_CHECKSUMS." >&2; exit 2; }
	@test -n "$(MINT_CHECKSUMS_SIG)" || { echo "ERRO: informe MINT_CHECKSUMS_SIG." >&2; exit 2; }
	@test -n "$(MINT_SIGNING_KEY)" || { echo "ERRO: informe MINT_SIGNING_KEY." >&2; exit 2; }
	@test -n "$(OUTPUT_ISO)" || { echo "ERRO: informe OUTPUT_ISO." >&2; exit 2; }
	@test -n "$(WORKDIR)" || { echo "ERRO: informe WORKDIR." >&2; exit 2; }
	sudo bash build/mint-27/build-iso.sh "$(MINT_ISO)" "$(MINT_CHECKSUMS)" "$(MINT_CHECKSUMS_SIG)" "$(MINT_SIGNING_KEY)" "$(OUTPUT_ISO)" "$(WORKDIR)"
