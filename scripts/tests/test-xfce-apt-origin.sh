#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$ROOT"

HOOK="build/hooks/9900-verify-brasil-kernel-apt-origin.hook.chroot"
BUILDER="scripts/build-base-iso.sh"
ROOTFS_CONTROL="build/brasil-xfce-rootfs/control"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

fail() {
    echo "ERRO: $*" >&2
    exit 1
}

[[ -s "$HOOK" && -s "$BUILDER" && -s "$CONTROL" && -s "$ROOTFS_CONTROL" ]] ||
    fail "Hook APT, builder ou metadados Xfce ausentes."

EXPECTED_VERSION="$(awk -F ': ' '$1 == "Version" { print $2; exit }' "$CONTROL")"
[[ "$EXPECTED_VERSION" =~ ^[0-9][A-Za-z0-9.+:~_-]*$ ]] ||
    fail "Versão esperada inválida em $CONTROL."

grep -Fq 'apt-cache policy brasil-xfce-branding' "$HOOK" ||
    fail "O hook precisa validar o candidato Xfce antes da limpeza das fontes APT."
grep -Fq 'xfce-branding-apt-policy.txt' "$HOOK" ||
    fail "O hook precisa preservar a evidência da política APT Xfce."
grep -Fq 'xfce-branding-expected-version' "$HOOK" ||
    fail "O hook precisa comparar com a versão esperada pelo pacote do repositório."
grep -Fq 'xfce-branding-expected-version' "$BUILDER" ||
    fail "O builder precisa preparar a versão do pacote antes de lb chroot."
grep -Fq 'xfce-branding-apt-policy.txt' "$BUILDER" ||
    fail "O builder precisa consumir a política registrada pelo hook."
grep -Fq 'apt-cache policy brasil-xfce-rootfs' "$HOOK" ||
    fail "O hook precisa validar o manifesto APT da imagem Xfce pré-construída."
grep -Fq 'xfce-rootfs-apt-policy.txt' "$HOOK" ||
    fail "O hook precisa preservar a evidência APT do SquashFS."
grep -Fq 'xfce-rootfs-version' "$HOOK" ||
    fail "O hook precisa fixar a versão do SquashFS publicada."
grep -Fq 'xfce-rootfs-version' "$BUILDER" ||
    fail "O builder da ISO precisa transportar a versão do manifesto para o Live."
if grep -Fq 'apt-cache policy brasil-xfce-branding' "$BUILDER"; then
    fail "O builder não pode consultar apt-cache após lb chroot limpar as fontes e os índices."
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
brasil-xfce-rootfs)
    printf 'brasil-xfce-rootfs:\n  Installed: (none)\n  Candidate: %s\n  Version table:\n' "${FAKE_ROOTFS_CANDIDATE:-1.0.0+build123.attempt1}"
    printf ' *** %s 500\n' "${FAKE_ROOTFS_CANDIDATE:-1.0.0+build123.attempt1}"
    if [ "${FAKE_ROOTFS_ORIGIN:-yes}" = yes ]; then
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
        FAKE_ROOTFS_CANDIDATE="${4:-1.0.0+build123.attempt1}" \
        FAKE_ROOTFS_ORIGIN="${5:-yes}" \
}

GOOD_ROOT="$TMP/good-root"
mkdir -p "$GOOD_ROOT/usr/share/brasil-linux"
printf '%s\n' "$EXPECTED_VERSION" >"$GOOD_ROOT/usr/share/brasil-linux/xfce-branding-expected-version"
run_hook "$GOOD_ROOT" "$EXPECTED_VERSION" yes >"$TMP/good.log" 2>&1 ||
    fail "O hook rejeitou um candidato Xfce publicado e assinado."

grep -Fq "Candidate: $EXPECTED_VERSION" "$GOOD_ROOT/var/lib/brasil-linux/xfce-branding-apt-policy.txt" ||
    fail "A evidência APT gravada não contém a versão esperada."
grep -Fq 'https://brasillinuxoficial.github.io/BRASIL-LINUX' "$GOOD_ROOT/var/lib/brasil-linux/xfce-branding-apt-policy.txt" ||
    fail "A evidência APT gravada não contém a origem BRASIL."

grep -Fq 'Candidate: 1.0.0+build123.attempt1' "$GOOD_ROOT/var/lib/brasil-linux/xfce-rootfs-apt-policy.txt" ||
    fail "A evidência APT do SquashFS não contém a versão publicada."
grep -Fq 'https://brasillinuxoficial.github.io/BRASIL-LINUX' "$GOOD_ROOT/var/lib/brasil-linux/xfce-rootfs-apt-policy.txt" ||
    fail "A imagem SquashFS não foi confirmada na origem APT BRASIL."
[[ "$(cat "$GOOD_ROOT/var/lib/brasil-linux/xfce-rootfs-version")" == 1.0.0+build123.attempt1 ]] ||
    fail "A versão da imagem Xfce não foi fixada pelo hook."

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
    fail "O hook aceitou a versão Xfce sem a origem APT BRASIL assinada."
fi

echo "Validação APT Xfce: branding e manifesto SquashFS com origem assinada, versão fixada e rejeição de candidatos/origens inválidos aprovados."
echo "Validação APT Xfce: versão exata, origem assinada e rejeição de versão/origem incorretas aprovadas."
