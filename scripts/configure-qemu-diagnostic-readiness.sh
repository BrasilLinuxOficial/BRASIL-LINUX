#!/usr/bin/env bash
set -Eeuo pipefail

if [[ "$#" -ne 1 ]]; then
    echo "Uso: $0 <raiz-do-sistema-live>" >&2
    exit 2
fi

TARGET_ROOT="$1"
if [[ ! -d "$TARGET_ROOT/etc" || ! -d "$TARGET_ROOT/usr" ]]; then
    echo "Raiz do sistema live inválida: $TARGET_ROOT" >&2
    exit 1
fi

UNIT_DIR="$TARGET_ROOT/usr/lib/systemd/system"
TMPFILES_DIR="$TARGET_ROOT/usr/lib/tmpfiles.d"
AUTOSTART_DIR="$TARGET_ROOT/etc/xdg/autostart"
LIBEXEC_DIR="$TARGET_ROOT/usr/local/libexec"
WANTS_DIR="$TARGET_ROOT/etc/systemd/system/graphical.target.wants"
TIMERS_WANTS_DIR="$TARGET_ROOT/etc/systemd/system/timers.target.wants"

SERVICE="$UNIT_DIR/blackstar-qemu-xfce-readiness.service"
DIAGNOSTICS_SERVICE="$UNIT_DIR/blackstar-qemu-diagnostics.service"
DIAGNOSTICS_TIMER="$UNIT_DIR/blackstar-qemu-diagnostics.timer"
PATH_UNIT="$UNIT_DIR/blackstar-qemu-xfce-readiness.path"
TMPFILES="$TMPFILES_DIR/blackstar-qemu-readiness.conf"
AUTOSTART="$AUTOSTART_DIR/blackstar-qemu-xfce-readiness.desktop"
MARKER_HELPER="$LIBEXEC_DIR/blackstar-qemu-mark-xfce-session"
EMIT_HELPER="$LIBEXEC_DIR/blackstar-qemu-emit-xfce-session"
PATH_LINK="$WANTS_DIR/blackstar-qemu-xfce-readiness.path"
TIMER_LINK="$TIMERS_WANTS_DIR/blackstar-qemu-diagnostics.timer"

for path in "$SERVICE" "$DIAGNOSTICS_SERVICE" "$DIAGNOSTICS_TIMER" "$PATH_UNIT" "$TMPFILES" "$AUTOSTART" "$MARKER_HELPER" "$EMIT_HELPER" "$PATH_LINK" "$TIMER_LINK"; do
    if [[ -e "$path" || -L "$path" ]]; then
        echo "Recusando substituir arquivo existente: $path" >&2
        exit 1
    fi
done

install -d -m 0755 "$UNIT_DIR" "$TMPFILES_DIR" "$AUTOSTART_DIR" "$LIBEXEC_DIR" "$WANTS_DIR" "$TIMERS_WANTS_DIR"

cat >"$MARKER_HELPER" <<'EOF'
#!/bin/sh
set -eu

diagnostic_dir="/run/blackstar-qemu"
marker="$diagnostic_dir/xfce-session-ready"
user_log="$diagnostic_dir/user-session-diagnostics.log"
serial_device="/dev/ttyS0"

# The helper is shipped in the ISO but is a no-op on physical machines.
if ! systemd-detect-virt --quiet --vm 2>/dev/null || [ ! -c "$serial_device" ]; then
    exit 0
fi

