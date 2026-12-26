#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

for command in dpkg-deb sha256sum find; do
    command -v "$command" >/dev/null || {
        echo "Dependência ausente para o teste do construtor compartilhado: $command" >&2
        exit 1
    }
done

OUTPUT="$TMP/packages"
bash "$ROOT/scripts/build-brasil-packages.sh" "$OUTPUT" >/dev/null

packages=(
    brasil-release
    brasil-wallpaper
    brasil-t495-power
)
for package_name in "${packages[@]}"; do
    matches=("$OUTPUT/${package_name}_"*.deb)
    [[ "${#matches[@]}" -eq 1 && -s "${matches[0]}" ]] || {
        echo "Esperava exatamente um .deb válido para $package_name." >&2
        exit 1
    }

    package_file="${matches[0]}"
    control_file="$ROOT/build/$package_name/control"
    expected_version="$(awk -F ': ' '$1 == "Version" { print $2; exit }' "$control_file")"

    [[ "$(dpkg-deb -f "$package_file" Package)" == "$package_name" ]]
    [[ "$(dpkg-deb -f "$package_file" Version)" == "$expected_version" ]]
    [[ "$(dpkg-deb -f "$package_file" Architecture)" == "all" ]]
done

[[ "$(find "$OUTPUT" -maxdepth 1 -type f -name 'brasil-*.deb' | wc -l)" -eq 3 ]]
[[ "$(wc -l < "$OUTPUT/SHA256SUMS")" -eq 3 ]]
(
    cd "$OUTPUT"
    sha256sum --check SHA256SUMS
)

# A sidecar checksum must detect any package modification before publication.
CORRUPT="$TMP/corrupt"
cp -a "$OUTPUT" "$CORRUPT"
printf 'tamper\n' >>"$CORRUPT/brasil-release_"*.deb
if (cd "$CORRUPT" && sha256sum --check SHA256SUMS >/dev/null 2>&1); then
    echo "O teste aceitou um pacote alterado após a geração de SHA256SUMS." >&2
    exit 1
fi

echo "Construtor compartilhado: três pacotes, metadados Debian e checksums aprovados."
