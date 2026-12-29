#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

for command in dpkg dpkg-deb grep sed sh; do
    command -v "$command" >/dev/null 2>&1 || {
        echo "Dependência ausente para o teste da política BlueZ OBEX: $command" >&2
        exit 1
    }
done

OUTPUT="$TMP/packages"
bash "$ROOT/scripts/build-brasil-packages.sh" "$OUTPUT" >/dev/null
PACKAGE="$(find "$OUTPUT" -maxdepth 1 -type f -name 'brasil-bluez-obex-policy_*.deb' -print -quit)"
[[ -n "$PACKAGE" && -s "$PACKAGE" ]]

[[ "$(dpkg-deb -f "$PACKAGE" Package)" == "brasil-bluez-obex-policy" ]]
[[ "$(dpkg-deb -f "$PACKAGE" Version)" == "1.0.0" ]]
[[ "$(dpkg-deb -f "$PACKAGE" Architecture)" == "all" ]]
dpkg-deb -f "$PACKAGE" Depends | grep -Fq 'bluez-obexd (>= 5.82)'

PACKAGE_ROOT="$TMP/package"
dpkg-deb -x "$PACKAGE" "$PACKAGE_ROOT"
UNIT_DROPIN="$PACKAGE_ROOT/usr/lib/systemd/user/obex.service.d/10-brasil-bluez-obex-policy.conf"
OBEX_WRAPPER="$PACKAGE_ROOT/usr/libexec/brasil-bluez-obexd"
REFRESH_HELPER="$PACKAGE_ROOT/usr/libexec/brasil-bluez-obex-policy-refresh"
AUTOSTART="$PACKAGE_ROOT/etc/xdg/autostart/brasil-bluez-obex-policy.desktop"

[[ -s "$UNIT_DROPIN" && -x "$OBEX_WRAPPER" && -x "$REFRESH_HELPER" && -s "$AUTOSTART" ]]
grep -Fqx 'ExecStart=' "$UNIT_DROPIN"
grep -Fqx 'ExecStart=/usr/libexec/brasil-bluez-obexd' "$UNIT_DROPIN"
grep -Fqx 'OnlyShowIn=XFCE;' "$AUTOSTART"
grep -Fqx 'NoDisplay=true' "$AUTOSTART"

# Exercise the wrapper against an isolated fake obexd executable and the real
# dpkg version comparator. Do not launch the host Bluetooth daemon.
FAKE_BIN="$TMP/fake-bin"
mkdir -p "$FAKE_BIN"
cat >"$FAKE_BIN/dpkg-query" <<'SH'
#!/bin/sh
case "$*" in
    *bluez-obexd*) printf '%s\n' "$BLUEZ_TEST_VERSION" ;;
    *brasil-bluez-obex-policy*) printf '%s\n' "$BRASIL_TEST_PACKAGE_VERSION" ;;
    *) exit 1 ;;
esac
SH
chmod 0755 "$FAKE_BIN/dpkg-query"
FAKE_OBEXD="$TMP/fake-obexd"
cat >"$FAKE_OBEXD" <<'SH'
#!/bin/sh
if [ "$#" -gt 0 ]; then
    printf '%s\n' "$*" >>"$OBEX_TEST_LOG"
fi
SH
chmod 0755 "$FAKE_OBEXD"
TEST_WRAPPER="$TMP/brasil-bluez-obexd"
sed "s|/usr/libexec/bluetooth/obexd|$FAKE_OBEXD|" "$OBEX_WRAPPER" >"$TEST_WRAPPER"
chmod 0755 "$TEST_WRAPPER"

OBEX_TEST_LOG="$TMP/obex-args.log"
: >"$OBEX_TEST_LOG"
PATH="$FAKE_BIN:$PATH" BLUEZ_TEST_VERSION="5.82-1.1" OBEX_TEST_LOG="$OBEX_TEST_LOG" "$TEST_WRAPPER"
grep -Fqx -- '-P pbap,irmc' "$OBEX_TEST_LOG"

: >"$OBEX_TEST_LOG"
PATH="$FAKE_BIN:$PATH" BLUEZ_TEST_VERSION="5.88-1~bpo13+1" OBEX_TEST_LOG="$OBEX_TEST_LOG" "$TEST_WRAPPER"
[[ ! -s "$OBEX_TEST_LOG" ]]

# Exercise one-time per-user manager reload and restart behaviour.
cat >"$FAKE_BIN/systemctl" <<'SH'
#!/bin/sh
printf '%s\n' "$*" >>"$SYSTEMCTL_TEST_LOG"
case "$*" in
    "--user daemon-reload") exit 0 ;;
    "--user is-active --quiet obex.service")
        [ "$OBEX_TEST_ACTIVE" = "true" ]
        exit
        ;;
    "--user try-restart obex.service") exit 0 ;;
    *) exit 2 ;;
esac
SH
chmod 0755 "$FAKE_BIN/systemctl"
HOME="$TMP/home"
STATE_HOME="$TMP/state"
mkdir -p "$HOME" "$STATE_HOME"
SYSTEMCTL_TEST_LOG="$TMP/systemctl.log"
: >"$SYSTEMCTL_TEST_LOG"

PATH="$FAKE_BIN:$PATH" \
    HOME="$HOME" XDG_STATE_HOME="$STATE_HOME" \
    BRASIL_TEST_PACKAGE_VERSION="1.0.0" BLUEZ_TEST_VERSION="5.82-1.1" \
    OBEX_TEST_ACTIVE="true" SYSTEMCTL_TEST_LOG="$SYSTEMCTL_TEST_LOG" \
    "$REFRESH_HELPER"

[[ "$(wc -l <"$SYSTEMCTL_TEST_LOG")" -eq 3 ]]
grep -Fqx -- '--user daemon-reload' "$SYSTEMCTL_TEST_LOG"
grep -Fqx -- '--user is-active --quiet obex.service' "$SYSTEMCTL_TEST_LOG"
grep -Fqx -- '--user try-restart obex.service' "$SYSTEMCTL_TEST_LOG"
[[ "$(cat "$STATE_HOME/brasil-linux/bluez-obex-policy-version")" == "1.0.0" ]]

# The same version must not restart the service again at the next login.
PATH="$FAKE_BIN:$PATH" \
    HOME="$HOME" XDG_STATE_HOME="$STATE_HOME" \
    BRASIL_TEST_PACKAGE_VERSION="1.0.0" BLUEZ_TEST_VERSION="5.82-1.1" \
    OBEX_TEST_ACTIVE="true" SYSTEMCTL_TEST_LOG="$SYSTEMCTL_TEST_LOG" \
    "$REFRESH_HELPER"
[[ "$(wc -l <"$SYSTEMCTL_TEST_LOG")" -eq 3 ]]

# A newer package version reloads the manager again but does not start an
# inactive OBEX service.
PATH="$FAKE_BIN:$PATH" \
    HOME="$HOME" XDG_STATE_HOME="$STATE_HOME" \
    BRASIL_TEST_PACKAGE_VERSION="1.0.1" BLUEZ_TEST_VERSION="5.82-1.1" \
    OBEX_TEST_ACTIVE="false" SYSTEMCTL_TEST_LOG="$SYSTEMCTL_TEST_LOG" \
    "$REFRESH_HELPER"
[[ "$(wc -l <"$SYSTEMCTL_TEST_LOG")" -eq 5 ]]
[[ "$(cat "$STATE_HOME/brasil-linux/bluez-obex-policy-version")" == "1.0.1" ]]

echo "Política OBEX: integração XFCE, fallback BlueZ vulnerável, restauração em 5.88+ e refresh de usuário aprovados."
