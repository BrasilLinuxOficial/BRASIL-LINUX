#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$ROOT"

fail() {
    echo "ERRO: $*" >&2
    exit 1
}

grep -Fxq "systemd-timesyncd" build/packages/base-live.list.chroot ||
    fail "systemd-timesyncd ausente do manifesto base."

BUILD_SCRIPT="scripts/build-base-iso.sh"
grep -Fq 'LIVE_BOOT_APPEND="boot=live components locales=pt_BR.UTF-8 keyboard-model=pc105 keyboard-layouts=br keyboard-variants=abnt2"' "$BUILD_SCRIPT" ||
    fail "Linha de boot padrão deve manter somente os parâmetros funcionais de live, idioma e teclado."

for removed_debug_option in \
    "console=ttyS0,115200" \
    "console=tty0" \
    "earlycon=" \
    "systemd.show_status=1" \
    "loglevel=7" \
    "BLACKSTAR_INSTALLER_PROFILE" \
    "BLACKSTAR_QEMU_DIAGNOSTIC" \
    "QEMU_DIAGNOSTIC" \
    "configure-qemu-diagnostic-bootloader.sh"; do
    if grep -Fq "$removed_debug_option" "$BUILD_SCRIPT"; then
        fail "A build única contém opção/ajuste de variante diagnóstica: $removed_debug_option"
    fi
done

grep -Fq '[[ "${ID:-}" == debian || " ${ID_LIKE:-} " == *" debian "* ]]' scripts/blackstar-test.sh ||
    fail "O teste de hardware não reconhece corretamente distribuições derivadas de Debian."
grep -Fq 'Base Debian: %s (%s)' scripts/blackstar-test.sh ||
    fail "O teste de hardware não exibe a versão Debian da identidade BRASIL."

grep -Fq 'chroot "$LIVE_ROOT" /usr/bin/systemctl --root=/ enable systemd-timesyncd.service' "$BUILD_SCRIPT" ||
    fail "O build não usa o systemctl do snapshot em modo offline."
grep -Fq 'LIVE_SYSTEMCTL="$LIVE_ROOT/usr/bin/systemctl"' "$BUILD_SCRIPT" ||
    fail "O build não verifica o systemctl incluído no snapshot final."

command -v systemctl >/dev/null 2>&1 ||
    fail "systemctl é necessário para validar a habilitação offline do serviço."

TEST_ROOT="$(mktemp -d)"
trap 'rm -rf "$TEST_ROOT"' EXIT

mkdir -p "$TEST_ROOT/usr/lib/systemd/system"
cat >"$TEST_ROOT/usr/lib/systemd/system/sysinit.target" <<'EOF'
[Unit]
Description=Multi-User System
EOF

cat >"$TEST_ROOT/usr/lib/systemd/system/systemd-timesyncd.service" <<'EOF'
[Unit]
Description=Network Time Synchronization

[Service]
ExecStart=/usr/lib/systemd/systemd-timesyncd

[Install]
WantedBy=sysinit.target
EOF

systemctl --root="$TEST_ROOT" enable systemd-timesyncd.service >/dev/null

WANTS_LINK="$TEST_ROOT/etc/systemd/system/sysinit.target.wants/systemd-timesyncd.service"
[[ -L "$WANTS_LINK" ]] || fail "systemd-timesyncd não foi habilitado em sysinit.target."
[[ "$(readlink "$WANTS_LINK")" == "/usr/lib/systemd/system/systemd-timesyncd.service" ]] ||
    fail "Link de inicialização do serviço aponta para destino inesperado."
systemctl --root="$TEST_ROOT" is-enabled systemd-timesyncd.service >/dev/null ||
    fail "systemd-timesyncd não foi reconhecido como habilitado."

echo "Teste de boot mínimo sem variantes de diagnóstico e habilitação NTP aprovado."
