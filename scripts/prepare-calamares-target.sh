#!/usr/bin/env bash
set -Eeuo pipefail

TARGET_ROOT_INPUT="${1:-}"
SELECTED_IMAGE="/run/calamares/selected-rootfs.squashfs"

fail() {
    echo "ERRO: $*" >&2
    exit 1
}

[[ "$#" -eq 1 ]] || fail "Uso: $0 RAIZ_DO_DESTINO."
[[ "$EUID" -eq 0 ]] || fail "A preparação do destino precisa ser executada como root."
[[ -n "$TARGET_ROOT_INPUT" && -d "$TARGET_ROOT_INPUT" && ! -L "$TARGET_ROOT_INPUT" ]] || fail "Raiz do destino inválida."
TARGET_ROOT="$(realpath -- "$TARGET_ROOT_INPUT")"
[[ "$TARGET_ROOT" != "/" ]] || fail "O destino não pode ser a raiz do Live."
command -v mountpoint >/dev/null 2>&1 || fail "mountpoint ausente."
command -v findmnt >/dev/null 2>&1 || fail "findmnt ausente."
mountpoint -q "$TARGET_ROOT" || fail "A partição raiz não está montada."

# Extract the exact complete XFCE system that booted from this ISO. Installation
# is offline and deterministic: the source is the SquashFS shipped on this media.
MEDIA_ROOT=""
for candidate in /run/live/medium /lib/live/mount/medium /run/initramfs/live; do
    if [[ -s "$candidate/live/filesystem.squashfs" && ! -L "$candidate/live/filesystem.squashfs" ]]; then
        MEDIA_ROOT="$candidate"
        break
    fi
done
[[ -n "$MEDIA_ROOT" ]] || fail "Imagem Live do BRASIL Linux não encontrada na mídia."
SOURCE_IMAGE="$MEDIA_ROOT/live/filesystem.squashfs"
[[ -f "$SOURCE_IMAGE" && -s "$SOURCE_IMAGE" && ! -L "$SOURCE_IMAGE" ]] || fail "SquashFS Live ausente ou inválido."
[[ ! -e "$SELECTED_IMAGE" && ! -L "$SELECTED_IMAGE" ]] || fail "Já existe imagem selecionada nesta sessão."

# Fail closed if the root partition contains data from an earlier installation.
if [[ -s "$TARGET_ROOT/var/lib/dpkg/status" || -e "$TARGET_ROOT/etc/os-release" ]]; then
    fail "O destino contém um sistema instalado. Formate a partição raiz ou escolha outra."
fi
mapfile -t TARGET_SUBMOUNTS < <(
    findmnt -rn -o TARGET |
        awk -v root="$TARGET_ROOT/" 'index($0, root) == 1'
)
for entry in "$TARGET_ROOT"/* "$TARGET_ROOT"/.[!.]* "$TARGET_ROOT"/..?*; do
    [[ -e "$entry" || -L "$entry" ]] || continue
    [[ "$(basename "$entry")" == lost+found ]] && continue
    allowed=false
    for mount_target in "${TARGET_SUBMOUNTS[@]}"; do
        case "$mount_target" in
            "$entry" | "$entry"/*) allowed=true ;;
        esac
    done
    [[ "$allowed" == true ]] || fail "A partição raiz contém dados fora dos pontos de montagem. Formate-a ou escolha outra."
done

install -d -m 0700 /run/calamares
TEMP_LINK="/run/calamares/.selected-rootfs.squashfs.$$"
[[ ! -e "$TEMP_LINK" && ! -L "$TEMP_LINK" ]] || fail "Arquivo temporário de seleção já existe."
trap 'rm -f -- "$TEMP_LINK"' EXIT HUP INT TERM
ln -s "$SOURCE_IMAGE" "$TEMP_LINK"
mv -Tf "$TEMP_LINK" "$SELECTED_IMAGE"
trap - EXIT HUP INT TERM

[[ -L "$SELECTED_IMAGE" && "$(readlink -- "$SELECTED_IMAGE")" == "$SOURCE_IMAGE" ]] ||
    fail "Não foi possível selecionar com segurança a imagem Live."
echo "BRASIL Linux XFCE: SquashFS local selecionado. Instalação offline, sem download de uma segunda imagem e sem necessidade de internet."
