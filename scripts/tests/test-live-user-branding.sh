#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
CONFIG="$ROOT/build/includes.chroot/etc/live/config.conf.d/10-brasil-linux-user.conf"
BUILDER="$ROOT/scripts/build-base-iso.sh"

[[ -s "$CONFIG" && ! -L "$CONFIG" ]]
grep -Fqx 'LIVE_USER_FULLNAME="BRASIL Linux"' "$CONFIG"
if grep -Eq '^[[:space:]]*LIVE_USERNAME=' "$CONFIG"; then
    echo "A identidade visual não deve renomear a conta temporária da sessão Live." >&2
    exit 1
fi

expected_install='install -D -m 0644 "$ROOT/build/includes.chroot/etc/live/config.conf.d/10-brasil-linux-user.conf" '
grep -Fq "$expected_install" "$BUILDER"
grep -Fq 'config/includes.chroot/etc/live/config.conf.d/10-brasil-linux-user.conf' "$BUILDER"
grep -Fq 'LIVE_USER_CONFIG="$LIVE_ROOT/etc/live/config.conf.d/10-brasil-linux-user.conf"' "$BUILDER"
grep -Fq 'grep -Fqx '''LIVE_USER_FULLNAME="BRASIL Linux"''' "$LIVE_USER_CONFIG"' "$BUILDER"

stage_install="$(grep -nF "$expected_install" "$BUILDER" | cut -d: -f1)"
stage_chroot="$(grep -n '^lb chroot$' "$BUILDER" | cut -d: -f1)"
stage_snapshot="$(grep -n '^lb binary_chroot$' "$BUILDER" | cut -d: -f1)"
[[ -n "$stage_install" && -n "$stage_chroot" && -n "$stage_snapshot" ]]
((stage_install < stage_chroot && stage_chroot < stage_snapshot))

echo "Conta temporária Live: nome público BRASIL Linux configurado por live-config sem alterar o username."
