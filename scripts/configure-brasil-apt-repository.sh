#!/usr/bin/env bash
set -Eeuo pipefail

usage() {
    echo "Uso: $0 ROOTFS KEYRING_DEB" >&2
    exit 2
}
[[ $# -eq 2 ]] || usage
ROOTFS="$(realpath "$1")"
KEYRING_INPUT="$(realpath "$2")"
case "$KEYRING_INPUT" in "$ROOTFS"/*) KEYRING_DEB="$KEYRING_INPUT"; KEYRING_CHROOT_PATH="/${KEYRING_INPUT#"$ROOTFS"/}" ;; *) echo "ERRO: pacote keyring precisa estar dentro do rootfs." >&2; exit 1 ;; esac
[[ -d "$ROOTFS/etc/apt" && -f "$KEYRING_DEB" ]] || {
    echo "ERRO: rootfs ou pacote keyring inválido." >&2
    exit 1
}
[[ "$ROOTFS" != "/" ]] || {
    echo "ERRO: rootfs não pode ser /." >&2
    exit 1
}

EXPECTED_FINGERPRINT="14398DC44D7CB4070B427BD4CE20D4796A389E37"
KEYRING_PATH="/usr/share/keyrings/brasil-linux-archive-keyring.gpg"
SOURCE_PATH="$ROOTFS/etc/apt/sources.list.d/brasil-linux.sources"

ACTUAL_FINGERPRINT="$(
    dpkg-deb --fsys-tarfile "$KEYRING_DEB" |
        tar -xOf - ./usr/share/keyrings/brasil-linux-archive-keyring.gpg |
        gpg --batch --show-keys --with-colons 2>/dev/null |
        awk -F: '$1 == "fpr" { print toupper($10); exit }'
)"
[[ "$ACTUAL_FINGERPRINT" == "$EXPECTED_FINGERPRINT" ]] || {
    echo "ERRO: fingerprint do pacote keyring não corresponde à fingerprint oficial." >&2
    exit 1
}

install -d -m 0755 "$ROOTFS/etc/apt/sources.list.d"
cat > "$SOURCE_PATH" <<EOF
Types: deb
URIs: https://brasillinuxoficial.github.io/BRASIL-LINUX/
Suites: resolute
Components: main
Architectures: amd64
Signed-By: $KEYRING_PATH
EOF
chmod 0644 "$SOURCE_PATH"

chroot "$ROOTFS" dpkg -i "$KEYRING_CHROOT_PATH"
chroot "$ROOTFS" dpkg-query -W -f='${Status}' brasil-linux-archive-keyring |
    grep -qx 'install ok installed'
test -s "$ROOTFS$KEYRING_PATH"
grep -Fqx 'URIs: https://brasillinuxoficial.github.io/BRASIL-LINUX/' "$SOURCE_PATH"
grep -Fqx 'Suites: resolute' "$SOURCE_PATH"
grep -Fqx 'Components: main' "$SOURCE_PATH"
grep -Fqx "Signed-By: $KEYRING_PATH" "$SOURCE_PATH"
echo "Repositório APT oficial BRASIL Linux configurado com fingerprint $EXPECTED_FINGERPRINT."
