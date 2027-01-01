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
[[ "$EUID" -eq 0 ]] || fail "A preparação do destino precisa ser executada como root."
[[ -n "$TARGET_ROOT_INPUT" && -d "$TARGET_ROOT_INPUT" && ! -L "$TARGET_ROOT_INPUT" ]] || fail "Raiz do destino inválida."
TARGET_ROOT="$(realpath -- "$TARGET_ROOT_INPUT")"
[[ "$TARGET_ROOT" != "/" ]] || fail "O destino não pode ser a raiz do Live."
command -v mountpoint >/dev/null 2>&1 || fail "mountpoint ausente."
command -v findmnt >/dev/null 2>&1 || fail "findmnt ausente."
command -v awk >/dev/null 2>&1 || fail "awk ausente."
command -v realpath >/dev/null 2>&1 || fail "realpath ausente."
mountpoint -q "$TARGET_ROOT" || fail "A partição raiz não está montada."

# Ubuntu 26.04 Casper media is not a Debian Live /live/filesystem.squashfs
# layout. Resolve only the installer source declared by Casper and fail closed
# unless it is the known Xubuntu layered source validated for this branch.
MEDIA_ROOT=""
for candidate in /cdrom /run/live/medium /lib/live/mount/medium /run/initramfs/live; do
    if [[ -s "$candidate/casper/install-sources.yaml" && ! -L "$candidate/casper/install-sources.yaml" ]]; then
        MEDIA_ROOT="$candidate"
        break
    fi
done
[[ -n "$MEDIA_ROOT" ]] || fail "Descritor Casper /casper/install-sources.yaml não encontrado na mídia."

SOURCES_FILE="$MEDIA_ROOT/casper/install-sources.yaml"
if ! grep -Eq '^[[:space:]]*type:[[:space:]]*fsimage-layered[[:space:]]*$' "$SOURCES_FILE"; then
    fail "A fonte Casper não declara type: fsimage-layered."
fi
if ! grep -Eq '^[[:space:]]*path:[[:space:]]*minimal\.standard\.squashfs[[:space:]]*$' "$SOURCES_FILE"; then
    fail "A fonte padrão não aponta para a cadeia minimal.standard.squashfs validada."
fi

BASE_IMAGE="$MEDIA_ROOT/casper/minimal.squashfs"
DESKTOP_IMAGE="$MEDIA_ROOT/casper/minimal.standard.squashfs"
for image in "$BASE_IMAGE" "$DESKTOP_IMAGE"; do
    [[ -f "$image" && -s "$image" && ! -L "$image" ]] ||
        fail "Camada Casper ausente, vazia ou não regular: $image"
done
# Never use minimal.standard.live.squashfs: it is exclusive to the Live session.
[[ ! -e "$SELECTED_BASE" && ! -L "$SELECTED_BASE" ]] || fail "Já existe camada base selecionada nesta sessão."
[[ ! -e "$SELECTED_DESKTOP" && ! -L "$SELECTED_DESKTOP" ]] || fail "Já existe camada desktop selecionada nesta sessão."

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
TEMP_BASE="/run/calamares/.selected-base.squashfs.$$"
TEMP_DESKTOP="/run/calamares/.selected-desktop.squashfs.$$"
cleanup() {
    rm -f -- "$TEMP_BASE" "$TEMP_DESKTOP"
}
trap cleanup EXIT HUP INT TERM
ln -s "$BASE_IMAGE" "$TEMP_BASE"
ln -s "$DESKTOP_IMAGE" "$TEMP_DESKTOP"
mv -Tf "$TEMP_BASE" "$SELECTED_BASE"
mv -Tf "$TEMP_DESKTOP" "$SELECTED_DESKTOP"
trap - EXIT HUP INT TERM

[[ -L "$SELECTED_BASE" && "$(readlink -- "$SELECTED_BASE")" == "$BASE_IMAGE" ]] ||
    fail "Não foi possível selecionar com segurança a camada base."
[[ -L "$SELECTED_DESKTOP" && "$(readlink -- "$SELECTED_DESKTOP")" == "$DESKTOP_IMAGE" ]] ||
    fail "Não foi possível selecionar com segurança a camada desktop."

echo "BRASIL Linux Ubuntu: camadas Casper base e desktop selecionadas na ordem correta."
echo "A camada minimal.standard.live.squashfs foi excluída do sistema instalado."
