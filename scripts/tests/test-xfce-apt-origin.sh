#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$ROOT"

HOOK="build/hooks/9900-verify-brasil-kernel-apt-origin.hook.chroot"
BUILDER="scripts/build-base-iso.sh"
CONTROL="build/brasil-xfce-branding/control"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

fail() {
    echo "ERRO: $*" >&2
    exit 1
}

[[ -s "$HOOK" && -s "$BUILDER" && -s "$CONTROL" ]] ||
    fail "Hook APT, builder ou metadados Xfce ausentes."

EXPECTED_VERSION="$(awk -F ': ' '$1 == "Version" { print $2; exit }' "$CONTROL")"
[[ "$EXPECTED_VERSION" =~ ^[0-9][A-Za-z0-9.+:~_-]*$ ]] ||
    fail "Versão esperada inválida em $CONTROL."

for required in \
    'apt-cache policy brasil-xfce-branding' \
    'xfce-branding-apt-policy.txt' \
    'xfce-branding-expected-version' \
    'Candidate:' \
    'https://brasillinuxoficial.github.io/BRASIL-LINUX'; do
    grep -Fq "$required" "$HOOK" || fail "Hook sem verificação APT obrigatória: $required."
done
for required in \
    'xfce-branding-expected-version' \
    'xfce-branding-apt-policy.txt' \
    'xfce-rootfs-version'; do
    grep -Fq "$required" "$BUILDER" || fail "Builder da ISO sem integração APT Xfce: $required."
done
if grep -Fq 'apt-cache policy brasil-xfce-branding' "$BUILDER"; then
    fail "O builder não pode consultar apt-cache depois que lb chroot limpa as fontes e os índices."
fi

FAKE_BIN="$TMP/bin"
mkdir -p "$FAKE_BIN"
cat >"$FAKE_BIN/apt-cache" <<'EOF'
#!/bin/sh
set -eu
[ "${1:-}" = policy ] || exit 2
case "${2:-}" in
    linux-brasil-6.18)
        cat <<'POLICY'
linux-brasil-6.18:
  Installed: 6.18.71-5
  Candidate: 6.18.71-5
  Version table:
 *** 6.18.71-5 500
        500 https://brasillinuxoficial.github.io/BRASIL-LINUX trixie/main amd64 Packages
POLICY
        ;;
    brasil-xfce-branding)
        printf 'brasil-xfce-branding:\n  Installed: (none)\n  Candidate: %s\n  Version table:\n' "${FAKE_XFCE_CANDIDATE:-1.0.4}"
        printf ' *** %s 500\n' "${FAKE_XFCE_CANDIDATE:-1.0.4}"
        if [ "${FAKE_XFCE_ORIGIN:-yes}" = yes ]; then
            printf '        500 https://brasillinuxoficial.github.io/BRASIL-LINUX trixie/main amd64 Packages\n'
        else
            printf '        500 https://example.invalid/debian trixie/main amd64 Packages\n'
        fi
        ;;
    *)
        exit 2
        ;;
esac
EOF
chmod 0755 "$FAKE_BIN/apt-cache"

run_hook() {
    local root="$1"
    local candidate="$2"
    local origin="$3"
    PATH="$FAKE_BIN:$PATH" \
        BRASIL_HOOK_ROOT="$root" \
        FAKE_XFCE_CANDIDATE="$candidate" \
        FAKE_XFCE_ORIGIN="$origin" \
        /bin/sh "$HOOK"
}

GOOD_ROOT="$TMP/good-root"
mkdir -p "$GOOD_ROOT/usr/share/brasil-linux"
printf '%s\n' "$EXPECTED_VERSION" >"$GOOD_ROOT/usr/share/brasil-linux/xfce-branding-expected-version"
run_hook "$GOOD_ROOT" "$EXPECTED_VERSION" yes >"$TMP/good.log" 2>&1 ||
    fail "O hook rejeitou candidatos Xfce publicados e assinados."

grep -Fq "Candidate: $EXPECTED_VERSION" "$GOOD_ROOT/var/lib/brasil-linux/xfce-branding-apt-policy.txt" ||
    fail "A evidência APT de brasil-xfce-branding não contém a versão esperada."
grep -Fq 'https://brasillinuxoficial.github.io/BRASIL-LINUX' "$GOOD_ROOT/var/lib/brasil-linux/xfce-branding-apt-policy.txt" ||
    fail "A evidência APT de brasil-xfce-branding não contém a origem BRASIL."
BAD_VERSION_ROOT="$TMP/bad-version-root"
mkdir -p "$BAD_VERSION_ROOT/usr/share/brasil-linux"
printf '%s\n' "$EXPECTED_VERSION" >"$BAD_VERSION_ROOT/usr/share/brasil-linux/xfce-branding-expected-version"
if run_hook "$BAD_VERSION_ROOT" 0.0.1 yes >"$TMP/bad-version.log" 2>&1; then
    fail "O hook aceitou uma versão Xfce diferente da versão publicada esperada."
fi

BAD_ORIGIN_ROOT="$TMP/bad-origin-root"
mkdir -p "$BAD_ORIGIN_ROOT/usr/share/brasil-linux"
printf '%s\n' "$EXPECTED_VERSION" >"$BAD_ORIGIN_ROOT/usr/share/brasil-linux/xfce-branding-expected-version"
if run_hook "$BAD_ORIGIN_ROOT" "$EXPECTED_VERSION" no >"$TMP/bad-origin.log" 2>&1; then
    fail "O hook aceitou brasil-xfce-branding sem a origem APT BRASIL assinada."
fi

echo "Validação APT Xfce: pacote de identidade com origem assinada, versão fixada e rejeição de candidatos/origens inválidos aprovado."
