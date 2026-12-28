#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "\${BASH_SOURCE[0]}")/../.." && pwd)"
HELPER="$ROOT/scripts/cleanup-build-apt-diagnostics.sh"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

fail() {
    echo "ERRO: $*" >&2
    exit 1
}

[[ -s "$HELPER" ]] || fail "Helper de limpeza APT ausente."

# Remove only the temporary diagnostic hook and preserves normal APT config.
LIVE_ROOT="$WORK/live-root"
APT_CONF="$LIVE_ROOT/etc/apt/apt.conf.d"
mkdir -p "$APT_CONF"
cat >"$APT_CONF/90brasil-build-policy.conf" <<'EOF'
APT::Update::Post-Invoke-Success {
    "echo BRASIL_BINARY_APT_POLICY_BEGIN";
    "apt-get -s -V -o Debug::pkgProblemResolver=true dist-upgrade 2>&1 || true";
    "echo BRASIL_BINARY_APT_POLICY_END";
};
Debug::pkgPolicy "true";
EOF
cat >"$APT_CONF/50unrelated.conf" <<'EOF'
Acquire::Retries "3";
EOF

bash "$HELPER" "$LIVE_ROOT"
[[ ! -e "$APT_CONF/90brasil-build-policy.conf" ]] ||
    fail "Hook temporário de diagnóstico APT permaneceu no snapshot."
[[ -s "$APT_CONF/50unrelated.conf" ]] ||
    fail "Configuração APT não relacionada foi removida."
grep -Fq 'Acquire::Retries "3";' "$APT_CONF/50unrelated.conf" ||
    fail "Configuração APT não relacionada foi modificada."

# Cleanup is idempotent, including for snapshots where the hook was not added.
bash "$HELPER" "$LIVE_ROOT"

# Multiple marker-bearing files are ambiguous and must not be deleted.
DUPLICATE_ROOT="$WORK/duplicate-root"
DUPLICATE_CONF="$DUPLICATE_ROOT/etc/apt/apt.conf.d"
mkdir -p "$DUPLICATE_CONF"
for name in 90first.conf 91second.conf; do
    cat >"$DUPLICATE_CONF/$name" <<'EOF'
APT::Update::Post-Invoke-Success {
    "echo BRASIL_BINARY_APT_POLICY_BEGIN";
    "apt-get -s -V dist-upgrade 2>&1 || true";
};
EOF
done
if bash "$HELPER" "$DUPLICATE_ROOT"; then
    fail "Helper aceitou múltiplos hooks de diagnóstico ambíguos."
fi
[[ -s "$DUPLICATE_CONF/90first.conf" && -s "$DUPLICATE_CONF/91second.conf" ]] ||
    fail "Helper alterou arquivos após detectar hooks duplicados."

echo "Limpeza APT: hook de diagnóstico removido, configurações normais preservadas e duplicidades recusadas."
