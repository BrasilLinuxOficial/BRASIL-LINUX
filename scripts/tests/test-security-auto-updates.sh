#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$ROOT"

fail() {
    echo "ERRO: $*" >&2
    exit 1
}

for command in apt-config dpkg-query mktemp grep sha256sum bash; do
    command -v "$command" >/dev/null 2>&1 || fail "Comando ausente: $command"
done

BASE_MANIFEST="build/packages/base-live.list.chroot"
TARGET_MANIFEST="build/packages/target-common.list"
HELPER="scripts/configure-security-auto-updates.sh"
CALAMARES_SCRIPT="build/installer/security-updates.conf"
UNPACKFS="build/installer/unpackfs-profiles.conf"
PROFILE_CONFIG="scripts/configure-calamares-desktop-profiles.sh"
for file in "$BASE_MANIFEST" "$TARGET_MANIFEST" "$HELPER" "$CALAMARES_SCRIPT" "$UNPACKFS" "$PROFILE_CONFIG"; do
    [[ -s "$file" && ! -L "$file" ]] || fail "Arquivo de política de atualizações ausente: $file"
done
grep -Fxq 'unattended-upgrades' "$BASE_MANIFEST" ||
    fail "unattended-upgrades ausente do manifesto Live usado pelo Calamares."
grep -Fxq 'unattended-upgrades' "$TARGET_MANIFEST" ||
    fail "unattended-upgrades ausente do manifesto do sistema instalado."
grep -Fq 'configure-security-updates' "$CALAMARES_SCRIPT" ||
    fail "O Calamares não aplica a política ao sistema de destino."
grep -Fq 'shellprocess@configure-security-updates' "$PROFILE_CONFIG" ||
    fail "A etapa de política não está na sequência Calamares."
grep -Fq 'etc/calamares/modules/security-updates.conf' "$UNPACKFS" ||
    fail "A configuração shellprocess exclusiva do Live não é excluída do destino."
grep -Fq 'usr/local/libexec/brasil-linux/configure-security-updates' "$UNPACKFS" ||
    fail "O helper exclusivo do Live não é excluído do destino."

POLICY_WRITE_LINE="$(grep -n 'mv -f -- "$TEMP_POLICY" "$BRASIL_POLICY"' "$HELPER" | cut -d: -f1)"
ACTIVATION_WRITE_LINE="$(grep -n 'mv -f -- "$TEMP_AUTO" "$AUTO_UPGRADES"' "$HELPER" | cut -d: -f1)"
[[ -n "$POLICY_WRITE_LINE" && -n "$ACTIVATION_WRITE_LINE" && "$POLICY_WRITE_LINE" -lt "$ACTIVATION_WRITE_LINE" ]] ||
    fail "A política restritiva precisa ser gravada antes de ativar as atualizações periódicas."

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
TARGET="$TMP/target"
APT_DIR="$TARGET/etc/apt/apt.conf.d"
mkdir -p "$APT_DIR" "$TARGET/var/lib/dpkg"
cat >"$TARGET/var/lib/dpkg/status" <<'EOF'
Package: unattended-upgrades
Status: install ok installed
Architecture: all
Version: 2.12
Description: automated installation of security upgrades
Maintainer: Debian QA Group
EOF
cat >"$APT_DIR/50unattended-upgrades" <<'EOF'
Unattended-Upgrade::Allowed-Origins {
    "${distro_id}:${distro_codename}";
};
Unattended-Upgrade::Origins-Pattern {
    "origin=Debian,codename=${distro_codename},label=Debian";
    "origin=Debian,codename=${distro_codename},label=Debian-Security";
    "origin=Debian,codename=${distro_codename}-security,label=Debian-Security";
};
EOF

