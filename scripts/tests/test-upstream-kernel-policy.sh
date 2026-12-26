#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
BUILDER="$ROOT/scripts/build-upstream-kernel-deb.sh"
APT_BUILDER="$ROOT/scripts/build-apt-repository.sh"
WORKFLOW="$ROOT/.github/workflows/publish-upstream-kernel-apt.yml"

[[ -s "$BUILDER" && -s "$APT_BUILDER" && -s "$WORKFLOW" ]] || {
    echo "Fluxo de empacotamento upstream 6.18 incompleto." >&2
    exit 1
}

grep -Fq 'https://cdn.kernel.org/pub/linux/kernel/v6.x' "$BUILDER"
grep -Fq '647F28654894E3BD457199BE38DBBDC86092693E' "$BUILDER"
grep -Fq 'linux-$VERSION.tar.sign' "$BUILDER"
grep -Fq 'xz -cd "$ARCHIVE"' "$BUILDER"
grep -Fq 'gpg --batch --homedir "$GNUPG_HOME" --status-fd 1 --verify "$SIGNATURE" -' "$BUILDER"
grep -Fq 'make ARCH=x86_64 x86_64_defconfig' "$BUILDER"
grep -Fq 'KDEB_PKGVERSION="$DEBIAN_PACKAGE_VERSION"' "$BUILDER"
grep -Fq 'CONFIG_MODULE_SIG_ALL=y' "$BUILDER"
grep -Fq 'sbsign --key' "$BUILDER"
grep -Fq 'sbverify --cert' "$BUILDER"
grep -Fq 'linux-brasil-6.18' "$BUILDER"
grep -Fq 'linux-image-$KERNEL_RELEASE' "$BUILDER"
grep -Fq 'linux-headers-$KERNEL_RELEASE' "$BUILDER"

if grep -Eq 'git apply|patch[[:space:]]+-p[0-9]|quilt[[:space:]]+push|git am' "$BUILDER"; then
    echo "O fluxo upstream não deve aplicar patches." >&2
    exit 1
fi

grep -Fq 'KERNEL_PACKAGE_DIR' "$APT_BUILDER"
grep -Fq 'linux-image-6.18.' "$APT_BUILDER"
grep -Fq 'linux-headers-6.18.' "$APT_BUILDER"
grep -Fq 'linux-brasil-6.18' "$APT_BUILDER"
grep -Fq 'apt-get update' "$ROOT/scripts/tests/test-build-apt-repository.sh"
grep -Fq 'linux-brasil-6.18' "$ROOT/scripts/tests/test-build-apt-repository.sh"

grep -Fq 'https://www.kernel.org/releases.json' "$WORKFLOW"
grep -Fq 'moniker == "longterm"' "$WORKFLOW"
grep -Fq 'KERNEL_MOK_SIGNING_PEM' "$WORKFLOW"
grep -Fq 'APT_REPO_SIGNING_PRIVATE_KEY' "$WORKFLOW"
grep -Fq 'APT_REPO_SIGNING_PASSPHRASE' "$WORKFLOW"
grep -Fq 'actions/upload-pages-artifact@' "$WORKFLOW"
grep -Fq 'actions/deploy-pages@' "$WORKFLOW"
grep -Fq 'pages: write' "$WORKFLOW"
grep -Fq 'id-token: write' "$WORKFLOW"

if grep -Eq '^  pull_request:|^  push:' "$WORKFLOW"; then
    echo "A publicação assinada não deve executar em PR ou em branches não confiáveis." >&2
    exit 1
fi

echo "Política upstream 6.18: fonte kernel.org, assinatura PGP fixada, ausência de patches, assinatura Secure Boot e publicação APT conferidas."
