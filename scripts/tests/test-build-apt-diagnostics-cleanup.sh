#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
HELPER="$ROOT/scripts/cleanup-build-apt-diagnostics.sh"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

fail() {
    echo "ERRO: $*" >&2
    exit 1
}

[[ -s "$HELPER" ]] || fail "Helper de limpeza APT ausente."
bash -n "$HELPER"

write_hook() {
    local path="$1"
    cat >"$path" <<'HOOK'
APT::Update::Post-Invoke-Success {
    "echo BRASIL_BINARY_APT_POLICY_BEGIN";
    "apt-get -s -V -o Debug::pkgProblemResolver=true dist-upgrade 2>&1 || true";
    "echo BRASIL_BINARY_APT_POLICY_END";
};
Debug::pkgPolicy "true";
HOOK
}

# Remove only the temporary diagnostic hook and preserves normal APT config.
LIVE_ROOT="$WORK/live-root"
APT_CONF="$LIVE_ROOT/etc/apt/apt.conf.d"
mkdir -p "$APT_CONF"
write_hook "$APT_CONF/90brasil-build-policy.conf"
cat >"$APT_CONF/50unrelated.conf" <<'EOF2'
Acquire::Retries "3";
EOF2

bash "$HELPER" --live-root "$LIVE_ROOT"
[[ ! -e "$APT_CONF/90brasil-build-policy.conf" ]] ||
    fail "Hook temporário de diagnóstico APT permaneceu no snapshot."
[[ -s "$APT_CONF/50unrelated.conf" ]] ||
    fail "Configuração APT não relacionada foi removida."
grep -Fq 'Acquire::Retries "3";' "$APT_CONF/50unrelated.conf" ||
    fail "Configuração APT não relacionada foi modificada."

# Cleanup is idempotent, including for snapshots where the hook was not added.
bash "$HELPER" --live-root "$LIVE_ROOT"

# Refuse to remove marker-bearing files without all expected hook signatures.
INVALID_ROOT="$WORK/invalid-root"
INVALID_CONF="$INVALID_ROOT/etc/apt/apt.conf.d"
mkdir -p "$INVALID_CONF"
printf '%s\n' 'BRASIL_BINARY_APT_POLICY_BEGIN' 'Acquire::Retries "5";' >"$INVALID_CONF/90not-the-hook.conf"
if bash "$HELPER" --live-root "$INVALID_ROOT"; then
    fail "Helper aceitou um arquivo com marcador, mas sem o hook APT esperado."
fi
[[ -s "$INVALID_CONF/90not-the-hook.conf" ]] ||
    fail "Helper removeu um arquivo APT cuja identidade não foi confirmada."

# Multiple marker-bearing files are ambiguous and must not be deleted.
DUPLICATE_ROOT="$WORK/duplicate-root"
DUPLICATE_CONF="$DUPLICATE_ROOT/etc/apt/apt.conf.d"
mkdir -p "$DUPLICATE_CONF"
write_hook "$DUPLICATE_CONF/90first.conf"
write_hook "$DUPLICATE_CONF/91second.conf"
if bash "$HELPER" --live-root "$DUPLICATE_ROOT"; then
    fail "Helper aceitou múltiplos hooks de diagnóstico ambíguos."
fi
[[ -s "$DUPLICATE_CONF/90first.conf" && -s "$DUPLICATE_CONF/91second.conf" ]] ||
    fail "Helper alterou arquivos após detectar hooks duplicados."

# A scan failure must stop cleanup without mutating the APT configuration.
SCAN_FAILURE_ROOT="$WORK/scan-failure-root"
SCAN_FAILURE_CONF="$SCAN_FAILURE_ROOT/etc/apt/apt.conf.d"
FAKE_BIN="$WORK/fake-bin"
mkdir -p "$SCAN_FAILURE_CONF" "$FAKE_BIN"
write_hook "$SCAN_FAILURE_CONF/90brasil-build-policy.conf"
cat >"$FAKE_BIN/find" <<'FIND'
#!/bin/sh
exit 2
FIND
chmod 0755 "$FAKE_BIN/find"
if PATH="$FAKE_BIN:$PATH" bash "$HELPER" --live-root "$SCAN_FAILURE_ROOT"; then
    fail "Helper ignorou uma falha ao examinar os arquivos APT."
fi
[[ -s "$SCAN_FAILURE_CONF/90brasil-build-policy.conf" ]] ||
    fail "Helper removeu o hook apesar de não conseguir examinar todos os arquivos."

# Test the same cleanup helper against a staged installed system.
SYSTEM_ROOT="$WORK/system-root"
SYSTEM_CONF="$SYSTEM_ROOT/etc/apt/apt.conf.d"
mkdir -p "$SYSTEM_CONF"
write_hook "$SYSTEM_CONF/90brasil-build-policy.conf"
cat >"$SYSTEM_CONF/50unrelated.conf" <<'EOF3'
Acquire::Retries "5";
EOF3
bash "$HELPER" --system-root "$SYSTEM_ROOT"
[[ ! -e "$SYSTEM_CONF/90brasil-build-policy.conf" ]] ||
    fail "A limpeza no contexto de upgrade deixou o hook instalado."
grep -Fq 'Acquire::Retries "5";' "$SYSTEM_CONF/50unrelated.conf" ||
    fail "A limpeza no contexto de upgrade alterou configuração APT não relacionada."
# The helper must never accept the host filesystem root as its target.
if bash "$HELPER" --live-root / >/dev/null 2>&1; then
    fail "Helper aceitou / como raiz live e poderia tocar na configuração APT do host."
fi

echo "Limpeza APT: hook removido, configurações normais preservadas, casos ambíguos/erros recusados e raiz protegida."
