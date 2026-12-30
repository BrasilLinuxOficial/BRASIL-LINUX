#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
ASSISTANT="$ROOT/scripts/brasil-linux-kernel-mok-assistant.sh"
ROOT_HELPER="$ROOT/scripts/brasil-linux-kernel-mok-root.sh"
GRUB_HELPER="$ROOT/scripts/brasil-linux-kernel-grub-default.sh"
PACKAGE_BUILDER="$ROOT/scripts/build-upstream-kernel-deb.sh"
ISO_BUILDER="$ROOT/scripts/build-base-iso.sh"
DESKTOP="$ROOT/build/brasil-kernel-mok/assistant.desktop"
AUTOSTART="$ROOT/build/brasil-kernel-mok/autostart.desktop"

fail() {
    echo "ERRO: $*" >&2
    exit 1
}

for file in "$ASSISTANT" "$ROOT_HELPER" "$GRUB_HELPER" "$PACKAGE_BUILDER" "$ISO_BUILDER" "$DESKTOP" "$AUTOSTART"; do
    [[ -s "$file" ]] || fail "Arquivo necessário ao assistente MOK ausente: $file"
done

bash -n "$ASSISTANT"
bash -n "$ROOT_HELPER"
bash -n "$GRUB_HELPER"
grep -Fq 'mokutil --sb-state' "$ASSISTANT"
grep -Fq 'mok_key_is_enrolled' "$ASSISTANT"
grep -Fq "grep -Fq 'is already enrolled'" "$ASSISTANT"
grep -Fq 'result="$(mokutil --test-key "$CERT" 2>&1 || true)"' "$ASSISTANT"
grep -Fq 'result="$(mokutil --test-key "$CERT" 2>&1 || true)"' "$ROOT_HELPER"
grep -Fq 'openssl passwd -6 -salt "$SALT" -stdin' "$ASSISTANT"
grep -Fq 'openssl rand -hex 8' "$ASSISTANT"
grep -Fq 'printf' "$ASSISTANT"
grep -Fq 'pkexec "$ROOT_HELPER" enroll' "$ASSISTANT"
grep -Fq 'pkexec "$ROOT_HELPER" activate' "$ASSISTANT"
grep -Fq 'PASSWORD_HASH="$(cat)"' "$ROOT_HELPER"
grep -Fq 'SecureBoot enabled' "$ASSISTANT"
grep -Fq "grep -qw 'boot=live' /proc/cmdline" "$ASSISTANT"
grep -Fq 'openssl rand -hex 8' "$ASSISTANT"
grep -Fq 'Enroll MOK' "$ASSISTANT"
grep -Fq 'Continue' "$ASSISTANT"
grep -Fq 'MokManager' "$ASSISTANT"
grep -Fq '8 a 16 dígitos' "$ASSISTANT"
grep -Fq '[[ ! "$PASSWORD" =~ ^[0-9]{8,16}$ ]]' "$ASSISTANT"
grep -Fq 'não aparecem' "$ASSISTANT"
grep -Fq 'chmod 0644 "$MOK_PACKAGE_ROOT/usr/share/keyrings/brasil-linux-kernel-mok.der"' "$PACKAGE_BUILDER"
grep -Fq 'MOK_PACKAGE_VERSION="1.1.4"' "$PACKAGE_BUILDER"
grep -Fq 'mokutil --import "$CERT" --hash-file "$ROOT_HASH"' "$ROOT_HELPER"
grep -Fq 'PKEXEC_UID' "$ROOT_HELPER"
grep -Fq 'mok_key_is_enrolled' "$ROOT_HELPER"
grep -Fq "grep -Fq 'is already enrolled'" "$ROOT_HELPER"
grep -Fq 'GRUB_DEFAULT_HELPER="/usr/libexec/brasil-linux-kernel-grub-default"' "$ROOT_HELPER"
grep -Fq 'find_latest_kernel_image' "$GRUB_HELPER"
grep -Fq 'update-grub' "$GRUB_HELPER"
grep -Fq 'find /boot -maxdepth 1 -type f -name' "$ASSISTANT"
grep -Fq 'initrd.img-$release' "$ASSISTANT"
grep -Fq '[[ "$CURRENT_TOP_LEVEL" == "$LATEST_KERNEL_IMAGE" ]]' "$ASSISTANT"
grep -Fq 'cat "$ACTIVATION_DISMISSED"' "$ASSISTANT"
grep -Fq '"$LATEST_KERNEL_IMAGE" >"$ACTIVATION_DISMISSED"' "$ASSISTANT"
grep -Fq '"$GRUB_DEFAULT_HELPER" --refresh' "$ROOT_HELPER"
grep -Fq 'Debian foi mantido como fallback' "$ROOT_HELPER"
grep -Fq 'Exec=/usr/bin/brasil-linux-kernel-mok-assistant' "$DESKTOP"
grep -Fq 'Exec=/usr/bin/brasil-linux-kernel-mok-assistant --autostart' "$AUTOSTART"
grep -Fq 'OnlyShowIn=KDE;XFCE;' "$AUTOSTART"

