#!/usr/bin/env bash
set -Eeuo pipefail

TARGET_ROOT_INPUT="${1:-}"
SELECTED_IMAGE="/run/calamares/selected-rootfs.squashfs"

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
[[ -L "$SELECTED_IMAGE" ]] || fail "A seleção do SquashFS desapareceu antes da limpeza."
SELECTED_TARGET="$(readlink -- "$SELECTED_IMAGE")"

case "$SELECTED_TARGET" in
    /run/live/medium/live/filesystem.squashfs | \
        /lib/live/mount/medium/live/filesystem.squashfs | \
        /run/initramfs/live/live/filesystem.squashfs) ;;
    *)
        fail "A seleção não aponta para o SquashFS original da mídia BRASIL Linux."
        ;;
esac
[[ -s "$SELECTED_TARGET" && ! -L "$SELECTED_TARGET" ]] || fail "A imagem original da mídia não está mais disponível."

rm -f -- "$SELECTED_IMAGE"
[[ ! -e "$SELECTED_IMAGE" && ! -L "$SELECTED_IMAGE" ]] || fail "Não foi possível remover o link temporário do Calamares."
echo "Seleção temporária removida; o SquashFS original da mídia foi preservado."
