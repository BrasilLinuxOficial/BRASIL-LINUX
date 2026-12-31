#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

for command in dpkg-deb sha256sum find gpg tr stat cmp python3; do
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
    brasil-xfce-branding
    brasil-t495-power
    brasil-t495-power-kde
    brasil-bluez-obex-policy
    brasil-linux-archive-keyring
    brasil-security-updates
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

[[ "$(find "$OUTPUT" -maxdepth 1 -type f -name 'brasil-*.deb' | wc -l)" -eq 8 ]]
[[ "$(wc -l <"$OUTPUT/SHA256SUMS")" -eq 8 ]]
(
    cd "$OUTPUT"
    sha256sum --check SHA256SUMS
)

# The package contains only the pinned public keyring at the standard keyring path.
OBEX_PACKAGES=("$OUTPUT"/brasil-bluez-obex-policy_*.deb)
[[ "${#OBEX_PACKAGES[@]}" -eq 1 && -s "${OBEX_PACKAGES[0]}" ]]
OBEX_ROOT="$TMP/obex-package"
dpkg-deb -x "${OBEX_PACKAGES[0]}" "$OBEX_ROOT"
OBEX_DEPENDS="$(dpkg-deb -f "${OBEX_PACKAGES[0]}" Depends)"
[[ "$OBEX_DEPENDS" == *"bluez-obexd (>= 5.82)"* && "$OBEX_DEPENDS" == *"systemd"* ]]
if printf '%s\\n' "$OBEX_DEPENDS" | grep -Eiq 'evolution-data-server|gnome|blueman'; then
    echo "A política OBEX não pode adicionar dependências de Evolution/GNOME." >&2
    exit 1
fi
grep -Fqx 'ExecStart=' "$OBEX_ROOT/usr/lib/systemd/user/obex.service.d/10-brasil-bluez-obex-policy.conf"
grep -Fqx 'ExecStart=/usr/libexec/brasil-bluez-obexd' "$OBEX_ROOT/usr/lib/systemd/user/obex.service.d/10-brasil-bluez-obex-policy.conf"
grep -Fq 'ge "5.88"' "$OBEX_ROOT/usr/libexec/brasil-bluez-obexd"
grep -Fq '"$OBEXD" -P pbap,irmc' "$OBEX_ROOT/usr/libexec/brasil-bluez-obexd"
grep -Fq 'systemctl --user daemon-reload' "$OBEX_ROOT/usr/libexec/brasil-bluez-obex-policy-refresh"
grep -Fq 'systemctl --user try-restart obex.service' "$OBEX_ROOT/usr/libexec/brasil-bluez-obex-policy-refresh"
KEYRING_PACKAGES=("$OUTPUT"/brasil-linux-archive-keyring_*.deb)
[[ "${#KEYRING_PACKAGES[@]}" -eq 1 && -s "${KEYRING_PACKAGES[0]}" ]]
KEYRING_ROOT="$TMP/keyring-root"
dpkg-deb -x "${KEYRING_PACKAGES[0]}" "$KEYRING_ROOT"
INSTALLED_KEYRING="$KEYRING_ROOT/usr/share/keyrings/brasil-linux-archive-keyring.gpg"
SOURCE_KEYRING="$ROOT/build/apt/brasil-linux-archive-keyring.gpg"
EXPECTED_FINGERPRINT="$(tr -d '[:space:]' <"$ROOT/build/apt/brasil-linux-archive-keyring.fingerprint")"
ACTUAL_FINGERPRINT="$(
    gpg --batch --show-keys --with-colons "$INSTALLED_KEYRING" |
        awk -F: '$1 == "fpr" { print toupper($10); exit }'
)"
[[ -s "$INSTALLED_KEYRING" ]]
[[ "$(stat -c '%a' "$INSTALLED_KEYRING")" == "644" ]]
cmp -s "$SOURCE_KEYRING" "$INSTALLED_KEYRING"
[[ "$ACTUAL_FINGERPRINT" == "$EXPECTED_FINGERPRINT" ]]

SECURITY_PACKAGES=("$OUTPUT"/brasil-security-updates_*.deb)
[[ "${#SECURITY_PACKAGES[@]}" -eq 1 && -s "${SECURITY_PACKAGES[0]}" ]]
SECURITY_DEPENDS="$(dpkg-deb -f "${SECURITY_PACKAGES[0]}" Depends)"
[[ "$SECURITY_DEPENDS" == *"unattended-upgrades (>= 2.12)"* ]]
[[ "$SECURITY_DEPENDS" == *"powermgmt-base"* && "$SECURITY_DEPENDS" == *"systemd"* ]]
SECURITY_ROOT="$TMP/security-root"
dpkg-deb -x "${SECURITY_PACKAGES[0]}" "$SECURITY_ROOT"
SECURITY_CONTROL="$TMP/security-control"
dpkg-deb -e "${SECURITY_PACKAGES[0]}" "$SECURITY_CONTROL"
[[ -x "$SECURITY_ROOT/usr/libexec/brasil-linux/configure-security-auto-updates" ]]
grep -Fq 'systemd-detect-virt --chroot' "$SECURITY_CONTROL/postinst"
grep -Fq -- '--installed-system' "$SECURITY_CONTROL/postinst"
grep -Fq '52brasil-unattended-upgrades' "$SECURITY_CONTROL/postrm"
grep -Fq '99brasil-security-updates-periodic' "$SECURITY_CONTROL/postrm"
grep -Fq 'Download-Upgradeable-Packages "0";' "$SECURITY_CONTROL/postrm"
grep -Fq '20auto-upgrades' "$SECURITY_CONTROL/postrm"

# A sidecar checksum must detect any package modification before publication.
CORRUPT="$TMP/corrupt"
cp -a "$OUTPUT" "$CORRUPT"
printf 'tamper\n' >>"$CORRUPT/brasil-release_"*.deb
if (cd "$CORRUPT" && sha256sum --check SHA256SUMS >/dev/null 2>&1); then
    echo "O teste aceitou um pacote alterado após a geração de SHA256SUMS." >&2
    exit 1
fi

echo "Construtor compartilhado: oito pacotes, chaveiro público, metadados Debian e checksums aprovados."
