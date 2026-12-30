#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

for command in apt-ftparchive apt-get apt-cache dpkg-deb gpg gpgv sha256sum gzip; do
    command -v "$command" >/dev/null || {
        echo "Dependência ausente para testar o repositório APT: $command" >&2
        exit 1
    }
done

GNUPGHOME="$TMP/gnupg"
mkdir -m 0700 "$GNUPGHOME"
export GNUPGHOME

gpg --batch --pinentry-mode loopback --passphrase "" \
    --quick-generate-key "BRASIL Linux APT repository test key" rsa3072 sign 1d >/dev/null 2>&1
FINGERPRINT="$(gpg --batch --with-colons --list-secret-keys |
    awk -F: '$1 == "fpr" { print toupper($10); exit }')"
[[ "$FINGERPRINT" =~ ^[A-F0-9]{40}$ ]] || {
    echo "Não foi possível obter a impressão digital da chave GPG temporária." >&2
    exit 1
}
PUBLIC_KEYRING="$TMP/brasil-linux-archive-keyring.gpg"
gpg --batch --output "$PUBLIC_KEYRING" --export "$FINGERPRINT"
[[ -s "$PUBLIC_KEYRING" ]]

PACKAGES="$TMP/packages"
KERNEL_PACKAGES="$TMP/kernel-packages"
REPOSITORY="$TMP/repository"
bash "$ROOT/scripts/build-brasil-packages.sh" "$PACKAGES" >/dev/null

make_dummy_kernel_package() {
    local name="$1"
    local version="$2"
    local architecture="$3"
    local depends="${4:-}"
    local package_root="$TMP/pkg-$name"
    mkdir -p "$package_root/DEBIAN" "$package_root/usr/share/doc/$name"
    {
        printf 'Package: %s\n' "$name"
        printf 'Version: %s\n' "$version"
        printf 'Architecture: %s\n' "$architecture"
        printf 'Maintainer: BRASIL Linux Test <test@example.invalid>\n'
        printf 'Description: Test package for the upstream kernel APT repository\n'
        if [[ -n "$depends" ]]; then
            printf 'Depends: %s\n' "$depends"
        fi
    } >"$package_root/DEBIAN/control"
    printf 'Test payload for %s\n' "$name" >"$package_root/usr/share/doc/$name/README"
    dpkg-deb --root-owner-group --build "$package_root" \
        "$KERNEL_PACKAGES/${name}_${version}_${architecture}.deb" >/dev/null
}

mkdir -p "$KERNEL_PACKAGES"
make_dummy_kernel_package "linux-image-6.18.71-brasil" "6.18.71-9" "amd64"
make_dummy_kernel_package "linux-headers-6.18.71-brasil" "6.18.71-9" "amd64"
make_dummy_kernel_package "linux-brasil-6.18" "6.18.71-9" "amd64" \
    "linux-image-6.18.71-brasil (= 6.18.71-9), linux-headers-6.18.71-brasil (= 6.18.71-9), brasil-linux-kernel-mok (= 1.1.4)"
