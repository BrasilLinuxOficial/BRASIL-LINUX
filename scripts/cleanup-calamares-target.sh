#!/usr/bin/env bash
set -Eeuo pipefail
PROFILE="${1:-}"
TARGET_ROOT_INPUT="${2:-}"
VERSION_FILE="/usr/share/brasil-linux/xfce-rootfs-version"
SELECTED_IMAGE="/run/calamares/selected-rootfs.squashfs"
fail() {
    echo "ERRO: $*" >&2
    exit 1
}
[[ "$EUID" -eq 0 ]] || fail "A limpeza precisa ser executada como root."
[[ "$PROFILE" == kde || "$PROFILE" == xfce ]] || fail "Perfil inválido durante a limpeza."
[[ -n "$TARGET_ROOT_INPUT" && -d "$TARGET_ROOT_INPUT" && ! -L "$TARGET_ROOT_INPUT" ]] || fail "Raiz do destino inválida."
TARGET_ROOT="$(realpath -- "$TARGET_ROOT_INPUT")"
[[ "$TARGET_ROOT" != "/" ]] || fail "A limpeza não pode atingir a raiz do Live."
[[ -L "$SELECTED_IMAGE" ]] || fail "A seleção do SquashFS desapareceu antes da limpeza."
SELECTED_TARGET="$(readlink -- "$SELECTED_IMAGE")"
if [[ "$PROFILE" == kde ]]; then
    case "$SELECTED_TARGET" in
        /run/live/medium/live/filesystem.squashfs | /lib/live/mount/medium/live/filesystem.squashfs | /run/initramfs/live/live/filesystem.squashfs) ;;
        *) fail "Imagem KDE não aponta para a imagem Live original." ;;
    esac
    rm -f -- "$SELECTED_IMAGE"
    echo "Perfil KDE: link temporário removido; imagem Live preservada."
    exit 0
fi
[[ -s "$VERSION_FILE" && ! -L "$VERSION_FILE" ]] || fail "Versão Xfce ausente durante a limpeza."
VERSION="$(tr -d '\r\n' <"$VERSION_FILE")"
[[ "$VERSION" =~ ^[0-9][A-Za-z0-9.+~_-]*$ ]] || fail "Versão Xfce inválida."
EXPECTED_IMAGE="$TARGET_ROOT/.brasil-xfce-rootfs-${VERSION}.squashfs"
[[ "$SELECTED_TARGET" == "$EXPECTED_IMAGE" ]] || fail "SquashFS selecionado não corresponde ao destino/versão."
[[ -f "$EXPECTED_IMAGE" && ! -L "$EXPECTED_IMAGE" ]] || fail "SquashFS Xfce não encontrado depois do unpackfs."
rm -f -- "$EXPECTED_IMAGE" "$SELECTED_IMAGE"
echo "Imagem Xfce temporária removida depois da extração."