bash "$HELPER" "$TARGET"
AUTO_UPGRADES="$APT_DIR/20auto-upgrades"
BRASIL_POLICY="$APT_DIR/52brasil-unattended-upgrades"
[[ -s "$AUTO_UPGRADES" && ! -L "$AUTO_UPGRADES" ]] || fail "20auto-upgrades não foi criado no destino."
[[ -s "$BRASIL_POLICY" && ! -L "$BRASIL_POLICY" ]] || fail "52brasil-unattended-upgrades não foi criado no destino."
grep -Fq '#clear Unattended-Upgrade::Allowed-Origins;' "$BRASIL_POLICY" ||
    fail "A lista legada Allowed-Origins não foi limpa."
grep -Fq '#clear Unattended-Upgrade::Origins-Pattern;' "$BRASIL_POLICY" ||
    fail "A lista padrão Origins-Pattern não foi limpa."

MAIN="$TMP/apt-policy.conf"
{
    printf '#include "%s";\n' "$AUTO_UPGRADES"
    printf '#include "%s";\n' "$APT_DIR/50unattended-upgrades"
    printf '#include "%s";\n' "$BRASIL_POLICY"
} >"$MAIN"
apt-config -c "$MAIN" dump >"$TMP/apt-config.dump" ||
    fail "apt-config rejeitou a configuração combinada."
for expected in \
    'APT::Periodic::Update-Package-Lists "1";' \
    'APT::Periodic::Download-Upgradeable-Packages "0";' \
    'APT::Periodic::Unattended-Upgrade "1";' \
    'APT::Periodic::AutocleanInterval "7";' \
    'Unattended-Upgrade::Origins-Pattern:: "origin=Debian,codename=${distro_codename},label=Debian-Security";' \
    'Unattended-Upgrade::Origins-Pattern:: "origin=Debian,codename=${distro_codename}-security,label=Debian-Security";' \
    'Unattended-Upgrade::Automatic-Reboot "false";' \
    'Unattended-Upgrade::OnlyOnACPower "true";'; do
    grep -Fqx "$expected" "$TMP/apt-config.dump" || fail "Valor final de apt-config incorreto: $expected"
done
[[ "$(grep -Fc 'Unattended-Upgrade::Origins-Pattern:: "' "$TMP/apt-config.dump")" == "2" ]] ||
    fail "A política final contém origens adicionais."
if grep -Fq 'Unattended-Upgrade::Allowed-Origins::' "$TMP/apt-config.dump" ||
    grep -Eq 'Unattended-Upgrade::Origins-Pattern:: ".*label=Debian";' "$TMP/apt-config.dump"; then
    fail "Atualizações automáticas não podem abranger pacotes Debian Stable gerais."
fi
if grep -Eq 'Unattended-Upgrade::Automatic-Reboot "true";' "$TMP/apt-config.dump"; then
    fail "Reinicialização automática não pode ser ativada."
fi

FIRST_HASH="$(sha256sum "$AUTO_UPGRADES" "$BRASIL_POLICY")"
bash "$HELPER" "$TARGET"
SECOND_HASH="$(sha256sum "$AUTO_UPGRADES" "$BRASIL_POLICY")"
[[ "$FIRST_HASH" == "$SECOND_HASH" ]] || fail "A aplicação repetida da política não é idempotente."

OUTSIDE="$TMP/outside.conf"
printf 'preserve-me\n' >"$OUTSIDE"
rm -f "$BRASIL_POLICY"
ln -s "$OUTSIDE" "$BRASIL_POLICY"
if bash "$HELPER" "$TARGET" >/dev/null 2>&1; then
    fail "O helper aceitou um destino de configuração que é link simbólico."
fi
grep -Fqx 'preserve-me' "$OUTSIDE" || fail "A recusa de link simbólico não preservou o arquivo externo."

if [[ "${1:-}" == "--apt-simulate" ]]; then
    apt-get install --simulate --no-install-recommends unattended-upgrades
elif [[ "$#" -gt 0 ]]; then
    fail "Uso: $0 [--apt-simulate]"
fi

echo "Política de atualização automática: somente Debian Security, AC conectado, sem reboot automático, aplicada apenas pelo Calamares e idempotente."
