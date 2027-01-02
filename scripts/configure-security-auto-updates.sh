#!/usr/bin/env bash
set -Eeuo pipefail

fail() {
    echo "ERRO: $*" >&2
    exit 1
}

MODE="target"
if [[ "$#" -eq 1 && "$1" == "--installed-system" ]]; then
    MODE="installed"
    ROOTFS="/"
elif [[ "$#" -eq 1 ]]; then
    [[ -d "$1" && ! -L "$1" ]] || fail "Raiz do sistema instalado inválida."
    ROOTFS="$(realpath -- "$1")"
    [[ "$ROOTFS" != "/" ]] || fail "A raiz do Live não pode ser usada como destino."
else
    fail "Uso: $0 RAIZ_DO_DESTINO | --installed-system"
fi

[[ "$EUID" -eq 0 ]] || fail "A configuração precisa ser executada como root."
for command in realpath dpkg-query apt-config mktemp cmp; do
    command -v "$command" >/dev/null 2>&1 || fail "$command ausente."
done

if [[ "$MODE" == "installed" ]]; then
    [[ -s /etc/os-release && -f /etc/os-release ]] || fail "/etc/os-release ausente ou inválido."
    # shellcheck disable=SC1091
    . /etc/os-release
    [[ "${ID:-}" == "brasil" && "${BRASIL_BASE_ID:-}" == "ubuntu" && "${BRASIL_BASE_CODENAME:-}" == "resolute" ]] ||
        fail "A política automática destina-se ao BRASIL Linux baseado no Ubuntu Resolute."
    for live_mount in /run/live/medium /lib/live/mount/medium /run/initramfs/live; do
        [[ ! -e "$live_mount" ]] || fail "A política não pode ser aplicada à sessão Live."
    done
fi

for relative in etc etc/apt etc/apt/apt.conf.d var var/lib var/lib/dpkg; do
    [[ -d "$ROOTFS/$relative" && ! -L "$ROOTFS/$relative" ]] ||
        fail "Diretório do destino ausente ou inseguro: $relative"
done

APT_CONF_DIR="$ROOTFS/etc/apt/apt.conf.d"
DPKG_ADMIN_DIR="$ROOTFS/var/lib/dpkg"
DPKG_STATUS="$DPKG_ADMIN_DIR/status"
DEFAULT_POLICY="$APT_CONF_DIR/50unattended-upgrades"
AUTO_UPGRADES="$APT_CONF_DIR/99brasil-security-updates-periodic"
BRASIL_POLICY="$APT_CONF_DIR/52brasil-security-updates"

[[ -s "$DPKG_STATUS" && ! -L "$DPKG_STATUS" ]] || fail "Banco dpkg do destino ausente ou inválido."
[[ -s "$DEFAULT_POLICY" && -f "$DEFAULT_POLICY" && ! -L "$DEFAULT_POLICY" ]] ||
    fail "Configuração padrão 50unattended-upgrades do Ubuntu ausente."
PACKAGE_STATUS="$(dpkg-query --admindir="$DPKG_ADMIN_DIR" -W -f='${Status}' unattended-upgrades 2>/dev/null || true)"
[[ "$PACKAGE_STATUS" == "install ok installed" ]] ||
    fail "unattended-upgrades não está instalado no sistema de destino."
POWER_STATUS="$(dpkg-query --admindir="$DPKG_ADMIN_DIR" -W -f='${Status}' powermgmt-base 2>/dev/null || true)"
[[ "$POWER_STATUS" == "install ok installed" ]] ||
    fail "powermgmt-base ausente; não é possível confirmar alimentação AC."

for target_file in "$AUTO_UPGRADES" "$BRASIL_POLICY"; do
    [[ ! -L "$target_file" ]] || fail "Não será sobrescrito um link simbólico: $target_file"
    [[ ! -e "$target_file" || -f "$target_file" ]] || fail "Destino de configuração não é arquivo regular: $target_file"
done