deadline=$(( $(date +%s) + 180 ))
while [ "$(date +%s)" -lt "$deadline" ]; do
    if pgrep -u "$(id -u)" -x xfce4-panel >/dev/null 2>&1 &&
        pgrep -u "$(id -u)" -x xfwm4 >/dev/null 2>&1 &&
        pgrep -u "$(id -u)" -x xfdesktop >/dev/null 2>&1; then
        # Wait for the desktop components to render before recording readiness.
        sleep 10
        umask 077
        {
            printf '%s\n' '=== BLACKSTAR QEMU XFCE user-session diagnostics ==='
            date --iso-8601=ns
            printf 'uptime='
            cat /proc/uptime
            printf 'uid=%s user=%s\n' "$(id -u)" "$(id -un)"
            printf 'DISPLAY=%s\n' "$(printenv DISPLAY || echo '<unset>')"
            printf 'WAYLAND_DISPLAY=%s\n' "$(printenv WAYLAND_DISPLAY || echo '<unset>')"
            printf 'XDG_SESSION_TYPE=%s\n' "$(printenv XDG_SESSION_TYPE || echo '<unset>')"
            printf 'XDG_CURRENT_DESKTOP=%s\n' "$(printenv XDG_CURRENT_DESKTOP || echo '<unset>')"
            printf 'XDG_SESSION_ID=%s\n' "$(printenv XDG_SESSION_ID || echo '<unset>')"
            echo '--- XFCE process snapshot ---'
            ps -u "$(id -un)" -o pid,ppid,stat,comm --sort=pid || true
            echo '--- effective Xfconf channel settings ---'
            if command -v xfconf-query >/dev/null 2>&1; then
                for channel in xfce4-panel xfce4-desktop xfwm4 xsettings; do
                    echo "### channel: $channel"
                    xfconf-query -c "$channel" --list --verbose 2>&1 || true
                done
            else
                echo 'xfconf-query unavailable'
            fi
            echo '--- Xfce user configuration files ---'
            config_root="${XDG_CONFIG_HOME:-$HOME/.config}/xfce4"
            for config_file in \
                "$config_root/xfconf/xfce-perchannel-xml/xfce4-panel.xml" \
                "$config_root/xfconf/xfce-perchannel-xml/xfce4-desktop.xml" \
                "$config_root/xfconf/xfce-perchannel-xml/xfwm4.xml" \
                "$config_root/xfce4/panel/whiskermenu-1.rc"; do
                if [ -s "$config_file" ]; then
                    echo "### $config_file"
                    stat -c 'owner=%U:%G mode=%a size=%s' "$config_file" 2>&1 || true
                    sed -n '1,180p' "$config_file"
                else
                    echo "MISSING_OR_EMPTY: $config_file"
                fi
            done
            echo '--- Xfce/desktop session bus names ---'
            if command -v busctl >/dev/null 2>&1; then
                busctl --user --no-pager list 2>&1 | grep -Ei 'xfce|xfwm|thunar' || true
            else
                echo 'busctl unavailable'
            fi
            echo '--- user journal (last 250 entries, monotonic timestamps) ---'
            if command -v journalctl >/dev/null 2>&1; then
                journalctl --user --boot --no-pager --output=short-monotonic --lines=250 || true
            else
                echo 'journalctl unavailable'
            fi
        } >"$user_log" 2>&1
        chmod 0600 "$user_log"
        : >"$marker"
        chmod 0600 "$marker"
        exit 0
    fi
    sleep 1
done

echo "XFCE desktop components did not become ready within 180 seconds." >&2
exit 1
EOF
chmod 0755 "$MARKER_HELPER"

cat >"$EMIT_HELPER" <<'EOF'
#!/bin/sh
set -eu

case "${1:-}" in
    --snapshot-only) emit_ready=false ;;
    --session-ready) emit_ready=true ;;
    *) echo "Uso: $0 --snapshot-only|--session-ready" >&2; exit 2 ;;
esac

serial_device="/dev/ttyS0"
diagnostic_dir="/run/blackstar-qemu"
user_log="$diagnostic_dir/user-session-diagnostics.log"

[ -c "$serial_device" ] || exit 1
exec >>"$serial_device" 2>&1

printf '%s\n' 'BLACKSTAR_QEMU_DIAGNOSTICS_BEGIN'
printf '%s\n' '=== BLACKSTAR QEMU system diagnostics ==='
date --iso-8601=ns
printf 'uptime='
cat /proc/uptime
echo '--- kernel and boot command line ---'
uname -a
cat /proc/cmdline
echo '--- Secure Boot firmware status ---'
if command -v mokutil >/dev/null 2>&1; then
    LC_ALL=C mokutil --sb-state || true
else
    echo 'mokutil unavailable'
fi
echo '--- failed systemd units ---'
systemctl --failed --no-pager --full || true
echo '--- display manager journal (LightDM/display-manager, monotonic timestamps) ---'
journalctl --boot --no-pager --output=short-monotonic --lines=200 \
    -u lightdm.service -u display-manager.service || true
echo '--- system journal (last 300 entries, monotonic timestamps) ---'
journalctl --boot --no-pager --output=short-monotonic --lines=300 || true
echo '--- graphics/kernel warnings (monotonic timestamps) ---'
journalctl --boot -k --no-pager --output=short-monotonic |
    grep -Ei 'segfault|llvmpipe|drm|amdgpu|i915|bochs|gpu|general protection|trap|fault' || true
echo '--- kernel configuration for desktop/live features ---'
kernel_config="/boot/config-$(uname -r)"
if [ -r "$kernel_config" ]; then
    grep -E '^(CONFIG_DRM_BOCHS|CONFIG_USER_NS|CONFIG_MEMCG|CONFIG_ZRAM)=' "$kernel_config" || true
else
    echo "Kernel config not available: $kernel_config"
fi
echo '--- PCI display devices and bound drivers ---'
if command -v lspci >/dev/null 2>&1; then
    lspci -nnk | grep -A4 -Ei 'VGA compatible controller|Display controller|3D controller' || true
else
    echo 'lspci unavailable'
