#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
MAKEFILE="$ROOT/Makefile"
BUILDER="$ROOT/build/mint-27/build-iso.sh"

fail() {
    echo "ERRO: $*" >&2
    exit 1
}

[[ -s "$BUILDER" ]] || fail "Construtor oficial Mint 27 ausente."
grep -Fq 'build/mint-27/build-iso.sh' "$MAKEFILE" ||
    fail "make build não usa o construtor oficial Mint 27."
for variable in MINT_ISO MINT_CHECKSUMS MINT_CHECKSUMS_SIG MINT_SIGNING_KEY OUTPUT_ISO WORKDIR; do
    grep -Fq "$variable" "$MAKEFILE" ||
        fail "Entrada obrigatória de build ausente no Makefile: $variable"
done
if grep -Fq 'scripts/build-base-iso.sh' "$MAKEFILE"; then
    fail "O Makefile ainda referencia o construtor antigo."
fi

echo "Entrada local de build direcionada exclusivamente ao Linux Mint 27."