TMP_APT_CONFIG="$(mktemp "${TMPDIR:-/tmp}/brasil-apt-policy.XXXXXX")"
TMP_APT_BOOTSTRAP="$(mktemp "${TMPDIR:-/tmp}/brasil-apt-bootstrap.XXXXXX")"
TMP_EMPTY_APT_PARTS="$(mktemp -d "${TMPDIR:-/tmp}/brasil-empty-apt-parts.XXXXXX")"
printf 'Dir::Etc::Parts "%s";\nDir::Etc::main "/dev/null";\n' "$TMP_EMPTY_APT_PARTS" >"$TMP_APT_BOOTSTRAP"
TEMP_AUTO=""
TEMP_POLICY=""
TEMP_LEGACY_AUTO=""
TEMP_LEGACY_POLICY=""
cleanup() {
    [[ -z "$TMP_APT_CONFIG" ]] || rm -f -- "$TMP_APT_CONFIG"
    [[ -z "$TMP_APT_BOOTSTRAP" ]] || rm -f -- "$TMP_APT_BOOTSTRAP"
    [[ -z "$TMP_EMPTY_APT_PARTS" ]] || rm -rf -- "$TMP_EMPTY_APT_PARTS"
    [[ -z "$TEMP_AUTO" ]] || rm -f -- "$TEMP_AUTO"
    [[ -z "$TEMP_POLICY" ]] || rm -f -- "$TEMP_POLICY"
    [[ -z "$TEMP_LEGACY_AUTO" ]] || rm -f -- "$TEMP_LEGACY_AUTO"
    [[ -z "$TEMP_LEGACY_POLICY" ]] || rm -f -- "$TEMP_LEGACY_POLICY"
}
trap cleanup EXIT