make_dummy_kernel_package "brasil-linux-kernel-mok" "1.1.4" "all"
(
    cd "$KERNEL_PACKAGES"
    sha256sum ./*.deb >SHA256SUMS
)

bash "$ROOT/scripts/build-apt-repository.sh" \
    "$PACKAGES" "$REPOSITORY" "$PUBLIC_KEYRING" "$FINGERPRINT" "$KERNEL_PACKAGES"

DIST="$REPOSITORY/dists/trixie"
[[ -s "$DIST/InRelease" ]]
[[ -s "$DIST/Release" ]]
[[ -s "$DIST/Release.gpg" ]]
[[ -s "$DIST/main/binary-amd64/Packages" ]]
[[ -s "$DIST/main/binary-amd64/Packages.gz" ]]
[[ -s "$REPOSITORY/brasil-linux-archive-keyring.gpg" ]]
[[ -s "$REPOSITORY/index.html" ]]

gpgv --keyring "$REPOSITORY/brasil-linux-archive-keyring.gpg" "$DIST/InRelease"
gpgv --keyring "$REPOSITORY/brasil-linux-archive-keyring.gpg" \
    "$DIST/Release.gpg" "$DIST/Release"

for package_name in brasil-release brasil-wallpaper brasil-xfce-branding brasil-t495-power brasil-t495-power-kde brasil-bluez-obex-policy brasil-linux-archive-keyring \
    linux-image-6.18.71-brasil linux-headers-6.18.71-brasil linux-brasil-6.18 brasil-linux-kernel-mok; do
    grep -Fqx "Package: $package_name" "$DIST/main/binary-amd64/Packages"
done
grep -Fq 'Kernel upstream Linux 6.18 LTS: <code>6.18.71</code>' "$REPOSITORY/index.html"
grep -Fq 'sudo apt install linux-brasil-6.18' "$REPOSITORY/index.html"
for field in \
    "Origin: BRASIL Linux" \
    "Label: BRASIL Linux" \
    "Suite: trixie" \
    "Codename: trixie" \
    "Architectures: amd64" \
    "Components: main"; do
    grep -Fqx "$field" "$DIST/Release"
done

# Exercise APT's real trust and index validation using an isolated file:// source.
APT_ROOT="$TMP/apt"
APT_LISTS="$APT_ROOT/lists"
APT_CACHE="$TMP/apt-cache"
mkdir -p "$APT_LISTS/partial" "$APT_CACHE/archives/partial"
SOURCE_LIST="$TMP/sources.list"
cat >"$SOURCE_LIST" <<EOF
deb [arch=amd64 signed-by=$REPOSITORY/brasil-linux-archive-keyring.gpg] file:$REPOSITORY trixie main
EOF

write_apt_config() {
    local lists_dir="$1"
    local config_file="$2"
    cat >"$config_file" <<EOF
Dir::Etc::main "/dev/null";
Dir::Etc::parts "-";
Dir::Etc::sourcelist "$SOURCE_LIST";
Dir::Etc::sourceparts "-";
Dir::State::status "/var/lib/dpkg/status";
Dir::State::lists "$lists_dir";
Dir::Cache "$APT_CACHE";
Debug::NoLocking "true";
APT::Sandbox::User "root";
APT::Get::List-Cleanup "0";
APT::Get::AllowUnauthenticated "false";
Acquire::AllowInsecureRepositories "false";
Acquire::Languages "none";
EOF
}

APT_CONFIG="$TMP/apt.conf"
write_apt_config "$APT_LISTS" "$APT_CONFIG"
apt-get -c "$APT_CONFIG" update

for package_name in brasil-release brasil-wallpaper brasil-xfce-branding brasil-t495-power brasil-t495-power-kde brasil-bluez-obex-policy brasil-linux-archive-keyring \
    linux-image-6.18.71-brasil linux-headers-6.18.71-brasil linux-brasil-6.18 brasil-linux-kernel-mok; do
    package_metadata="$TMP/package-$package_name.txt"
    apt-cache -c "$APT_CONFIG" show "$package_name" >"$package_metadata"
    grep -Fqx "Package: $package_name" "$package_metadata"
done
KERNEL_METADATA="$TMP/linux-brasil-6.18-metadata.txt"
apt-cache -c "$APT_CONFIG" show linux-brasil-6.18 >"$KERNEL_METADATA"
grep -Fq 'Depends: linux-image-6.18.71-brasil (= 6.18.71-9), linux-headers-6.18.71-brasil (= 6.18.71-9), brasil-linux-kernel-mok (= 1.1.4)' "$KERNEL_METADATA"

# A changed index must fail APT's Release SHA256 verification.
printf 'tamper' >>"$DIST/main/binary-amd64/Packages.gz"
TAMPER_LISTS="$TMP/tampered-lists"
mkdir -p "$TAMPER_LISTS/partial"
TAMPER_CONFIG="$TMP/apt-tampered.conf"
write_apt_config "$TAMPER_LISTS" "$TAMPER_CONFIG"
if apt-get -c "$TAMPER_CONFIG" update >"$TMP/tampered-apt.log" 2>&1; then
    echo "APT aceitou um Packages alterado sem atualizar o Release assinado." >&2
    exit 1
fi
grep -Eiq 'hash sum mismatch|does not match|failed to fetch' "$TMP/tampered-apt.log" || {
    cat "$TMP/tampered-apt.log" >&2
    echo "A falha de integridade do índice não foi identificada pelo teste." >&2
    exit 1
}

# A public-key mismatch must be rejected before any package repository is published.
OTHER_KEYRING="$TMP/unrelated-keyring.gpg"
GNUPGHOME="$TMP/other-gnupg"
mkdir -m 0700 "$GNUPGHOME"
gpg --batch --homedir "$GNUPGHOME" --pinentry-mode loopback --passphrase "" \
    --quick-generate-key "Unrelated test key" rsa3072 sign 1d >/dev/null 2>&1
OTHER_FINGERPRINT="$(gpg --batch --homedir "$GNUPGHOME" --with-colons --list-secret-keys |
    awk -F: '$1 == "fpr" { print toupper($10); exit }')"
gpg --batch --homedir "$GNUPGHOME" --output "$OTHER_KEYRING" --export "$OTHER_FINGERPRINT"
if GNUPGHOME="$TMP/gnupg" bash "$ROOT/scripts/build-apt-repository.sh" \
    "$PACKAGES" "$TMP/rejected-repository" "$OTHER_KEYRING" "$FINGERPRINT" >/dev/null 2>&1; then
    echo "O construtor aceitou um chaveiro público de outra chave." >&2
    exit 1
fi

echo "Repositório APT: índices, Release, assinaturas GPG, apt-get update e rejeição de adulteração aprovados."
