#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$ROOT"

fail() { echo "ERRO: $*" >&2; exit 1; }
for command in apt-config dpkg-query mktemp grep sha256sum bash; do
    command -v "$command" >/dev/null 2>&1 || fail "Comando ausente: $command"
done
if [[ "$EUID" -ne 0 ]]; then
    command -v sudo >/dev/null 2>&1 || fail "sudo ausente para testar o helper administrativo."
fi
run_helper() {
    if [[ "$EUID" -eq 0 ]]; then bash "$HELPER" "$@"; else sudo bash "$HELPER" "$@"; fi
}

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
HELPER="scripts/configure-security-auto-updates.sh"
CONTROL="build/brasil-security-updates/control"
POSTINST="build/brasil-security-updates/postinst"
POSTRM="build/brasil-security-updates/postrm"
BUILDER="scripts/build-brasil-packages.sh"
RELEASE_CONTROL="build/brasil-release/control"
RELEASE_POSTINST="build/brasil-release/postinst"
OS_RELEASE="build/brasil-release/os-release"

for file in "$HELPER" "$CONTROL" "$POSTINST" "$POSTRM" "$BUILDER" "$RELEASE_CONTROL" "$RELEASE_POSTINST" "$OS_RELEASE"; do
    [[ -s "$file" && ! -L "$file" ]] || fail "Arquivo obrigatório ausente: $file"
done
bash -n "$HELPER"
bash -n "$BUILDER"
sh -n "$POSTINST" "$POSTRM" "$RELEASE_POSTINST"

grep -Fq 'BRASIL_BASE_CODENAME:-}" == "resolute"' "$HELPER" ||
    fail "O helper não está limitado ao Ubuntu Resolute."
grep -Fq 'origin=Ubuntu,codename=resolute-security' "$HELPER" ||
    fail "A origem Ubuntu Security não está autorizada."
grep -Fq 'origin=UbuntuESMApps,codename=resolute-apps-security' "$HELPER" ||
    fail "A origem Ubuntu ESM Apps não está autorizada."
grep -Fq 'origin=UbuntuESM,codename=resolute-infra-security' "$HELPER" ||
    fail "A origem Ubuntu ESM Infra não está autorizada."
grep -Fq '#clear Unattended-Upgrade::Allowed-Origins;' "$HELPER" ||
    fail "Os Allowed-Origins padrões não são limpos."
grep -Fq '#clear Unattended-Upgrade::Origins-Pattern;' "$HELPER" ||
    fail "Os Origins-Pattern padrões não são limpos."
grep -Fq 'Unattended-Upgrade::Automatic-Reboot "false";' "$HELPER" ||
    fail "Reinicialização automática não está explicitamente desativada."
grep -Fq 'Unattended-Upgrade::OnlyOnACPower "true";' "$HELPER" ||
    fail "A política não exige alimentação AC."
grep -Fq 'brasil-kernel-migrate' "$BUILDER" && fail "O pacote Ubuntu/Mint ainda empacota o migrador de kernel Debian."
grep -Fq 'brasil-kernel-transition-cleanup.service' "$BUILDER" && fail "O pacote Ubuntu/Mint ainda instala o serviço de migração de kernel Debian."
grep -Fq 'BRASIL_UPSTREAM_ID=linuxmint' "$OS_RELEASE" ||
    fail "A identidade BRASIL não declara o upstream Linux Mint."
grep -Fq 'BRASIL_UPSTREAM_CODENAME=adrien' "$OS_RELEASE" ||
    fail "A identidade BRASIL não declara o codename Mint."

TARGET="$TMP/target"
APT_DIR="$TARGET/etc/apt/apt.conf.d"
mkdir -p "$APT_DIR" "$TARGET/var/lib/dpkg"
cat >"$TARGET/var/lib/dpkg/status" <<'EOF_STATUS'
Package: unattended-upgrades
Status: install ok installed
Architecture: all
Version: 2.12

Package: powermgmt-base
Status: install ok installed
Architecture: all
Version: 1.38
EOF_STATUS
cat >"$APT_DIR/50unattended-upgrades" <<'EOF_DEFAULTS'
Unattended-Upgrade::Allowed-Origins {
    "${distro_id}:${distro_codename}";
};
Unattended-Upgrade::Origins-Pattern {
    "origin=Ubuntu,codename=${distro_codename}";
};
EOF_DEFAULTS
cat >"$APT_DIR/20auto-upgrades" <<'EOF_LEGACY_AUTO'
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Download-Upgradeable-Packages "0";
APT::Periodic::Unattended-Upgrade "1";
APT::Periodic::AutocleanInterval "7";
EOF_LEGACY_AUTO
cat >"$APT_DIR/52brasil-unattended-upgrades" <<'EOF_LEGACY_POLICY'
# Clear Debian defaults before allowing only the signed Debian Security archives.
# Regular Stable updates and third-party repositories remain user-controlled.
#clear Unattended-Upgrade::Allowed-Origins;
#clear Unattended-Upgrade::Origins-Pattern;
Unattended-Upgrade::Origins-Pattern {
    "origin=Debian,codename=${distro_codename},label=Debian-Security";
    "origin=Debian,codename=${distro_codename}-security,label=Debian-Security";
};
Unattended-Upgrade::Automatic-Reboot "false";
Unattended-Upgrade::OnlyOnACPower "true";
EOF_LEGACY_POLICY

