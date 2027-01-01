#!/usr/bin/env bash
set -Eeuo pipefail

TARGET_ROOT_INPUT="${1:-}"
SELECTED_BASE="/run/calamares/selected-base.squashfs"
SELECTED_DESKTOP="/run/calamares/selected-desktop.squashfs"

fail() {
    echo "ERRO: $*" >&2
    exit 1
}

[[ "$#" -eq 1 ]] || fail "Uso: $0 RAIZ_DO_DESTINO."
[[ "$EUID" -eq 0 ]] || fail "A limpeza precisa ser executada como root."
[[ -n "$TARGET_ROOT_INPUT" && -d "$TARGET_ROOT_INPUT" && ! -L "$TARGET_ROOT_INPUT" ]] || fail "Raiz do destino inválida."
TARGET_ROOT="$(realpath -- "$TARGET_ROOT_INPUT")"
[[ "$TARGET_ROOT" != "/" ]] || fail "A limpeza não pode atingir a raiz do Live."
command -v mountpoint >/dev/null 2>&1 || fail "mountpoint ausente."
mountpoint -q "$TARGET_ROOT" || fail "A partição raiz deixou de estar montada."

[[ -L "$SELECTED_BASE" && -L "$SELECTED_DESKTOP" ]] ||
    fail "As duas camadas Casper selecionadas desapareceram antes da limpeza."
BASE_TARGET="$(readlink -- "$SELECTED_BASE")"
DESKTOP_TARGET="$(readlink -- "$SELECTED_DESKTOP")"
case "$BASE_TARGET" in
    /cdrom/casper/minimal.squashfs|/run/live/medium/casper/minimal.squashfs|/lib/live/mount/medium/casper/minimal.squashfs|/run/initramfs/live/casper/minimal.squashfs) ;;
    *) fail "A camada base não aponta para minimal.squashfs na mídia Casper." ;;
esac
case "$DESKTOP_TARGET" in
    /cdrom/casper/minimal.standard.squashfs|/run/live/medium/casper/minimal.standard.squashfs|/lib/live/mount/medium/casper/minimal.standard.squashfs|/run/initramfs/live/casper/minimal.standard.squashfs) ;;
    *) fail "A camada desktop não aponta para minimal.standard.squashfs na mídia Casper." ;;
esac
[[ -s "$BASE_TARGET" && ! -L "$BASE_TARGET" ]] || fail "A camada base original da mídia não está mais disponível."
[[ -s "$DESKTOP_TARGET" && ! -L "$DESKTOP_TARGET" ]] || fail "A camada desktop original da mídia não está mais disponível."

rm -f -- "$SELECTED_BASE" "$SELECTED_DESKTOP"
[[ ! -e "$SELECTED_BASE" && ! -L "$SELECTED_BASE" &&
   ! -e "$SELECTED_DESKTOP" && ! -L "$SELECTED_DESKTOP" ]] ||
    fail "Não foi possível remover os links temporários do Calamares."
echo "Seleção temporária das camadas Casper removida; as imagens originais da mídia foram preservadas."