write_effective_apt_config() {
    {
        while IFS= read -r apt_fragment; do
            [[ -f "$apt_fragment" ]] || continue
            apt_fragment_name="${apt_fragment##*/}"
            case "$apt_fragment_name" in
            *.*)
                [[ "${apt_fragment_name##*.}" == "conf" ]] || continue
                ;;
            esac
            case "$apt_fragment_name" in
            *[!A-Za-z0-9_.-]*) continue ;;
            esac
            printf '#include "%s";\n' "$apt_fragment"
        done < <(printf '%s\n' "$APT_CONF_DIR"/* | LC_ALL=C sort)
        APT_MAIN_CONFIG="$ROOTFS/etc/apt/apt.conf"
        if [[ -f "$APT_MAIN_CONFIG" ]]; then
            printf '#include "%s";\n' "$APT_MAIN_CONFIG"
        fi
    } >"$TMP_APT_CONFIG"
}

POLICY_MANAGED="true"
TEMP_POLICY="$(mktemp "$APT_CONF_DIR/.52brasil-security-updates.XXXXXX")"
cat >"$TEMP_POLICY" <<'EOF'
# Clear Ubuntu defaults so only security pockets are eligible.
#clear Unattended-Upgrade::Allowed-Origins;
#clear Unattended-Upgrade::Origins-Pattern;
Unattended-Upgrade::Origins-Pattern {
    "origin=Ubuntu,codename=resolute-security";
    "origin=UbuntuESMApps,codename=resolute-apps-security";
    "origin=UbuntuESM,codename=resolute-infra-security";
};
Unattended-Upgrade::Automatic-Reboot "false";
Unattended-Upgrade::OnlyOnACPower "true";
EOF
chmod 0644 "$TEMP_POLICY"

if [[ -e "$BRASIL_POLICY" ]]; then
    if cmp -s "$TEMP_POLICY" "$BRASIL_POLICY"; then
        rm -f -- "$TEMP_POLICY"
        TEMP_POLICY=""
    elif [[ "$MODE" == "installed" ]]; then
        POLICY_MANAGED="false"
        echo "AVISO: configuração local $BRASIL_POLICY foi preservada; revise manualmente as origens permitidas." >&2
        rm -f -- "$TEMP_POLICY"
        TEMP_POLICY=""
    else
        fail "Configuração de segurança preexistente divergente no sistema de destino."
    fi
else
    mv -f -- "$TEMP_POLICY" "$BRASIL_POLICY"
    TEMP_POLICY=""
fi

# Remove only the exact Debian policy emitted by the previous BRASIL package.
# Do this before evaluating the effective APT configuration: otherwise its later
# fragment would override the new Ubuntu policy during the first migration run.
# Remove only an exact known legacy file; preserve local edits and symlinks.
TEMP_LEGACY_POLICY="$(mktemp "$APT_CONF_DIR/.legacy-52brasil-unattended.XXXXXX")"
cat >"$TEMP_LEGACY_POLICY" <<'EOF_LEGACY_POLICY'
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
if [[ -f "$APT_CONF_DIR/52brasil-unattended-upgrades" && ! -L "$APT_CONF_DIR/52brasil-unattended-upgrades" ]] &&
    cmp -s "$TEMP_LEGACY_POLICY" "$APT_CONF_DIR/52brasil-unattended-upgrades"; then
    rm -f -- "$APT_CONF_DIR/52brasil-unattended-upgrades"
fi
rm -f -- "$TEMP_LEGACY_POLICY"
TEMP_LEGACY_POLICY=""

# Validate all effective APT fragments before activating periodic installation.
# A later administrator fragment that adds a broad origin must fail closed.
write_effective_apt_config
APT_POLICY_DUMP="$(env APT_CONFIG="$TMP_APT_BOOTSTRAP" apt-config -c "$TMP_APT_CONFIG" dump)" ||
    fail "apt-config não conseguiu interpretar a política de segurança antes da ativação."

if [[ "$POLICY_MANAGED" == "true" ]]; then
    for expected in \
        'Unattended-Upgrade::Origins-Pattern:: "origin=Ubuntu,codename=resolute-security";' \
        'Unattended-Upgrade::Origins-Pattern:: "origin=UbuntuESMApps,codename=resolute-apps-security";' \
        'Unattended-Upgrade::Origins-Pattern:: "origin=UbuntuESM,codename=resolute-infra-security";' \
        'Unattended-Upgrade::Automatic-Reboot "false";' \
        'Unattended-Upgrade::OnlyOnACPower "true";'; do
        grep -Fqx "$expected" <<<"$APT_POLICY_DUMP" ||
            fail "A política efetiva antes da ativação não corresponde ao valor exigido: $expected"
    done
    ORIGIN_COUNT="$(grep -Fc 'Unattended-Upgrade::Origins-Pattern:: "' <<<"$APT_POLICY_DUMP" || true)"
    [[ "$ORIGIN_COUNT" == "3" ]] ||
        fail "A configuração efetiva contém origens além das três origens Ubuntu Security/ESM; atualização automática não foi ativada."
    if grep -Fq 'Unattended-Upgrade::Allowed-Origins::' <<<"$APT_POLICY_DUMP"; then
        fail "Uma origem Debian Stable ampla permaneceu ativa; atualização automática não foi ativada."
    fi
fi

# Identify the exact periodic file created by the previous installer-specific policy.
# A non-matching 20auto-upgrades file is administrator/Debian configuration.
TEMP_LEGACY_AUTO="$(mktemp "$APT_CONF_DIR/.legacy-20auto-upgrades.XXXXXX")"
cat >"$TEMP_LEGACY_AUTO" <<'EOF_LEGACY_AUTO'
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Download-Upgradeable-Packages "0";
APT::Periodic::Unattended-Upgrade "1";
APT::Periodic::AutocleanInterval "7";
EOF_LEGACY_AUTO
LEGACY_AUTO_MATCH="false"
if [[ -f "$APT_CONF_DIR/20auto-upgrades" && ! -L "$APT_CONF_DIR/20auto-upgrades" ]] &&
    cmp -s "$TEMP_LEGACY_AUTO" "$APT_CONF_DIR/20auto-upgrades"; then
    LEGACY_AUTO_MATCH="true"
fi

# A custom conflicting origin policy must never cause us to enable periodic
# installation under broader origin rules.
PERIODIC_OPT_OUT="false"
if [[ "$POLICY_MANAGED" != "true" ]]; then
    PERIODIC_OPT_OUT="true"
fi
PERIODIC_MANAGED="true"
if [[ "$MODE" == "installed" ]]; then
    CURRENT_APT_CONFIG="$(env -u APT_CONFIG apt-config dump)"
    if grep -Fqx 'APT::Periodic::Unattended-Upgrade "0";' <<<"$CURRENT_APT_CONFIG"; then
        PERIODIC_OPT_OUT="true"
    elif { [[ -e "$APT_CONF_DIR/20auto-upgrades" ]] || [[ -L "$APT_CONF_DIR/20auto-upgrades" ]]; } &&
        [[ "$LEGACY_AUTO_MATCH" != "true" ]]; then
        PERIODIC_MANAGED="false"
        PERIODIC_OPT_OUT="true"
        echo "AVISO: configuração APT local 20auto-upgrades foi preservada." >&2
    fi
fi

TEMP_AUTO="$(mktemp "$APT_CONF_DIR/.99brasil-security-updates-periodic.XXXXXX")"
cat >"$TEMP_AUTO" <<'EOF'
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Download-Upgradeable-Packages "0";
APT::Periodic::Unattended-Upgrade "1";
APT::Periodic::AutocleanInterval "7";
EOF
chmod 0644 "$TEMP_AUTO"

if [[ "$PERIODIC_OPT_OUT" == "true" ]]; then
    PERIODIC_MANAGED="false"
    rm -f -- "$TEMP_AUTO"
    TEMP_AUTO=""
    echo "Opção existente de desativar atualizações automáticas preservada."
elif [[ -e "$AUTO_UPGRADES" ]]; then
    if cmp -s "$TEMP_AUTO" "$AUTO_UPGRADES"; then
        rm -f -- "$TEMP_AUTO"
        TEMP_AUTO=""
    elif [[ "$MODE" == "installed" ]]; then
        PERIODIC_MANAGED="false"
        echo "AVISO: configuração periódica local $AUTO_UPGRADES foi preservada." >&2
        rm -f -- "$TEMP_AUTO"
        TEMP_AUTO=""
    else
        fail "Configuração periódica preexistente divergente no sistema de destino."
    fi
else
    mv -f -- "$TEMP_AUTO" "$AUTO_UPGRADES"
    TEMP_AUTO=""
fi

write_effective_apt_config
APT_POLICY_DUMP="$(env APT_CONFIG="$TMP_APT_BOOTSTRAP" apt-config -c "$TMP_APT_CONFIG" dump)" ||
    fail "apt-config não conseguiu interpretar a política instalada no destino."

if [[ "$POLICY_MANAGED" == "true" ]]; then
    for expected in \
        'Unattended-Upgrade::Origins-Pattern:: "origin=Ubuntu,codename=resolute-security";' \
        'Unattended-Upgrade::Origins-Pattern:: "origin=UbuntuESMApps,codename=resolute-apps-security";' \
        'Unattended-Upgrade::Origins-Pattern:: "origin=UbuntuESM,codename=resolute-infra-security";' \
        'Unattended-Upgrade::Automatic-Reboot "false";' \
        'Unattended-Upgrade::OnlyOnACPower "true";'; do
        grep -Fqx "$expected" <<<"$APT_POLICY_DUMP" ||
            fail "Política de atualização não corresponde ao valor exigido: $expected"
    done

    ORIGIN_COUNT="$(grep -Fc 'Unattended-Upgrade::Origins-Pattern:: "' <<<"$APT_POLICY_DUMP" || true)"
    [[ "$ORIGIN_COUNT" == "3" ]] ||
        fail "A atualização automática deve permitir exatamente três origens Ubuntu Security/ESM."
    if grep -Fq 'Unattended-Upgrade::Allowed-Origins::' <<<"$APT_POLICY_DUMP"; then
        fail "Uma origem Debian Stable não relacionada à segurança continuou autorizada."
    fi
fi

if [[ "$PERIODIC_MANAGED" == "true" && -s "$AUTO_UPGRADES" ]]; then
    for expected in \
        'APT::Periodic::Update-Package-Lists "1";' \
        'APT::Periodic::Download-Upgradeable-Packages "0";' \
        'APT::Periodic::Unattended-Upgrade "1";' \
        'APT::Periodic::AutocleanInterval "7";'; do
        grep -Fqx "$expected" <<<"$APT_POLICY_DUMP" ||
            fail "A ativação periódica não corresponde ao valor exigido: $expected"
    done
fi

# Migrate only the exact files generated by the previous installer-specific policy.
# Preserve any local edits or Debian's own debconf-generated configuration.
if [[ "$LEGACY_AUTO_MATCH" == "true" ]]; then
    rm -f -- "$APT_CONF_DIR/20auto-upgrades"
fi
rm -f -- "$TEMP_LEGACY_AUTO"
TEMP_LEGACY_AUTO=""

echo "BRASIL Linux: unattended-upgrades limitado às origens Ubuntu Security/ESM; AC validado por powermgmt-base; sem reinicialização automática."
