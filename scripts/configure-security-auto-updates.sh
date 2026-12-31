#!/usr/bin/env bash
set -Eeuo pipefail

fail() {
    echo "ERRO: $*" >&2
    exit 1
}

[[ "$#" -eq 1 ]] || fail "Uso: $0 RAIZ_DO_SISTEMA_INSTALADO."
[[ -d "$1" && ! -L "$1" ]] || fail "Raiz do sistema instalado inválida."
for command in realpath dpkg-query apt-config mktemp; do
    command -v "$command" >/dev/null 2>&1 || fail "$command ausente."
done

ROOTFS="$(realpath -- "$1")"
[[ "$ROOTFS" != "/" ]] || fail "A política nunca pode ser aplicada à raiz do Live."
for relative in etc etc/apt etc/apt/apt.conf.d var var/lib var/lib/dpkg; do
    [[ -d "$ROOTFS/$relative" && ! -L "$ROOTFS/$relative" ]] ||
        fail "Diretório do destino ausente ou inseguro: $relative"
done

APT_CONF_DIR="$ROOTFS/etc/apt/apt.conf.d"
DPKG_ADMIN_DIR="$ROOTFS/var/lib/dpkg"
DPKG_STATUS="$DPKG_ADMIN_DIR/status"
DEFAULT_POLICY="$APT_CONF_DIR/50unattended-upgrades"
AUTO_UPGRADES="$APT_CONF_DIR/20auto-upgrades"
BRASIL_POLICY="$APT_CONF_DIR/52brasil-unattended-upgrades"

[[ -s "$DPKG_STATUS" && ! -L "$DPKG_STATUS" ]] || fail "Banco dpkg do destino ausente ou inválido."
[[ -s "$DEFAULT_POLICY" && -f "$DEFAULT_POLICY" && ! -L "$DEFAULT_POLICY" ]] ||
    fail "Configuração padrão 50unattended-upgrades do Debian ausente."
for target_file in "$AUTO_UPGRADES" "$BRASIL_POLICY"; do
    [[ ! -L "$target_file" ]] || fail "Não será sobrescrito um link simbólico: $target_file"
    [[ ! -e "$target_file" || -f "$target_file" ]] || fail "Destino de configuração não é arquivo regular: $target_file"
done

PACKAGE_STATUS="$(dpkg-query --admindir="$DPKG_ADMIN_DIR" -W -f='${Status}' unattended-upgrades 2>/dev/null || true)"
[[ "$PACKAGE_STATUS" == "install ok installed" ]] ||
    fail "unattended-upgrades não está instalado no sistema de destino."

APT_MAIN_FILE="$(mktemp "${TMPDIR:-/tmp}/brasil-apt-policy.XXXXXX")"
TEMP_AUTO=""
TEMP_POLICY=""
cleanup() {
    [[ -z "$APT_MAIN_FILE" ]] || rm -f -- "$APT_MAIN_FILE"
    [[ -z "$TEMP_AUTO" ]] || rm -f -- "$TEMP_AUTO"
    [[ -z "$TEMP_POLICY" ]] || rm -f -- "$TEMP_POLICY"
}
trap cleanup EXIT

TEMP_POLICY="$(mktemp "$APT_CONF_DIR/.52brasil-unattended-upgrades.XXXXXX")"
cat >"$TEMP_POLICY" <<'EOF'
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
EOF
chmod 0644 "$TEMP_POLICY"
mv -f -- "$TEMP_POLICY" "$BRASIL_POLICY"
TEMP_POLICY=""

TEMP_AUTO="$(mktemp "$APT_CONF_DIR/.20auto-upgrades.XXXXXX")"
cat >"$TEMP_AUTO" <<'EOF'
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Download-Upgradeable-Packages "0";
APT::Periodic::Unattended-Upgrade "1";
APT::Periodic::AutocleanInterval "7";
EOF
chmod 0644 "$TEMP_AUTO"
mv -f -- "$TEMP_AUTO" "$AUTO_UPGRADES"
TEMP_AUTO=""

{
    printf '#include "%s";\n' "$AUTO_UPGRADES"
    printf '#include "%s";\n' "$DEFAULT_POLICY"
    printf '#include "%s";\n' "$BRASIL_POLICY"
} >"$APT_MAIN_FILE"
APT_POLICY_DUMP="$(apt-config -c "$APT_MAIN_FILE" dump)" ||
    fail "apt-config não conseguiu interpretar a política instalada no destino."

for expected in \
    'APT::Periodic::Update-Package-Lists "1";' \
    'APT::Periodic::Download-Upgradeable-Packages "0";' \
    'APT::Periodic::Unattended-Upgrade "1";' \
    'APT::Periodic::AutocleanInterval "7";' \
    'Unattended-Upgrade::Origins-Pattern:: "origin=Debian,codename=${distro_codename},label=Debian-Security";' \
    'Unattended-Upgrade::Origins-Pattern:: "origin=Debian,codename=${distro_codename}-security,label=Debian-Security";' \
    'Unattended-Upgrade::Automatic-Reboot "false";' \
    'Unattended-Upgrade::OnlyOnACPower "true";'; do
    grep -Fqx "$expected" <<<"$APT_POLICY_DUMP" ||
        fail "Política de atualização não corresponde ao valor exigido: $expected"
done

ORIGIN_COUNT="$(grep -Fc 'Unattended-Upgrade::Origins-Pattern:: "' <<<"$APT_POLICY_DUMP" || true)"
[[ "$ORIGIN_COUNT" == "2" ]] ||
    fail "A atualização automática deve permitir exatamente duas origens Debian Security."
if grep -Fq 'Unattended-Upgrade::Allowed-Origins::' <<<"$APT_POLICY_DUMP" ||
    grep -Eq 'Unattended-Upgrade::Origins-Pattern:: ".*label=Debian";' <<<"$APT_POLICY_DUMP"; then
    fail "Uma origem Debian Stable não relacionada à segurança continuou autorizada."
fi

echo "BRASIL Linux: atualizações automáticas de segurança Debian configuradas somente no destino Calamares; sem atualização fora da segurança e sem reinicialização automática."
