#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
HELPER="$ROOT/scripts/brasil-linux-kernel-grub-default.sh"
HOOK="$ROOT/build/brasil-kernel-mok/brasil-grub-default"
BUILDER="$ROOT/scripts/build-upstream-kernel-deb.sh"
ROOT_HELPER="$ROOT/scripts/brasil-linux-kernel-mok-root.sh"

fail() {
    echo "ERRO: $*" >&2
    exit 1
}

for file in "$HELPER" "$HOOK" "$BUILDER" "$ROOT_HELPER"; do
    [[ -s "$file" ]] || fail "Arquivo necessário à atualização automática do GRUB ausente: $file"
done

bash -n "$HELPER"
bash -n "$HOOK"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
BOOT="$TMP/boot"
ETC="$TMP/etc/default"
BIN="$TMP/bin"
STATE="$TMP/state"
mkdir -p "$BOOT" "$ETC" "$BIN" "$STATE"
printf "test certificate fixture\n" >"$TMP/mok.der"

cat >"$BIN/mokutil" <<'STUB'
#!/usr/bin/env bash
set -Eeuo pipefail
case "${1:-}" in
    --sb-state)
        if [[ -e "${BRASIL_TEST_STATE_DIR:?}/secureboot-enabled" ]]; then
            echo "SecureBoot enabled"
        else
            echo "SecureBoot disabled"
        fi
        ;;
    --test-key)
        if [[ -e "${BRASIL_TEST_STATE_DIR:?}/mok-enrolled" ]]; then
            echo " is already enrolled"
            exit 0
        fi
        echo " is not enrolled"
        exit 1
        ;;
    *) exit 2 ;;
esac
STUB

cat >"$BIN/update-grub" <<'STUB'
#!/usr/bin/env bash
set -Eeuo pipefail
printf 'update-grub\n' >>"${BRASIL_TEST_UPDATE_LOG:?}"
[[ ! -e "${BRASIL_TEST_STATE_DIR:?}/fail-update" ]]
STUB
chmod 0755 "$BIN/mokutil" "$BIN/update-grub"

add_kernel() {
    local release="$1"
    printf "kernel image fixture\n" >"$BOOT/vmlinuz-$release"
    printf "initramfs fixture\n" >"$BOOT/initrd.img-$release"
}

add_kernel '6.12.122+deb13-amd64'
add_kernel '6.12.128+deb13-amd64'
# An image without its matching initramfs must never become the default.
: >"$BOOT/vmlinuz-6.12.999+deb13-amd64"
add_kernel '6.18.71-brasil'

cat >"$ETC/grub" <<'GRUB'
GRUB_DEFAULT=0
GRUB_TIMEOUT=5
# Keep this user's note.
# GRUB_TOP_LEVEL="/boot/vmlinuz-commented"
GRUB_TOP_LEVEL="/boot/vmlinuz-6.12.122+deb13-amd64"
GRUB
chmod 0640 "$ETC/grub"

export BRASIL_GRUB_BOOT_DIR="$BOOT"
export BRASIL_GRUB_DEFAULT_FILE="$ETC/grub"
export BRASIL_GRUB_MOK_CERT="$TMP/mok.der"
export BRASIL_GRUB_MOKUTIL="$BIN/mokutil"
export BRASIL_GRUB_UPDATE_COMMAND="$BIN/update-grub"
export BRASIL_TEST_STATE_DIR="$STATE"
export BRASIL_TEST_UPDATE_LOG="$TMP/update-grub.log"

# Until the MOK key is confirmed by firmware, the newest bootable Debian
# kernel must remain first even when a newer BRASIL kernel is installed.
bash -x "$HELPER" --refresh
printf "GRUB default fixture after first refresh:\n" >&2
cat "$ETC/grub" >&2
printf "update-grub log:\n" >&2
cat "$TMP/update-grub.log" >&2
grep -Fqx 'GRUB_TOP_LEVEL="/boot/vmlinuz-6.12.128+deb13-amd64"' "$ETC/grub"
grep -Fqx '# Keep this user'\''s note.' "$ETC/grub"
grep -Fqx '# GRUB_TOP_LEVEL="/boot/vmlinuz-commented"' "$ETC/grub"
[[ "$(grep -c '^[[:space:]]*GRUB_TOP_LEVEL=' "$ETC/grub")" == "1" ]]
[[ "$(wc -l <"$TMP/update-grub.log")" == "1" ]]

# Re-running without a newer kernel is idempotent and does not regenerate GRUB.
bash "$HELPER" --refresh
[[ "$(wc -l <"$TMP/update-grub.log")" == "1" ]]

# Secure Boot alone is insufficient: without the enrolled MOK the signed
# Debian kernel remains the default, even though a BRASIL kernel is installed.
touch "$STATE/secureboot-enabled"
bash "$HELPER" --refresh
grep -Fqx 'GRUB_TOP_LEVEL="/boot/vmlinuz-6.12.128+deb13-amd64"' "$ETC/grub"
[[ "$(wc -l <"$TMP/update-grub.log")" == "1" ]]

# Once Secure Boot is enabled and the MOK is enrolled, the newest BRASIL
# kernel with a complete initramfs becomes the default automatically.
touch "$STATE/secureboot-enabled" "$STATE/mok-enrolled"
add_kernel '6.18.76-brasil'
: >"$BOOT/vmlinuz-6.18.99-brasil"
bash "$HELPER" --refresh
grep -Fqx 'GRUB_TOP_LEVEL="/boot/vmlinuz-6.18.76-brasil"' "$ETC/grub"
[[ "$(wc -l <"$TMP/update-grub.log")" == "2" ]]

# If GRUB regeneration fails, restore the previous known-good configuration.
add_kernel '6.18.77-brasil'
touch "$STATE/fail-update"
if bash "$HELPER" --refresh >/dev/null 2>&1; then
    fail "A falha simulada de update-grub foi ignorada."
fi
grep -Fqx 'GRUB_TOP_LEVEL="/boot/vmlinuz-6.18.76-brasil"' "$ETC/grub"
rm -f "$STATE/fail-update"

# If Secure Boot is turned off or the MOK is no longer enrolled, fail closed
# and return to the latest Debian kernel instead of preferring the BRASIL one.
rm -f "$STATE/mok-enrolled" "$STATE/secureboot-enabled"
bash "$HELPER" --select
grep -Fqx 'GRUB_TOP_LEVEL="/boot/vmlinuz-6.12.128+deb13-amd64"' "$ETC/grub"

# The initramfs hook changes the preference only; Debian's zz-update-grub
# remains responsible for rebuilding grub.cfg after the hook completes.
grep -Fq 'run-parts' "$HOOK"
grep -Fq 'exec bash "$HELPER" --select' "$HOOK"
grep -Fq '/etc/initramfs/post-update.d' "$BUILDER"
grep -Fq 'brasil-grub-default' "$BUILDER"
grep -Fq 'brasil-linux-kernel-grub-default.sh' "$BUILDER"
grep -Fq 'DEBIAN/postinst' "$BUILDER"
grep -Fq 'GRUB_DEFAULT_HELPER' "$ROOT_HELPER"

echo "GRUB kernel default: selects newest bootable Debian kernel before MOK enrollment, latest BRASIL kernel after enrollment, and restores config on update-grub failure."