run_helper "$TARGET"
AUTO="$APT_DIR/99brasil-security-updates-periodic"
POLICY="$APT_DIR/52brasil-security-updates"
[[ -s "$AUTO" && -s "$POLICY" ]] || fail "Os arquivos de política BRASIL não foram criados."
[[ ! -e "$APT_DIR/20auto-upgrades" && ! -e "$APT_DIR/52brasil-unattended-upgrades" ]] ||
    fail "Arquivos legados idênticos não foram migrados."
DUMP="$TMP/effective.conf"
BOOTSTRAP="$TMP/bootstrap.conf"
EMPTY="$TMP/empty-parts"
MAIN="$TMP/main.conf"
mkdir -p "$EMPTY"
printf 'Dir::Etc::Parts "%s";\nDir::Etc::main "/dev/null";\n' "$EMPTY" >"$BOOTSTRAP"
{
    printf '#include "%s";\n' "$APT_DIR/50unattended-upgrades"
    printf '#include "%s";\n' "$POLICY"
    printf '#include "%s";\n' "$AUTO"
} >"$MAIN"
env APT_CONFIG="$BOOTSTRAP" apt-config -c "$MAIN" dump >"$DUMP" ||
    fail "apt-config rejeitou a política Ubuntu combinada."
for expected in \
    'Unattended-Upgrade::Origins-Pattern:: "origin=Ubuntu,codename=resolute-security";' \
    'Unattended-Upgrade::Origins-Pattern:: "origin=UbuntuESMApps,codename=resolute-apps-security";' \
    'Unattended-Upgrade::Origins-Pattern:: "origin=UbuntuESM,codename=resolute-infra-security";' \
    'Unattended-Upgrade::Automatic-Reboot "false";' \
    'Unattended-Upgrade::OnlyOnACPower "true";' \
    'APT::Periodic::Unattended-Upgrade "1";'; do
    grep -Fqx "$expected" "$DUMP" || fail "Configuração efetiva ausente ou incorreta: $expected"
done
[[ "$(grep -Fc 'Unattended-Upgrade::Origins-Pattern:: "' "$DUMP")" == "3" ]] ||
    fail "A configuração efetiva contém origens além das três origens de segurança."
if grep -Fq 'Unattended-Upgrade::Allowed-Origins::' "$DUMP"; then
    fail "Uma origem padrão ampla continuou autorizada."
fi
if grep -Eq 'Unattended-Upgrade::Origins-Pattern:: "origin=Ubuntu,codename=${distro_codename}";' "$DUMP"; then
    fail "A origem Ubuntu geral, sem sufixo security, continuou autorizada."
fi

FIRST="$(sha256sum "$AUTO" "$POLICY")"
run_helper "$TARGET"
SECOND="$(sha256sum "$AUTO" "$POLICY")"
[[ "$FIRST" == "$SECOND" ]] || fail "O helper não é idempotente."

CONFLICT="$TMP/conflict"
mkdir -p "$CONFLICT/etc/apt/apt.conf.d" "$CONFLICT/var/lib/dpkg"
cp "$TARGET/var/lib/dpkg/status" "$CONFLICT/var/lib/dpkg/status"
cp "$APT_DIR/50unattended-upgrades" "$CONFLICT/etc/apt/apt.conf.d/50unattended-upgrades"
cat >"$CONFLICT/etc/apt/apt.conf.d/99-local-origins.conf" <<'EOF_CONFLICT'
Unattended-Upgrade::Origins-Pattern {
    "origin=Ubuntu,codename=${distro_codename}";
};
EOF_CONFLICT
if run_helper "$CONFLICT" >/dev/null 2>&1; then
    fail "O helper aceitou uma origem Ubuntu geral definida localmente."
fi
[[ ! -e "$CONFLICT/etc/apt/apt.conf.d/99brasil-security-updates-periodic" ]] ||
    fail "A política periódica foi ativada apesar do conflito."

OUTSIDE="$TMP/outside.conf"
printf 'preserve-me\n' >"$OUTSIDE"
rm -f "$POLICY"
ln -s "$OUTSIDE" "$POLICY"
if run_helper "$TARGET" >/dev/null 2>&1; then
    fail "O helper aceitou um destino que é link simbólico."
fi
grep -Fqx 'preserve-me' "$OUTSIDE" || fail "O arquivo externo foi alterado."

echo "Política Ubuntu Resolute: origens Security/ESM restritas, sem reboot, somente em AC, idempotente e preservando conflitos/links."
