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
if [[ "$EUID" -ne 0 ]]; then
    command -v sudo >/dev/null 2>&1 || fail "sudo ausente para testar o helper administrativo."
fi

run_security_helper() {
    if [[ "$EUID" -eq 0 ]]; then
        bash "$HELPER" "$@"
    else
        sudo bash "$HELPER" "$@"
    fi
}

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

BASE_MANIFEST="build/packages/base-live.list.chroot"
TARGET_MANIFEST="build/packages/target-common.list"
PACKAGE_CONTROL="build/brasil-security-updates/control"
LIVE_APT_POLICY="build/includes.chroot/etc/apt/apt.conf.d/99brasil-live-disable-apt-periodic"
PACKAGE_POSTINST="build/brasil-security-updates/postinst"
PACKAGE_POSTRM="build/brasil-security-updates/postrm"
HELPER="scripts/configure-security-auto-updates.sh"
CALAMARES_SCRIPT="build/installer/security-updates.conf"
UNPACKFS="build/installer/unpackfs-profiles.conf"
PROFILE_CONFIG="scripts/configure-calamares-desktop-profiles.sh"
for file in "$BASE_MANIFEST" "$TARGET_MANIFEST" "$HELPER" "$CALAMARES_SCRIPT" "$UNPACKFS" "$PROFILE_CONFIG" "$PACKAGE_CONTROL" "$PACKAGE_POSTINST" "$PACKAGE_POSTRM" "$LIVE_APT_POLICY"; do
    [[ -s "$file" && ! -L "$file" ]] || fail "Arquivo de política de atualizações ausente: $file"
done
grep -Fxq 'unattended-upgrades' "$BASE_MANIFEST" ||
    fail "unattended-upgrades ausente do manifesto Live usado pelo Calamares."
grep -Fxq 'powermgmt-base' "$BASE_MANIFEST" ||
    fail "powermgmt-base ausente do manifesto Live."
for disabled in \
    'APT::Periodic::Update-Package-Lists "0";' \
    'APT::Periodic::Download-Upgradeable-Packages "0";' \
    'APT::Periodic::Unattended-Upgrade "0";' \
    'APT::Periodic::AutocleanInterval "0";'; do
    grep -Fqx "$disabled" "$LIVE_APT_POLICY" ||
        fail "A sessão Live precisa manter APT periódico desativado: $disabled"
done
LIVE_APT_CONFIG="$TMP/live-apt.conf"
cat >"$LIVE_APT_CONFIG" <<EOF_LIVE_APT
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Download-Upgradeable-Packages "1";
APT::Periodic::Unattended-Upgrade "1";
APT::Periodic::AutocleanInterval "7";
#include "$LIVE_APT_POLICY";
EOF_LIVE_APT
for setting in Update-Package-Lists Download-Upgradeable-Packages Unattended-Upgrade AutocleanInterval; do
    LIVE_PERIODIC_VALUE="$(apt-config -c "$LIVE_APT_CONFIG" shell BRASIL_LIVE_APT "APT::Periodic::$setting")"
    [[ "$LIVE_PERIODIC_VALUE" == "BRASIL_LIVE_APT='0'" ]] ||
        fail "A configuração final do Live deixou APT periódico habilitado: $setting=$LIVE_PERIODIC_VALUE"
done
LIVE_APT_POLICY_DECLARATION_LINE="$(grep -n '^LIVE_APT_DISABLE_POLICY=' "$ROOT/scripts/build-base-iso.sh" | head -n 1 | cut -d: -f1)"
LIVE_APT_POLICY_FIRST_USE_LINE="$(grep -n '\$LIVE_APT_DISABLE_POLICY' "$ROOT/scripts/build-base-iso.sh" | head -n 1 | cut -d: -f1)"
[[ -n "$LIVE_APT_POLICY_DECLARATION_LINE" && -n "$LIVE_APT_POLICY_FIRST_USE_LINE" &&
    "$LIVE_APT_POLICY_DECLARATION_LINE" -lt "$LIVE_APT_POLICY_FIRST_USE_LINE" ]] ||
    fail "LIVE_APT_DISABLE_POLICY precisa ser declarada antes da primeira utilização."

