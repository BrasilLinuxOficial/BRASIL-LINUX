#!/usr/bin/env bash
# Verify the official Linux Mint 27 Xfce ISO before deriving BRASIL-LINUX.
set -Eeuo pipefail

readonly EXPECTED_ISO='linuxmint-27-xfce-64bit.iso'
readonly EXPECTED_FINGERPRINT='27DEB15644C6B3CF3BD7D291300F846BA25BAE09'

usage() {
  echo "Uso: $0 <ISO> <sha256sum.txt> <sha256sum.txt.gpg> <linuxmint-signing-key.asc>" >&2
}

if [[ "$#" -ne 4 ]]; then usage; exit 2; fi
iso=$(realpath -- "$1")
sums=$(realpath -- "$2")
signature=$(realpath -- "$3")
keyfile=$(realpath -- "$4")
for file in "$iso" "$sums" "$signature" "$keyfile"; do
  [[ -f "$file" && -r "$file" ]] || { echo "Arquivo ausente/ilegível: $file" >&2; exit 2; }
done
[[ "$(basename -- "$iso")" == "$EXPECTED_ISO" ]] || {
  echo "ISO inesperada. Esperado: $EXPECTED_ISO" >&2; exit 2;
}
for cmd in gpg gpgv sha256sum awk; do
  command -v "$cmd" >/dev/null || { echo "Dependência ausente: $cmd" >&2; exit 2; }
done

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export GNUPGHOME="$work/gnupg"
install -d -m 0700 "$GNUPGHOME"

# Require exactly one primary key with the pinned fingerprint. Subkey
# fingerprints are allowed; the ISO guide publishes the primary fingerprint.
gpg --batch --with-colons --import-options show-only --import "$keyfile" \
  >"$work/key-info" 2>/dev/null
awk -F: '
  $1 == "pub" { pubs++; in_primary=1; next }
  $1 == "sub" { in_primary=0; next }
  $1 == "fpr" && in_primary { print toupper($10); primary_fprs++; in_primary=0 }
  END { if (pubs != 1 || primary_fprs != 1) exit 1 }
' "$work/key-info" >"$work/primary-fingerprint" || {
  echo "O arquivo precisa conter exatamente uma chave primária OpenPGP válida." >&2
  exit 1
}
primary_fingerprint=$(<"$work/primary-fingerprint")
if [[ "$primary_fingerprint" != "$EXPECTED_FINGERPRINT" ]]; then
  echo "Fingerprint da chave não corresponde à chave oficial fixada." >&2
  echo "Recebido: $primary_fingerprint" >&2
  exit 1
fi

gpg --batch --import "$keyfile" >/dev/null 2>&1
keyring="$work/mint-signing-keyring.gpg"
gpg --batch --export "$EXPECTED_FINGERPRINT" > "$keyring"
[[ -s "$keyring" ]] || { echo 'Não foi possível exportar a chave verificada.' >&2; exit 1; }

echo '1/3 Verificando assinatura GPG dos checksums...'
gpgv --keyring "$keyring" "$signature" "$sums"

matches=$(awk -v name="$EXPECTED_ISO" '$2 == name || $2 == "*" name {print}' "$sums")
[[ -n "$matches" ]] || { echo "Checksum de $EXPECTED_ISO não encontrado." >&2; exit 1; }
[[ "$(printf '%s\n' "$matches" | wc -l)" -eq 1 ]] || { echo 'Há entradas duplicadas para a ISO.' >&2; exit 1; }
printf '%s\n' "$matches" > "$work/iso.sha256"

echo '2/3 Verificando SHA-256 da ISO...'
(cd "$(dirname -- "$iso")" && sha256sum --check "$work/iso.sha256")

echo '3/3 Verificação concluída.'
echo "ISO autenticada: $iso"
echo "Fingerprint: $EXPECTED_FINGERPRINT"