if grep -Eq 'if mokutil --test-key|mokutil --test-key "\$CERT" >/dev/null 2>&1' "$ASSISTANT" "$ROOT_HELPER"; then
    fail "A verificação MOK não pode depender apenas do código de saída de mokutil."
fi

if grep -Eq 'mokutil .*PASSWORD|openssl passwd .*PASSWORD|ROOT_HELPER.*HASH_FILE|HASH_FILE=|mktemp.*brasil-linux-mok' "$ASSISTANT"; then
    fail "A senha/hash não pode passar por arquivo pertencente ao usuário nem aparecer nos argumentos dos processos."
fi

grep -Fq 'brasil-linux-kernel-mok-assistant.sh' "$PACKAGE_BUILDER"
grep -Fq 'brasil-linux-kernel-mok-root.sh' "$PACKAGE_BUILDER"
grep -Fq 'brasil-linux-kernel-grub-default.sh' "$PACKAGE_BUILDER"
grep -Fq 'brasil-grub-default' "$PACKAGE_BUILDER"
grep -Fq 'DEBIAN/postinst' "$PACKAGE_BUILDER"
grep -Fq 'pkexec' "$PACKAGE_BUILDER"
grep -Fq 'kdialog | zenity' "$PACKAGE_BUILDER"
grep -Fq 'DIALOG_BACKEND=kdialog' "$ASSISTANT"
grep -Fq 'DIALOG_BACKEND=zenity' "$ASSISTANT"
grep -Fq 'zenity --question' "$ASSISTANT"
grep -Fq 'zenity --password' "$ASSISTANT"
grep -Fq 'grub2-common' "$PACKAGE_BUILDER"
grep -Fq 'brasil-linux-kernel-mok' "$ISO_BUILDER"

# Some systems report the key as enrolled but return status 1 because the
# kernel trusted keyring cannot be accessed. The enrollment message is the
# source of truth for these helpers, not mokutil's process status alone.
CERT="/usr/share/keyrings/brasil-linux-kernel-mok.der"
for detector in "$ASSISTANT" "$ROOT_HELPER"; do
    source <(sed -n '/^mok_key_is_enrolled() {/,/^}/p' "$detector")
    mokutil() {
        printf '%s\n' "Failed to access kernel trusted keyring: Required key not available"
        printf '%s\n' "/usr/share/keyrings/brasil-linux-kernel-mok.der is already enrolled"
        return 1
    }
    if ! mok_key_is_enrolled; then
        fail "A chave cadastrada não foi reconhecida quando mokutil retornou 1 com mensagem positiva: $detector"
    fi
    mokutil() {
        printf '%s\n' "/usr/share/keyrings/brasil-linux-kernel-mok.der is not enrolled"
        return 1
    }
    if mok_key_is_enrolled; then
        fail "O helper aceitou incorretamente uma chave não cadastrada: $detector"
    fi
done

if [[ "${1:-}" == "--apt-simulate" ]]; then
    apt-get -s --no-install-recommends install mokutil openssl kdialog pkexec grub2-common >/dev/null
    apt-get -s --no-install-recommends install mokutil openssl zenity pkexec grub2-common >/dev/null
fi

echo "Assistente gráfico MOK: verificação textual do estado de cadastro, fluxo de confirmação, proteção da senha e integração ao pacote verificados."
