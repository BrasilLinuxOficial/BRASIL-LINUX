#!/usr/bin/env bash
# Native Ubuntu 26.04/Xubuntu live image build entrypoint for BRASIL-LINUX.
set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "$SCRIPT_DIR/../../.." && pwd)"
AUTO_DIR="/usr/share/livecd-rootfs/live-build/auto"
MODE="${1:-build}"
WORK_DIR="${BRASIL_BUILD_DIR:-$PWD}"

case "$MODE" in
  build|--configure-only) ;;
  *)
    echo "Uso: $0 [build|--configure-only]" >&2
    exit 2
    ;;
esac

if [[ "${EUID}" -ne 0 ]]; then
  echo "Execute em um builder Ubuntu 26.04 como root." >&2
  exit 2
fi

for command in python3 gpg; do
  command -v "$command" >/dev/null || {
    echo "Dependência ausente no builder: $command" >&2
    exit 2
  }
done

for entry in clean config build; do
  [[ -x "$AUTO_DIR/$entry" ]] || {
    echo "Entry point livecd-rootfs ausente: $AUTO_DIR/$entry" >&2
    exit 2
  }
done

mkdir -p "$WORK_DIR"
WORK_DIR="$(cd -- "$WORK_DIR" && pwd)"
if [[ "$WORK_DIR" == "$REPO_ROOT" ]]; then
  echo "Use um diretório de build descartável fora do checkout do repositório." >&2
  exit 2
fi

export ARCH=amd64
export PROJECT=xubuntu
export SUBPROJECT=live
export SUITE=resolute
unset EXTRA_SNAPS

cd "$WORK_DIR"
echo "Preparando BRASIL-LINUX Ubuntu 26.04 em: $WORK_DIR"
"$AUTO_DIR/clean"
"$AUTO_DIR/config"

python3 "$SCRIPT_DIR/scripts/prepare-xubuntu-config.py" \
  --config "$WORK_DIR/config" \
  --manifests "$SCRIPT_DIR/packages"

# Mark only the disposable target chroot. The hook runs without arguments
# inside each layer; this marker prevents accidental execution on the builder.
for include_root in \
  "$WORK_DIR/config/includes.chroot_before_packages" \
  "$WORK_DIR/config/includes.chroot"; do
  install -D -m 0644 /dev/null "$include_root/etc/brasil-linux-build-hook"
done

# Install a live-build chroot hook. It runs inside each generated rootfs layer
# after package installation and before SquashFS creation.
hook_source="$SCRIPT_DIR/hooks/999-brasil-linux-remove-snap-integration.hook.chroot"
hook_target="$WORK_DIR/config/hooks/999-brasil-linux-remove-snap-integration.hook.chroot"
[[ -f "$hook_source" && ! -L "$hook_source" ]] || {
  echo "Hook de limpeza Snap ausente ou inválido: $hook_source" >&2
  exit 1
}
install -D -m 0755 "$hook_source" "$hook_target"
[[ -x "$hook_target" ]] || {
  echo "Hook Snap não foi instalado no caminho reconhecido pelo live-build Ubuntu: $hook_target" >&2
  exit 1
}
echo "Hook Snap instalado para live-build 3.0~a57: $hook_target"

# The Ubuntu archive already declares multiverse in its deb822 source.
# Do not add a second .list file: that creates duplicate apt targets and warnings.
# Keep enable-multiverse.py for explicit repair of installed systems when needed.

# Apply Linux Mint's APT pin to the final live root; Calamares inherits it.
python3 "$SCRIPT_DIR/scripts/install-nosnap-policy.py" "$WORK_DIR/config"

# Stage the verified official Google key and deb822 source into the chroot.
python3 "$SCRIPT_DIR/scripts/enable-google-chrome-repo.py" \
  "$WORK_DIR/config/includes.chroot"

# Final package-list gate immediately before invoking Canonical's build.
python3 "$SCRIPT_DIR/scripts/check-snap-free-manifests.py" \
  "$WORK_DIR"/config/package-lists/*.list.chroot*

if [[ "$MODE" == "--configure-only" ]]; then
  echo "Configuração pronta. Build de rootfs/ISO não solicitado."
  exit 0
fi

"$AUTO_DIR/build"

shopt -s nullglob
images=("$WORK_DIR"/livecd.xubuntu.iso*)
if (("${#images[@]}" == 0)); then
  echo "O auto/build terminou sem produzir livecd.xubuntu.iso*." >&2
  exit 1
fi
printf 'Imagem gerada: %s\\n' "${images[@]}"

# Never publish an image whose embedded Casper layers contain Snap packages
# or runtime residue. Audit the actual ISO output, not just package manifests.
for image in "${images[@]}"; do
  python3 "$SCRIPT_DIR/scripts/audit-casper-iso.py" "$image"
done
