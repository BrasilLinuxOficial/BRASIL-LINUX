#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

TARGET="$TMP/live-root"
mkdir -p "$TARGET/etc" "$TARGET/usr"
bash "$ROOT/scripts/configure-qemu-diagnostic-readiness.sh" "$TARGET"

SERVICE="$TARGET/usr/lib/systemd/system/blackstar-qemu-xfce-readiness.service"
DIAGNOSTICS_SERVICE="$TARGET/usr/lib/systemd/system/blackstar-qemu-diagnostics.service"
DIAGNOSTICS_TIMER="$TARGET/usr/lib/systemd/system/blackstar-qemu-diagnostics.timer"
PATH_UNIT="$TARGET/usr/lib/systemd/system/blackstar-qemu-xfce-readiness.path"
TMPFILES="$TARGET/usr/lib/tmpfiles.d/blackstar-qemu-readiness.conf"
AUTOSTART="$TARGET/etc/xdg/autostart/blackstar-qemu-xfce-readiness.desktop"
MARKER="$TARGET/usr/local/libexec/blackstar-qemu-mark-xfce-session"
EMITTER="$TARGET/usr/local/libexec/blackstar-qemu-emit-xfce-session"
PATH_LINK="$TARGET/etc/systemd/system/graphical.target.wants/blackstar-qemu-xfce-readiness.path"
TIMER_LINK="$TARGET/etc/systemd/system/timers.target.wants/blackstar-qemu-diagnostics.timer"

for path in "$SERVICE" "$DIAGNOSTICS_SERVICE" "$DIAGNOSTICS_TIMER" "$PATH_UNIT" "$TMPFILES" "$AUTOSTART"; do test -s "$path"; done
test -x "$MARKER"
test -x "$EMITTER"
test -L "$PATH_LINK"
test -L "$TIMER_LINK"
test "$(readlink "$PATH_LINK")" = "/usr/lib/systemd/system/blackstar-qemu-xfce-readiness.path"
test "$(readlink "$TIMER_LINK")" = "/usr/lib/systemd/system/blackstar-qemu-diagnostics.timer"
grep -Fqx 'diagnostic_dir="/run/blackstar-qemu"' "$MARKER"
grep -Fqx 'marker="$diagnostic_dir/xfce-session-ready"' "$MARKER"
grep -Fq 'pgrep -u "$(id -u)" -x xfce4-panel' "$MARKER"
grep -Fq 'pgrep -u "$(id -u)" -x xfwm4' "$MARKER"
grep -Fq 'pgrep -u "$(id -u)" -x xfdesktop' "$MARKER"
grep -Fq 'sleep 10' "$MARKER"
grep -Fq 'journalctl --user --boot --no-pager --output=short-monotonic --lines=250' "$MARKER"
grep -Fq 'effective Xfconf channel settings' "$MARKER"
grep -Fq 'xfconf-query -c "$channel" --list --verbose' "$MARKER"
grep -Fq 'Xfce user configuration files' "$MARKER"
grep -Fq 'xfce4-panel.xml' "$MARKER"
grep -Fq 'xfce4-desktop.xml' "$MARKER"
grep -Fq 'chmod 0600 "$user_log"' "$MARKER"
grep -Fq 'user-session-diagnostics.log' "$MARKER"
grep -Fq 'systemd-detect-virt --quiet --vm' "$MARKER"
grep -Fq '[ ! -c "$serial_device" ]' "$MARKER"
grep -Fq 'deadline=$(( $(date +%s) + 180 ))' "$MARKER"
grep -Fq 'printf' "$EMITTER"
grep -Fqx 'ConditionVirtualization=vm' "$SERVICE"
grep -Fqx 'ConditionPathExists=/dev/ttyS0' "$SERVICE"
grep -Fqx 'RemainAfterExit=yes' "$SERVICE"
grep -Fqx 'Wants=blackstar-qemu-diagnostics.service' "$SERVICE"
grep -Fqx 'After=blackstar-qemu-diagnostics.service' "$SERVICE"
grep -Fqx 'ExecStart=/usr/local/libexec/blackstar-qemu-emit-xfce-session --session-ready' "$SERVICE"
grep -Fqx 'ConditionVirtualization=vm' "$DIAGNOSTICS_SERVICE"
grep -Fqx 'ConditionPathExists=/dev/ttyS0' "$DIAGNOSTICS_SERVICE"
grep -Fqx 'ConditionPathExists=!/run/blackstar-qemu/xfce-session-ready' "$DIAGNOSTICS_SERVICE"
grep -Fqx 'RemainAfterExit=yes' "$DIAGNOSTICS_SERVICE"
grep -Fqx 'ExecStart=/usr/local/libexec/blackstar-qemu-emit-xfce-session --snapshot-only' "$DIAGNOSTICS_SERVICE"
grep -Fqx 'OnBootSec=120s' "$DIAGNOSTICS_TIMER"
grep -Fqx 'AccuracySec=1s' "$DIAGNOSTICS_TIMER"
grep -Fqx 'Unit=blackstar-qemu-diagnostics.service' "$DIAGNOSTICS_TIMER"
grep -Fqx 'ConditionVirtualization=vm' "$DIAGNOSTICS_TIMER"
grep -Fqx 'ConditionPathExists=/dev/ttyS0' "$DIAGNOSTICS_TIMER"
grep -Fqx 'WantedBy=timers.target' "$DIAGNOSTICS_TIMER"
grep -Fqx 'ConditionVirtualization=vm' "$PATH_UNIT"
grep -Fqx 'ConditionPathExists=/dev/ttyS0' "$PATH_UNIT"
grep -Fqx 'PathExists=/run/blackstar-qemu/xfce-session-ready' "$PATH_UNIT"
grep -Fqx 'Unit=blackstar-qemu-xfce-readiness.service' "$PATH_UNIT"
grep -Fqx 'WantedBy=graphical.target' "$PATH_UNIT"
grep -Fqx 'OnlyShowIn=XFCE;' "$AUTOSTART"
grep -Fqx 'NoDisplay=true' "$AUTOSTART"
grep -Fq 'BLACKSTAR_QEMU_DIAGNOSTICS_BEGIN' "$EMITTER"
grep -Fq 'BLACKSTAR_QEMU_DIAGNOSTICS_END' "$EMITTER"
grep -Fq 'journalctl --boot --no-pager --output=short-monotonic --lines=300' "$EMITTER"
grep -Fq 'journalctl --boot -k --no-pager --output=short-monotonic' "$EMITTER"
grep -Fq 'kernel configuration for desktop/live features' "$EMITTER"
grep -Fq 'CONFIG_DRM_BOCHS|CONFIG_USER_NS|CONFIG_MEMCG|CONFIG_ZRAM' "$EMITTER"
grep -Fq 'lspci -nnk' "$EMITTER"
grep -Fq '/dev/dri is absent' "$EMITTER"
grep -Fq 'coredumpctl --no-pager list' "$EMITTER"
grep -Fq 'segfault|llvmpipe|drm|amdgpu' "$EMITTER"
grep -Fq 'case "${1:-}" in' "$EMITTER"
grep -Fq -- '--snapshot-only) emit_ready=false' "$EMITTER"
grep -Fq -- '--session-ready) emit_ready=true' "$EMITTER"
grep -Fq 'if [ "$emit_ready" = true ]; then' "$EMITTER"
grep -Fq 'uname -r' "$EMITTER"
grep -Fq 'LC_ALL=C mokutil --sb-state' "$EMITTER"
grep -Fq 'BLACKSTAR_QEMU_XFCE_SESSION_READY kernel=%s' "$EMITTER"
DIAGNOSTICS_END_LINE="$(grep -nF 'BLACKSTAR_QEMU_DIAGNOSTICS_END' "$EMITTER" | cut -d: -f1)"
READY_LINE="$(grep -nF 'BLACKSTAR_QEMU_XFCE_SESSION_READY' "$EMITTER" | cut -d: -f1)"
if ((DIAGNOSTICS_END_LINE >= READY_LINE)); then
    echo "O marcador de prontidão deve ser emitido depois da coleta diagnóstica." >&2
    exit 1
