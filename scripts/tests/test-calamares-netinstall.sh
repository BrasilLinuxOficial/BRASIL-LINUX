#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

fail() {
    echo "ERRO: $*" >&2
    exit 1
}

ROOTFS="$TMP/rootfs"
mkdir -p "$ROOTFS/etc/calamares/modules" "$ROOTFS/usr/lib/x86_64-linux-gnu/calamares/modules/netinstall"
printf '%s\n' 'backend: apt' 'operations:' '  - remove:' '      - live-boot' >"$ROOTFS/etc/calamares/modules/packages.conf"
printf '%s\n' \
    'sequence:' \
    '- show:' \
    '  - welcome' \
    '  - locale' \
    '  - keyboard' \
    '  - partition' \
    '  - users' \
    '  - summary' \
    '- exec:' \
    '  - partition' \
    '  - mount' \
    '  - packages' \
    '- show:' \
    '  - finished' >"$ROOTFS/etc/calamares/settings.conf"
: >"$ROOTFS/usr/lib/x86_64-linux-gnu/calamares/modules/netinstall/module.desc"

bash "$ROOT/scripts/configure-calamares-netinstall.sh" "$ROOTFS" "$ROOT/build/installer/calamares-netinstall.conf"

grep -Fqx '  - netinstall' "$ROOTFS/etc/calamares/settings.conf" ||
    fail "A página netinstall não foi adicionada à sequência visual."
[[ "$(grep -Fc '  - netinstall' "$ROOTFS/etc/calamares/settings.conf")" -eq 1 ]] ||
    fail "A página netinstall deve aparecer exatamente uma vez."
grep -Fq '  - packages' "$ROOTFS/etc/calamares/settings.conf" ||
    fail "O módulo packages do Calamares foi removido."
cmp -s "$ROOT/build/installer/calamares-netinstall.conf" "$ROOTFS/etc/calamares/modules/netinstall.conf" ||
    fail "A configuração netinstall instalada diverge da configuração versionada."

# Idempotência: a segunda aplicação deve preservar exatamente a mesma sequência.
BEFORE="$(sha256sum "$ROOTFS/etc/calamares/settings.conf" | awk '{print $1}')"
bash "$ROOT/scripts/configure-calamares-netinstall.sh" "$ROOTFS" "$ROOT/build/installer/calamares-netinstall.conf"
AFTER="$(sha256sum "$ROOTFS/etc/calamares/settings.conf" | awk '{print $1}')"
[[ "$BEFORE" == "$AFTER" ]] || fail "A integração não é idempotente."

NETINSTALL_CONFIG="$ROOTFS/etc/calamares/modules/netinstall.conf"
grep -Fqx '      - brasil-xfce-branding' "$NETINSTALL_CONFIG" ||
    fail "O perfil opcional deve instalar o pacote BRASIL que agrega o Xfce e suas dependências."
[[ "$(grep -Fc '      - ' "$NETINSTALL_CONFIG")" -eq 1 ]] ||
    fail "O grupo Xfce deve delegar a seleção completa ao pacote de perfil, sem listas divergentes."
grep -Fq 'selected: false' "$NETINSTALL_CONFIG" ||
    fail "O perfil Xfce deve ser opcional e desmarcado por padrão."
grep -Fq 'critical: true' "$NETINSTALL_CONFIG" ||
    fail "A falha na instalação do perfil Xfce deve interromper a instalação claramente."
grep -Fq 'pre-install: /usr/libexec/brasil-linux/netinstall-apt-update' "$NETINSTALL_CONFIG" ||
    fail "A lista APT precisa ser atualizada uma vez antes de instalar o perfil."
grep -Fq 'post-install: /usr/libexec/brasil-linux/netinstall-finalize-xfce-profile' "$NETINSTALL_CONFIG" ||
    fail "O finalizador do perfil exclusivo precisa ser chamado depois da instalação."
if grep -Eiq '^[[:space:]]*-[[:space:]]+(task-xfce-desktop|task-kde-desktop|sddm|kdialog)$' "$NETINSTALL_CONFIG"; then
    fail "O grupo não pode instalar metatarefa de desktop, SDDM ou KDialog diretamente."
fi
if [[ "${1:-}" == "--apt-simulate" ]]; then
    if [[ $EUID -ne 0 ]] || ! command -v apt-get >/dev/null 2>&1; then
        fail "A simulação APT deve rodar como root dentro do Debian Trixie."
    fi
    apt-get update
    apt-get install --simulate --no-install-recommends \
        xfce4 xfce4-whiskermenu-plugin xfce4-power-manager \
        xfce4-pulseaudio-plugin network-manager-gnome \
        breeze-gtk-theme breeze-icon-theme xfwm4-theme-breeze \
        lightdm lightdm-gtk-greeter zenity pipewire-audio
elif [[ $# -gt 0 ]]; then
    echo "Uso: $0 [--apt-simulate]" >&2
    exit 2
fi

echo "Calamares netinstall Xfce: perfil exclusivo, APT assinado e dependências Debian conferidos."
 "$NETINSTALL_CONFIG"; then
    fail "O grupo não pode instalar metatarefa de desktop, SDDM ou KDialog diretamente."
fi

if [[ "${1:-}" == "--apt-simulate" ]]; then
    if [[ $EUID -ne 0 ]] || ! command -v apt-get >/dev/null 2>&1; then
        fail "A simulação APT deve rodar como root dentro do Debian Trixie."
    fi
    apt-get update
    apt-get install --simulate --no-install-recommends \
        xfce4 xfce4-whiskermenu-plugin xfce4-power-manager \
        xfce4-pulseaudio-plugin network-manager-gnome \
        breeze-gtk-theme breeze-icon-theme xfwm4-theme-breeze \
        lightdm lightdm-gtk-greeter zenity pipewire-audio
elif [[ $# -gt 0 ]]; then
    echo "Uso: $0 [--apt-simulate]" >&2
    exit 2
fi

echo "Calamares netinstall Xfce: perfil exclusivo, APT assinado e dependências Debian conferidos."
