#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

MIGRATOR="$ROOT/scripts/brasil-kernel-migrate.sh"
KERNEL_RELEASE="6.12.0-1-amd64"
FIXTURE="$TMP/root"
BIN="$TMP/bin"
PACKAGES="$TMP/installed-packages.txt"
APT_LOG="$TMP/apt-get.log"
SYSTEMCTL_LOG="$TMP/systemctl.log"
MOKUTIL_LOG="$TMP/mokutil.log"

mkdir -p \
    "$BIN" \
    "$FIXTURE/boot/grub" \
    "$FIXTURE/lib/modules/$KERNEL_RELEASE" \
    "$FIXTURE/etc/default" \
    "$FIXTURE/etc/initramfs/post-update.d" \
    "$FIXTURE/usr/share/keyrings" \
    "$FIXTURE/usr/lib/systemd/system"

printf 'debian kernel\n' >"$FIXTURE/boot/vmlinuz-$KERNEL_RELEASE"
printf 'initramfs\n' >"$FIXTURE/boot/initrd.img-$KERNEL_RELEASE"
printf 'GRUB_TIMEOUT=5\nGRUB_TOP_LEVEL="/boot/vmlinuz-6.18.71-brasil"\n' >"$FIXTURE/etc/default/grub"
printf 'old public MOK certificate\n' >"$FIXTURE/usr/share/keyrings/brasil-linux-kernel-mok.der"
cat >"$FIXTURE/etc/initramfs/post-update.d/brasil-grub-default" <<'HOOK'
#!/bin/sh
HELPER="/usr/libexec/brasil-linux-kernel-grub-default"
exec "$HELPER" --select
HOOK
chmod 0755 "$FIXTURE/etc/initramfs/post-update.d/brasil-grub-default"
cp "$ROOT/build/brasil-release/brasil-kernel-transition-cleanup.service" \
    "$FIXTURE/usr/lib/systemd/system/brasil-kernel-transition-cleanup.service"

cat >"$PACKAGES" <<'PACKAGES'
linux-image-amd64
linux-image-6.12.0-1-amd64
linux-brasil-6.18
linux-image-6.18.71-brasil
linux-headers-6.18.71-brasil
brasil-linux-kernel-mok
PACKAGES

cat >"$BIN/dpkg-query" <<'DPKG_QUERY'
#!/usr/bin/env bash
set -eu
PACKAGES_FILE="$BRASIL_KERNEL_MIGRATION_TEST_PACKAGES"

if [[ "$1" == "-S" ]]; then
    path="$2"
    case "$path" in
        */etc/initramfs/post-update.d/brasil-grub-default)
            printf 'brasil-linux-kernel-mok: %s\n' "$path"
            exit 0
            ;;
        */boot/vmlinuz-6.12.0-1-amd64)
            printf 'linux-image-6.12.0-1-amd64: %s\n' "$path"
            exit 0
            ;;
    esac
    exit 1
fi

if [[ "$1" == "-W" ]]; then
    format="$2"
    if [[ "$format" == *"db:Status-Abbrev"* ]]; then
        while IFS= read -r package; do
            [[ -n "$package" ]] || continue
            printf '%s\t ii \n' "$package"
        done <"$PACKAGES_FILE"
        exit 0
    fi
    if [[ "$format" == *"Status"* && "$#" -ge 3 ]]; then
        package="$3"
        if grep -Fxq "$package" "$PACKAGES_FILE"; then
            echo "install ok installed"
            exit 0
        fi
    fi
fi

exit 1
DPKG_QUERY

cat >"$BIN/update-grub" <<'UPDATE_GRUB'
#!/usr/bin/env bash
set -Eeuo pipefail
root="$BRASIL_KERNEL_MIGRATION_ROOT"
default_file="$root/etc/default/grub"
config="$root/boot/grub/grub.cfg"
top="$(sed -n 's/^GRUB_TOP_LEVEL="\(.*\)"$/\1/p' "$default_file" | tail -n 1)"
[[ -n "$top" ]]
printf 'menuentry "Debian kernel" { linux %s; initrd /boot/initrd.img-%s; }\n' \
    "$top" "${top##*/vmlinuz-}" >"$config"
UPDATE_GRUB

cat >"$BIN/apt-get" <<'APT_GET'
#!/usr/bin/env bash
set -Eeuo pipefail
printf '%s\n' "$*" >>"$BRASIL_KERNEL_MIGRATION_TEST_APT_LOG"
purge=false
for package in "$@"; do
    if [[ "$package" == "purge" ]]; then
        purge=true
        continue
    fi
    if [[ "$purge" == true && "$package" =~ ^(linux-brasil-6\.18|linux-image-.*-brasil|linux-headers-.*-brasil|brasil-linux-kernel-mok)$ ]]; then
        temporary="${BRASIL_KERNEL_MIGRATION_TEST_PACKAGES}.tmp"
        grep -Fvx "$package" "$BRASIL_KERNEL_MIGRATION_TEST_PACKAGES" >"$temporary" || true
        mv "$temporary" "$BRASIL_KERNEL_MIGRATION_TEST_PACKAGES"
    fi
