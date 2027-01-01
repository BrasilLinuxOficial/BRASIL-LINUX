#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

for command in dpkg-deb dpkg-divert curl; do
    command -v "$command" >/dev/null || {
        echo "Dependência ausente para testar brasil-release: $command" >&2
        exit 1
    }
done

OUTPUT="$TMP/packages"
bash "$ROOT/scripts/build-brasil-packages.sh" "$OUTPUT" >/dev/null
PACKAGE="$(find "$OUTPUT" -maxdepth 1 -type f -name 'brasil-release_*.deb' -print -quit)"
[[ -n "$PACKAGE" ]] || { echo "brasil-release não foi produzido." >&2; exit 1; }

[[ "$(dpkg-deb -f "$PACKAGE" Version)" == "1.0.5" ]]
DEPENDS="$(dpkg-deb -f "$PACKAGE" Depends)"
RECOMMENDS="$(dpkg-deb -f "$PACKAGE" Recommends)"
[[ -z "$RECOMMENDS" ]] || { echo "brasil-release não pode recomendar o workaround BlueZ removido da edição Mint." >&2; exit 1; }
[[ "$DEPENDS" == *"base-files"* ]]
[[ "$DEPENDS" == *"brasil-security-updates (>= 1.0.0)"* ]]
[[ "$DEPENDS" != *"linux-generic"* && "$DEPENDS" != *"linux-image-amd64"* ]] ||
    { echo "brasil-release não pode impor um metapacote de kernel." >&2; exit 1; }

CONTENT="$TMP/content"
dpkg-deb -x "$PACKAGE" "$CONTENT"
[[ -s "$CONTENT/usr/lib/os-release" ]]
[[ ! -e "$CONTENT/usr/sbin/brasil-kernel-migrate" ]]
[[ ! -e "$CONTENT/usr/lib/systemd/system/brasil-kernel-transition-cleanup.service" ]]
grep -Fqx 'ID=brasil' "$CONTENT/usr/lib/os-release"
grep -Fqx 'ID_LIKE="linuxmint ubuntu debian"' "$CONTENT/usr/lib/os-release"
grep -Fqx 'BRASIL_UPSTREAM_ID=linuxmint' "$CONTENT/usr/lib/os-release"
grep -Fqx 'BRASIL_UPSTREAM_CODENAME=adrien' "$CONTENT/usr/lib/os-release"
grep -Fqx 'BRASIL_BASE_ID=ubuntu' "$CONTENT/usr/lib/os-release"
grep -Fqx 'BRASIL_BASE_CODENAME=resolute' "$CONTENT/usr/lib/os-release"

# Exercise the os-release diversion against a disposable root, without touching
# the host and without installing or removing any kernel package.
TARGET="$TMP/root"
mkdir -p "$TARGET/usr/lib" "$TARGET/etc" "$TARGET/var/lib/dpkg"
cat >"$TARGET/usr/lib/os-release" <<'EOF_VENDOR'
NAME="Linux Mint"
ID=linuxmint
VERSION_ID="27"
EOF_VENDOR
ln -s ../usr/lib/os-release "$TARGET/etc/os-release"
DPKG_ROOT="$TARGET" sh "$ROOT/build/brasil-release/preinst" install
dpkg-divert --root="$TARGET" --list /usr/lib/os-release | grep -Fq \
    'diversion of /usr/lib/os-release to /usr/lib/os-release.debian by brasil-release'
install -m 0644 "$CONTENT/usr/lib/os-release" "$TARGET/usr/lib/os-release"
grep -Fqx 'ID=brasil' "$TARGET/usr/lib/os-release"
# dpkg removes the package-owned file before invoking postrm.
rm -f "$TARGET/usr/lib/os-release"
DPKG_ROOT="$TARGET" sh "$ROOT/build/brasil-release/postrm" remove
grep -Fqx 'ID=linuxmint' "$TARGET/usr/lib/os-release"
if dpkg-divert --root="$TARGET" --list /usr/lib/os-release | grep -q .; then
    echo "A diversion de os-release não foi removida." >&2
    exit 1
fi

echo "brasil-release Mint: identidade BRASIL preservada, sem dependência/migrador de kernel, diversion reversível."