fi
grep -Fqx 'd /run/blackstar-qemu 1777 root root -' "$TMPFILES"

if grep -Fq 'WantedBy=graphical.target' "$SERVICE"; then
    echo "O serviço serial não deve ser dependência direta de graphical.target." >&2
    exit 1
fi

# Simulate a physical host: the helper must exit without probing XFCE or serial.
NO_VM_BIN="$TMP/no-vm-bin"
mkdir -p "$NO_VM_BIN"
cat >"$NO_VM_BIN/systemd-detect-virt" <<'EOF'
#!/bin/sh
exit 1
EOF
chmod 0755 "$NO_VM_BIN/systemd-detect-virt"
PATH="$NO_VM_BIN:$PATH" "$MARKER"

if grep -Fq 'ConditionKernelCommandLine=console=ttyS0,115200' "$SERVICE" "$DIAGNOSTICS_SERVICE" "$PATH_UNIT"; then
    echo "A readiness unit ainda depende de injeção de parâmetros de boot." >&2
    exit 1
fi
if bash "$ROOT/scripts/configure-qemu-diagnostic-readiness.sh" "$TARGET" >/dev/null 2>&1; then
    echo "A instalação duplicada deveria ser recusada." >&2
    exit 1
fi

# The system snapshot must be ordered before the ready marker to avoid serial interleaving.
WANTS_LINE="$(grep -nF 'Wants=blackstar-qemu-diagnostics.service' "$SERVICE" | cut -d: -f1)"
AFTER_LINE="$(grep -nF 'After=blackstar-qemu-diagnostics.service' "$SERVICE" | cut -d: -f1)"
EXEC_LINE="$(grep -nF 'ExecStart=/usr/local/libexec/blackstar-qemu-emit-xfce-session --session-ready' "$SERVICE" | cut -d: -f1)"
if ((WANTS_LINE >= EXEC_LINE || AFTER_LINE >= EXEC_LINE)); then
    echo "O serviço de prontidão deve aguardar o snapshot serial antes do marcador." >&2
    exit 1
fi

echo "Teste de prontidão QEMU XFCE: processos Xfce, unidades VM-only e no-op em hardware físico aprovados."