done
APT_GET

cat >"$BIN/systemctl" <<'SYSTEMCTL'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$BRASIL_KERNEL_MIGRATION_TEST_SYSTEMCTL_LOG"
SYSTEMCTL

cat >"$BIN/mokutil" <<'MOKUTIL'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$BRASIL_KERNEL_MIGRATION_TEST_MOKUTIL_LOG"
[[ "$1" == "--delete" && -s "$2" ]]
MOKUTIL

chmod 0755 "$BIN/"*
export BRASIL_KERNEL_MIGRATION_TEST_MODE=1
export BRASIL_KERNEL_MIGRATION_ROOT="$FIXTURE"
export BRASIL_KERNEL_MIGRATION_RUNNING_RELEASE="6.18.71-brasil"
export BRASIL_KERNEL_MIGRATION_DPKG_QUERY="$BIN/dpkg-query"
export BRASIL_KERNEL_MIGRATION_UPDATE_GRUB="$BIN/update-grub"
export BRASIL_KERNEL_MIGRATION_APT_GET="$BIN/apt-get"
export BRASIL_KERNEL_MIGRATION_SYSTEMCTL="$BIN/systemctl"
export BRASIL_KERNEL_MIGRATION_MOKUTIL="$BIN/mokutil"
export BRASIL_KERNEL_MIGRATION_TEST_PACKAGES="$PACKAGES"
export BRASIL_KERNEL_MIGRATION_TEST_APT_LOG="$APT_LOG"
export BRASIL_KERNEL_MIGRATION_TEST_SYSTEMCTL_LOG="$SYSTEMCTL_LOG"
export BRASIL_KERNEL_MIGRATION_TEST_MOKUTIL_LOG="$MOKUTIL_LOG"

bash -n "$MIGRATOR"

# Phase one selects the verified Debian kernel but never purges while the
# old custom kernel is still running.
bash "$MIGRATOR" --stage
grep -Fqx "GRUB_TOP_LEVEL=\"/boot/vmlinuz-$KERNEL_RELEASE\"" "$FIXTURE/etc/default/grub"
grep -Fq "vmlinuz-$KERNEL_RELEASE" "$FIXTURE/boot/grub/grub.cfg"
[[ "$(cat "$FIXTURE/var/lib/brasil-linux/kernel-transition/pending-reboot")" == "$KERNEL_RELEASE" ]]
[[ ! -e "$FIXTURE/etc/initramfs/post-update.d/brasil-grub-default" ]]
[[ -s "$FIXTURE/var/lib/brasil-linux/kernel-transition/brasil-linux-kernel-mok.der" ]]
[[ "$(readlink "$FIXTURE/etc/systemd/system/multi-user.target.wants/brasil-kernel-transition-cleanup.service")" == \
    "/usr/lib/systemd/system/brasil-kernel-transition-cleanup.service" ]]

# A service run before the requested Debian kernel is active must do nothing.
bash "$MIGRATOR" --cleanup
grep -Fxq "linux-brasil-6.18" "$PACKAGES"
[[ ! -s "$APT_LOG" ]]

# Phase two is allowed only after the exact Debian image recorded in phase one
# is running and its package, initramfs, modules and GRUB entry are verified.
export BRASIL_KERNEL_MIGRATION_RUNNING_RELEASE="$KERNEL_RELEASE"
bash "$MIGRATOR" --cleanup
if grep -Eq '^(linux-brasil-6\.18|linux-image-.*-brasil|linux-headers-.*-brasil|brasil-linux-kernel-mok)$' "$PACKAGES"; then
    echo "A limpeza deixou pacotes do kernel BRASIL instalados." >&2
    exit 1
fi
grep -Fxq "linux-image-amd64" "$PACKAGES"
grep -Fxq "linux-image-6.12.0-1-amd64" "$PACKAGES"
[[ -s "$FIXTURE/var/lib/brasil-linux/kernel-transition/completed" ]]
[[ ! -e "$FIXTURE/var/lib/brasil-linux/kernel-transition/pending-reboot" ]]
[[ ! -e "$FIXTURE/etc/systemd/system/multi-user.target.wants/brasil-kernel-transition-cleanup.service" ]]

# Removing an enrolled key is a separate, explicit request and remains
# interactive so only the BRASIL certificate is queued for MokManager.
bash "$MIGRATOR" --remove-mok-key
grep -Fq -- "--delete $FIXTURE/var/lib/brasil-linux/kernel-transition/brasil-linux-kernel-mok.der" "$MOKUTIL_LOG"
[[ -s "$FIXTURE/var/lib/brasil-linux/kernel-transition/brasil-linux-kernel-mok.der" ]]

echo "Migração de kernel existente: seleção GRUB, reboot obrigatório, remoção condicionada ao kernel ativo e solicitação MOK separada aprovados."