grep -Fq '99brasil-live-disable-apt-periodic' "$ROOT/scripts/build-base-iso.sh" ||
    fail "A política temporária APT não foi instalada na sessão Live."
grep -Fq 'etc/apt/apt.conf.d/99brasil-live-disable-apt-periodic' "$UNPACKFS" ||
    fail "O override Live precisa ser excluído do sistema instalado."
grep -Fxq 'unattended-upgrades' "$TARGET_MANIFEST" ||
    fail "unattended-upgrades ausente do manifesto do sistema instalado."
grep -Fxq 'powermgmt-base' "$TARGET_MANIFEST" ||
    fail "powermgmt-base ausente do manifesto do sistema instalado."
grep -Fxq 'brasil-security-updates' "$TARGET_MANIFEST" ||
    fail "Pacote APT de política de segurança ausente do manifesto do sistema instalado."
grep -Fq 'powermgmt-base' "$PACKAGE_CONTROL" ||
    fail "O pacote precisa depender do comando Debian on_ac_power."
grep -Fq 'systemd-detect-virt --chroot' "$PACKAGE_POSTINST" ||
    fail "O postinst deve ignorar o chroot temporário de live-build."
grep -Fq -- '--installed-system' "$PACKAGE_POSTINST" ||
    fail "O postinst deve aplicar a política somente na instalação real."
grep -Fq 'configure-security-auto-updates "${ROOT}"' "$CALAMARES_SCRIPT" ||
    fail "O Calamares não aplica a política ao sistema de destino."
grep -Fq 'shellprocess@configure-security-updates' "$PROFILE_CONFIG" ||
    fail "A etapa de política não está na sequência Calamares."
grep -Fq 'etc/calamares/modules/security-updates.conf' "$UNPACKFS" ||
    fail "A configuração shellprocess exclusiva do Live não é excluída do destino."
if grep -Fq 'usr/libexec/brasil-linux/configure-security-auto-updates' "$UNPACKFS"; then
    fail "O helper fornecido pelo pacote deve permanecer no sistema instalado."
fi
grep -Fxq 'brasil-security-updates' "$TARGET_MANIFEST" ||
    fail "O pacote APT de segurança está ausente do sistema instalado."

POLICY_WRITE_LINE="$(grep -n 'mv -f -- "$TEMP_POLICY" "$BRASIL_POLICY"' "$HELPER" | cut -d: -f1)"
ACTIVATION_WRITE_LINE="$(grep -n 'mv -f -- "$TEMP_AUTO" "$AUTO_UPGRADES"' "$HELPER" | cut -d: -f1)"
[[ -n "$POLICY_WRITE_LINE" && -n "$ACTIVATION_WRITE_LINE" && "$POLICY_WRITE_LINE" -lt "$ACTIVATION_WRITE_LINE" ]] ||
    fail "A política restritiva precisa ser gravada antes de ativar as atualizações periódicas."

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

Package: powermgmt-base
Status: install ok installed
Architecture: all
Version: 1.38
Description: power management base utilities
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

run_security_helper "$TARGET"
AUTO_UPGRADES="$APT_DIR/99brasil-security-updates-periodic"
BRASIL_POLICY="$APT_DIR/52brasil-security-updates"
[[ -s "$AUTO_UPGRADES" && ! -L "$AUTO_UPGRADES" ]] || fail "99brasil-security-updates-periodic não foi criado no destino."
[[ -s "$BRASIL_POLICY" && ! -L "$BRASIL_POLICY" ]] || fail "52brasil-security-updates não foi criado no destino."
[[ ! -e "$APT_DIR/20auto-upgrades" && ! -L "$APT_DIR/20auto-upgrades" ]] || fail "O arquivo antigo 20auto-upgrades ainda não foi migrado."
[[ ! -e "$APT_DIR/52brasil-unattended-upgrades" && ! -L "$APT_DIR/52brasil-unattended-upgrades" ]] || fail "A política BRASIL legada ainda não foi migrada."
grep -Fq '#clear Unattended-Upgrade::Allowed-Origins;' "$BRASIL_POLICY" ||
    fail "A lista legada Allowed-Origins não foi limpa."
