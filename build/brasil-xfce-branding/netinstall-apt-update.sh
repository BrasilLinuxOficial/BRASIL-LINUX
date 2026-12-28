#!/bin/sh
set -eu

MARKER="${BRASIL_NETINSTALL_APT_MARKER:-/var/lib/brasil-linux/netinstall-apt-updated}"
APT_GET="${BRASIL_NETINSTALL_APT_GET:-/usr/bin/apt-get}"

[ -x "$APT_GET" ] || {
    echo "ERRO: apt-get não está disponível no sistema de destino." >&2
    exit 1
}

if [ -s "$MARKER" ]; then
    exit 0
fi

# The Calamares netinstall module invokes pre-install for each package.
# This marker keeps the repository refresh to a single successful run.
"$APT_GET" -o Acquire::Retries=3 \
    -o Acquire::https::Timeout=30 \
    -o Acquire::http::Timeout=30 \
    update

MARKER_DIR="$(dirname "$MARKER")"
install -d -m 0755 "$MARKER_DIR"
TMP_MARKER="$(mktemp "$MARKER_DIR/.netinstall-apt-updated.XXXXXX")"
trap 'rm -f "$TMP_MARKER"' EXIT HUP INT TERM
printf '%s\n' "APT indexes refreshed for the optional BRASIL Linux Xfce installation." >"$TMP_MARKER"
chmod 0644 "$TMP_MARKER"
mv -f "$TMP_MARKER" "$MARKER"
trap - EXIT HUP INT TERM