fi
echo '--- DRM device nodes ---'
if [ -d /dev/dri ]; then
    ls -la /dev/dri
else
    echo '/dev/dri is absent'
fi
echo '--- relevant process snapshot ---'
ps -eo pid,ppid,user,stat,comm --sort=pid |
    grep -Ei '(^[[:space:]]*PID|lightdm|Xorg|Xwayland|xfce4-panel|xfwm4|xfdesktop|llvmpipe)' || true
echo '--- coredump index ---'
if command -v coredumpctl >/dev/null 2>&1; then
    coredumpctl --no-pager list || true
else
    echo 'coredumpctl unavailable; systemd-coredump is not installed in this image.'
fi
echo '--- user-session diagnostics collected inside XFCE ---'
if [ -s "$user_log" ]; then
    cat "$user_log"
else
    echo 'User-session diagnostics file is absent or empty.'
fi
printf '%s\n' 'BLACKSTAR_QEMU_DIAGNOSTICS_END'

# The host watches for this line and stops only after diagnostics reach serial.
if [ "$emit_ready" = true ]; then
    printf 'BLACKSTAR_QEMU_XFCE_SESSION_READY kernel=%s\n' "$(uname -r)"
fi
EOF
chmod 0755 "$EMIT_HELPER"

cat >"$TMPFILES" <<'EOF'
d /run/blackstar-qemu 1777 root root -
EOF
chmod 0644 "$TMPFILES"

cat >"$SERVICE" <<'EOF'
[Unit]
Description=BRASIL Linux QEMU diagnostic XFCE session readiness
ConditionVirtualization=vm
ConditionPathExists=/dev/ttyS0
Wants=blackstar-qemu-diagnostics.service
After=blackstar-qemu-diagnostics.service

[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=/usr/local/libexec/blackstar-qemu-emit-xfce-session --session-ready
TimeoutStartSec=45s
EOF
chmod 0644 "$SERVICE"

cat >"$DIAGNOSTICS_SERVICE" <<'EOF'
[Unit]
Description=BRASIL Linux QEMU diagnostic snapshot before XFCE readiness
ConditionVirtualization=vm
ConditionPathExists=/dev/ttyS0
ConditionPathExists=!/run/blackstar-qemu/xfce-session-ready

[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=/usr/local/libexec/blackstar-qemu-emit-xfce-session --snapshot-only
TimeoutStartSec=45s
EOF
chmod 0644 "$DIAGNOSTICS_SERVICE"

cat >"$DIAGNOSTICS_TIMER" <<'EOF'
[Unit]
Description=Capture BRASIL Linux QEMU guest diagnostics before the boot-test timeout
ConditionVirtualization=vm
ConditionPathExists=/dev/ttyS0

[Timer]
OnBootSec=120s
AccuracySec=1s
Unit=blackstar-qemu-diagnostics.service

[Install]
WantedBy=timers.target
EOF
chmod 0644 "$DIAGNOSTICS_TIMER"

cat >"$PATH_UNIT" <<'EOF'
[Unit]
Description=Watch for the BRASIL Linux QEMU XFCE session marker
ConditionVirtualization=vm
ConditionPathExists=/dev/ttyS0

[Path]
PathExists=/run/blackstar-qemu/xfce-session-ready
Unit=blackstar-qemu-xfce-readiness.service

[Install]
WantedBy=graphical.target
EOF
chmod 0644 "$PATH_UNIT"

cat >"$AUTOSTART" <<'EOF'
[Desktop Entry]
Type=Application
Name=BRASIL Linux QEMU diagnostic session marker
Comment=Internal readiness marker used only by QEMU diagnostic images
Exec=/usr/local/libexec/blackstar-qemu-mark-xfce-session
OnlyShowIn=XFCE;
NoDisplay=true
Terminal=false
EOF
chmod 0644 "$AUTOSTART"

ln -s /usr/lib/systemd/system/blackstar-qemu-xfce-readiness.path "$PATH_LINK"
ln -s /usr/lib/systemd/system/blackstar-qemu-diagnostics.timer "$TIMER_LINK"

for path in "$SERVICE" "$DIAGNOSTICS_SERVICE" "$DIAGNOSTICS_TIMER" "$PATH_UNIT" "$TMPFILES" "$AUTOSTART" "$MARKER_HELPER" "$EMIT_HELPER"; do
    [[ -s "$path" ]] || {
        echo "Arquivo de prontidão QEMU não foi criado: $path" >&2
        exit 1
    }
done
[[ -L "$PATH_LINK" && -L "$TIMER_LINK" ]] || {
    echo "Unidades de prontidão/diagnóstico QEMU não foram habilitadas corretamente." >&2
    exit 1
}

echo "Marcador de prontidão XFCE instalado; só atua em VMs com porta serial."
