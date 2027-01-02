#!/usr/bin/env bash
set -Eeuo pipefail

ROOTFS="${1:-}"
EXPECTED_FINGERPRINT="EB4C1BFD4F042F6DDDCCEC917721F63BD38B4796"
REPOSITORY_LINE="deb [arch=amd64 signed-by=/etc/apt/keyrings/google-chrome.gpg] https://dl.google.com/linux/chrome/deb/ stable main"

fail() {
    echo "ERRO: $*" >&2
    exit 1
}

[[ -n "$ROOTFS" && -d "$ROOTFS/etc/apt" ]] || fail "Informe o rootfs Mint/BRASIL."
ROOTFS="$(readlink -f "$ROOTFS")"
[[ "$ROOTFS" != "/" ]] || fail "Recuso alterar o sistema hospedeiro."

for command in curl gpg install awk grep; do
    command -v "$command" >/dev/null 2>&1 || fail "Comando ausente: $command"
done

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
export GNUPGHOME="$WORK/gnupg"
install -d -m 0700 "$GNUPGHOME"

curl --fail --location --retry 5 --retry-all-errors \
    --output "$WORK/linux_signing_key.pub" \
    https://dl.google.com/linux/linux_signing_key.pub

gpg --batch --import "$WORK/linux_signing_key.pub" >/dev/null 2>&1
FINGERPRINTS="$(gpg --batch --with-colons --fingerprint | awk -F: '$1 == "fpr" { print toupper($10) }')"
printf '%s\n' "$FINGERPRINTS" | grep -Fxq "$EXPECTED_FINGERPRINT" ||
    fail "Fingerprint primário do Google não corresponde ao valor aprovado."

gpg --batch --export "$EXPECTED_FINGERPRINT" > "$WORK/google-chrome.gpg"
[[ -s "$WORK/google-chrome.gpg" ]] || fail "Não foi possível exportar o keyring Google."
EXPORTED_FINGERPRINTS="$(gpg --batch --show-keys --with-colons "$WORK/google-chrome.gpg" | awk -F: '$1 == "fpr" { print toupper($10) }')"
printf '%s\n' "$EXPORTED_FINGERPRINTS" | grep -Fxq "$EXPECTED_FINGERPRINT" ||
    fail "O keyring exportado não contém o fingerprint aprovado."

SOURCE_FILE="$ROOTFS/etc/apt/sources.list.d/google-chrome.list"
if [[ -e "$SOURCE_FILE" ]] && [[ "$(cat "$SOURCE_FILE")" != "$REPOSITORY_LINE" ]]; then
    fail "Já existe uma fonte Google Chrome divergente; não será sobrescrita."
fi

install -d -m 0755 "$ROOTFS/etc/apt/keyrings" "$ROOTFS/etc/apt/sources.list.d"
install -m 0644 "$WORK/google-chrome.gpg" "$ROOTFS/etc/apt/keyrings/google-chrome.gpg"
printf '%s\n' "$REPOSITORY_LINE" > "$WORK/google-chrome.list"
install -m 0644 "$WORK/google-chrome.list" "$SOURCE_FILE"

echo "Repositório APT oficial Google Chrome configurado; o navegador não foi instalado."