grep -Fq '#clear Unattended-Upgrade::Origins-Pattern;' "$BRASIL_POLICY" ||
    fail "A lista padrão Origins-Pattern não foi limpa."

MAIN="$TMP/apt-policy.conf"
TEST_APT_PARTS="$TMP/empty-apt-parts"
TEST_APT_BOOTSTRAP="$TMP/apt-bootstrap.conf"
mkdir -p "$TEST_APT_PARTS"
printf 'Dir::Etc::Parts "%s";\nDir::Etc::main "/dev/null";\n' "$TEST_APT_PARTS" >"$TEST_APT_BOOTSTRAP"
{
    printf '#include "%s";\n' "$AUTO_UPGRADES"
    printf '#include "%s";\n' "$APT_DIR/50unattended-upgrades"
    printf '#include "%s";\n' "$BRASIL_POLICY"
} >"$MAIN"
env APT_CONFIG="$TEST_APT_BOOTSTRAP" apt-config -c "$MAIN" dump >"$TMP/apt-config.dump" ||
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
run_security_helper "$TARGET"
SECOND_HASH="$(sha256sum "$AUTO_UPGRADES" "$BRASIL_POLICY")"
[[ "$FIRST_HASH" == "$SECOND_HASH" ]] || fail "A aplicação repetida da política não é idempotente."

# A custom later fragment must fail before periodic installation is enabled.
CONFLICT="$TMP/conflict"
CONFLICT_APT="$CONFLICT/etc/apt/apt.conf.d"
mkdir -p "$CONFLICT_APT" "$CONFLICT/var/lib/dpkg"
cp "$TARGET/var/lib/dpkg/status" "$CONFLICT/var/lib/dpkg/status"
cp "$APT_DIR/50unattended-upgrades" "$CONFLICT_APT/50unattended-upgrades"
cat >"$CONFLICT_APT/99-local-origins.conf" <<'EOF_CONFLICT'
Unattended-Upgrade::Origins-Pattern {
    "origin=Debian,codename=${distro_codename},label=Debian";
};
EOF_CONFLICT
if run_security_helper "$CONFLICT" >/dev/null 2>&1; then
    fail "O helper aceitou uma origem Stable ampla definida por arquivo posterior."
fi
[[ ! -e "$CONFLICT_APT/99brasil-security-updates-periodic" ]] ||
    fail "A política periódica foi ativada antes de rejeitar origens locais amplas."

OUTSIDE="$TMP/outside.conf"
printf 'preserve-me\n' >"$OUTSIDE"
rm -f "$BRASIL_POLICY"
ln -s "$OUTSIDE" "$BRASIL_POLICY"
if run_security_helper "$TARGET" >/dev/null 2>&1; then
    fail "O helper aceitou um destino de configuração que é link simbólico."
fi
grep -Fqx 'preserve-me' "$OUTSIDE" || fail "A recusa de link simbólico não preservou o arquivo externo."

if [[ "${1:-}" == "--apt-simulate" ]]; then
    apt-get install --simulate --no-install-recommends unattended-upgrades powermgmt-base
elif [[ "$#" -gt 0 ]]; then
    fail "Uso: $0 [--apt-simulate]"
fi

echo "Política de atualização automática: somente Debian Security, AC conectado, sem reboot automático, aplicada apenas pelo Calamares e idempotente."
