#!/bin/sh
set -eu

PROFILE="${1:-}"
case "$PROFILE" in
    kde|xfce) ;;
    *)
        echo "ERRO: perfil de instalação inválido: $PROFILE" >&2
        exit 2
        ;;
esac

MEDIA_ROOT=""
for candidate in /run/live/medium /lib/live/mount/medium; do
    if [ -s "$candidate/live/filesystem.squashfs" ] &&
        [ -s "$candidate/live/brasil-xfce-base.squashfs" ]; then
        MEDIA_ROOT="$candidate"
        break
    fi
done

[ -n "$MEDIA_ROOT" ] || {
    echo "ERRO: não foi possível localizar as duas imagens de instalação na mídia Live." >&2
    exit 1
}

case "$PROFILE" in
    kde) SOURCE_IMAGE="$MEDIA_ROOT/live/filesystem.squashfs" ;;
    xfce) SOURCE_IMAGE="$MEDIA_ROOT/live/brasil-xfce-base.squashfs" ;;
esac

[ -s "$SOURCE_IMAGE" ] || {
    echo "ERRO: imagem-base do perfil $PROFILE ausente: $SOURCE_IMAGE" >&2
    exit 1
}

install -d -m 0700 /run/calamares
TEMP_LINK="/run/calamares/.selected-rootfs.squashfs.$$"
trap 'rm -f "$TEMP_LINK"' EXIT HUP INT TERM
ln -s "$SOURCE_IMAGE" "$TEMP_LINK"
mv -Tf "$TEMP_LINK" /run/calamares/selected-rootfs.squashfs
trap - EXIT HUP INT TERM

printf 'Perfil selecionado: %s\nImagem de destino: %s\n' "$PROFILE" "$SOURCE_IMAGE"
