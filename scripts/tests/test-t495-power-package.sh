#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

for command in dpkg-deb grep; do
    command -v "$command" >/dev/null 2>&1 || {
        echo "Dependência ausente para o teste do pacote T495: $command" >&2
        exit 1
    }
done

PACKAGE_OUTPUT="$TMP/packages"
bash "$ROOT/scripts/build-brasil-packages.sh" "$PACKAGE_OUTPUT" >/dev/null
PACKAGE="$(find "$PACKAGE_OUTPUT" -maxdepth 1 -type f -name 'brasil-t495-power_*.deb' -print -quit)"
[[ -n "$PACKAGE" ]] || {
    echo "Pacote brasil-t495-power não foi produzido pelo construtor compartilhado." >&2
    exit 1
}
BASE_ROOT="$TMP/base-package"
dpkg-deb --raw-extract "$PACKAGE" "$BASE_ROOT"

[[ "$(dpkg-deb -f "$PACKAGE" Package)" == "brasil-t495-power" ]]
[[ "$(dpkg-deb -f "$PACKAGE" Architecture)" == "all" ]]
[[ "$(dpkg-deb -f "$PACKAGE" Version)" == "1.0.2" ]]
dpkg-deb -f "$PACKAGE" Depends | grep -Fq "power-profiles-daemon (>= 0.30)"
BASE_DEPENDS="$(dpkg-deb -f "$PACKAGE" Depends)"
if printf '%s\n' "$BASE_DEPENDS" | grep -Eiq 'plasma-workspace|kdialog'; then
    echo "O serviço T495 compartilhado não pode depender de componentes KDE." >&2
    exit 1
fi
dpkg-deb -c "$PACKAGE" | grep -Fq "./usr/libexec/brasil-t495-power"
dpkg-deb -c "$PACKAGE" | grep -Fq "./usr/lib/systemd/system/brasil-t495-amdgpu-dpm-default.service"
if dpkg-deb -c "$PACKAGE" | grep -Fq "./usr/share/applications/blackstar-t495-power.desktop"; then
    echo "O lançador KDE deve ficar em um pacote separado." >&2
    exit 1
fi

KDE_PACKAGE="$(find "$PACKAGE_OUTPUT" -maxdepth 1 -type f -name 'brasil-t495-power-kde_*.deb' -print -quit)"
[[ -s "$KDE_PACKAGE" ]]
KDE_ROOT="$TMP/kde-package"
dpkg-deb --raw-extract "$KDE_PACKAGE" "$KDE_ROOT"
[[ "$(dpkg-deb -f "$KDE_PACKAGE" Depends)" == *"plasma-workspace"* ]]
[[ "$(dpkg-deb -f "$KDE_PACKAGE" Depends)" == *"kdialog"* ]]
dpkg-deb -c "$KDE_PACKAGE" | grep -Fq "./usr/share/applications/blackstar-t495-power.desktop"

SERVICE="$BASE_ROOT/usr/lib/systemd/system/brasil-t495-amdgpu-dpm-default.service"
grep -Fq 'Wants=power-profiles-daemon.service' "$SERVICE"
grep -Fq 'After=power-profiles-daemon.service' "$SERVICE"
grep -Fq 'ConditionPathExists=!/var/lib/brasil-linux/t495-amdgpu-dpm-default-applied' "$SERVICE"
grep -Fq 'ExecStart=/usr/libexec/brasil-t495-power --enable-default-if-eligible' "$SERVICE"
grep -Fq 'WantedBy=graphical.target' "$SERVICE"
if grep -Fq 'WantedBy=multi-user.target' "$SERVICE"; then
    echo "O serviço T495 não pode ser iniciado por multi-user.target: isso cria ciclo com o After=multi-user.target do PPD." >&2
    exit 1
fi

grep -Fq 'Exec=/usr/libexec/brasil-t495-power' \
    "$KDE_ROOT/usr/share/applications/blackstar-t495-power.desktop"

# Exercise Debian's service-registration hooks using harmless test doubles.
FAKE_BIN="$TMP/fake-bin"
mkdir -p "$FAKE_BIN"
export T495_FAKE_SYSTEMD_LOG="$TMP/systemd-hooks.log"
cat >"$FAKE_BIN/deb-systemd-helper" <<'SH'
#!/bin/sh
printf 'helper %s\n' "$*" >>"$T495_FAKE_SYSTEMD_LOG"
SH
cat >"$FAKE_BIN/deb-systemd-invoke" <<'SH'
#!/bin/sh
printf 'invoke %s\n' "$*" >>"$T495_FAKE_SYSTEMD_LOG"
SH
chmod 0755 "$FAKE_BIN/deb-systemd-helper" "$FAKE_BIN/deb-systemd-invoke"

PATH="$FAKE_BIN:$PATH" sh "$PACKAGE_ROOT/DEBIAN/postinst" configure
PATH="$FAKE_BIN:$PATH" sh "$PACKAGE_ROOT/DEBIAN/prerm" remove
PATH="$FAKE_BIN:$PATH" sh "$PACKAGE_ROOT/DEBIAN/postrm" remove
PATH="$FAKE_BIN:$PATH" sh "$PACKAGE_ROOT/DEBIAN/postrm" purge

grep -Fq 'helper enable brasil-t495-amdgpu-dpm-default.service' "$T495_FAKE_SYSTEMD_LOG"
grep -Fq 'invoke start brasil-t495-amdgpu-dpm-default.service' "$T495_FAKE_SYSTEMD_LOG"
grep -Fq 'invoke stop brasil-t495-amdgpu-dpm-default.service' "$T495_FAKE_SYSTEMD_LOG"
grep -Fq 'helper disable brasil-t495-amdgpu-dpm-default.service' "$T495_FAKE_SYSTEMD_LOG"
grep -Fq 'helper purge brasil-t495-amdgpu-dpm-default.service' "$T495_FAKE_SYSTEMD_LOG"

echo "Pacotes T495: serviço compartilhado sem KDE e lançador KDE opcional aprovados."
