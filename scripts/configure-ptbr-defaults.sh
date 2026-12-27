#!/usr/bin/env bash
set -Eeuo pipefail

if [[ $# -ne 1 || ! -d "$1" ]]; then
    echo "Uso: $0 CAMINHO_DO_ROOTFS" >&2
    exit 2
fi

ROOTFS="$(realpath -- "$1")"

for package in locales console-setup keyboard-configuration xkb-data; do
    status="$(chroot "$ROOTFS" /usr/bin/dpkg-query -W -f='${Status}' "$package" 2>/dev/null || true)"
    if [[ "$status" != "install ok installed" ]]; then
        echo "ERRO: pacote necessário à localização PT-BR ausente: $package" >&2
        exit 1
    fi
done

SUPPORTED="$ROOTFS/usr/share/i18n/SUPPORTED"
XKB_RULES="$ROOTFS/usr/share/X11/xkb/rules/base.lst"
XKB_BR_SYMBOLS="$ROOTFS/usr/share/X11/xkb/symbols/br"
for file in "$SUPPORTED" "$XKB_RULES" "$XKB_BR_SYMBOLS"; do
    if [[ ! -s "$file" ]]; then
        echo "ERRO: arquivo de dados de locale/teclado ausente: $file" >&2
        exit 1
    fi
done

grep -Eq '^pt_BR\.UTF-8[[:space:]]+UTF-8$' "$SUPPORTED" || {
    echo "ERRO: pt_BR.UTF-8 não está disponível em /usr/share/i18n/SUPPORTED." >&2
    exit 1
}
grep -Eq '^[[:space:]]*pc105[[:space:]]' "$XKB_RULES" || {
    echo "ERRO: o modelo XKB pc105 não está disponível." >&2
    exit 1
}
grep -Eq '^[[:space:]]*br[[:space:]]' "$XKB_RULES" || {
    echo "ERRO: o layout brasileiro não está disponível no XKB." >&2
    exit 1
}
grep -Fq 'xkb_symbols "abnt2"' "$XKB_BR_SYMBOLS" || {
    echo "ERRO: a variante brasileira ABNT2 não está disponível no XKB." >&2
    exit 1
}
grep -Fq 'lv3:alt_switch' "$XKB_RULES" || {
    echo "ERRO: a opção de terceiro nível lv3:alt_switch não está disponível no XKB." >&2
    exit 1
}
grep -Fq 'xkb_symbols "thinkpad"' "$XKB_BR_SYMBOLS" || {
    echo "ERRO: a variante br(thinkpad) não está disponível no XKB." >&2
    exit 1
}

for relative in etc/locale.gen etc/default/locale etc/default/keyboard; do
    if [[ -L "$ROOTFS/$relative" ]]; then
        echo "ERRO: caminho de configuração de localização não pode ser symlink: $relative" >&2
        exit 1
    fi
done

install -d -m 0755 "$ROOTFS/etc/default"
cat >"$ROOTFS/etc/locale.gen" <<'EOF'
en_US.UTF-8 UTF-8
pt_BR.UTF-8 UTF-8
EOF
chmod 0644 "$ROOTFS/etc/locale.gen"

cat >"$ROOTFS/etc/default/locale" <<'EOF'
LANG=pt_BR.UTF-8
EOF
chmod 0644 "$ROOTFS/etc/default/locale"

cat >"$ROOTFS/etc/default/keyboard" <<'EOF'
XKBMODEL="pc105"
XKBLAYOUT="br"
XKBVARIANT="abnt2"
XKBOPTIONS="lv3:alt_switch"
BACKSPACE="guess"
EOF
chmod 0644 "$ROOTFS/etc/default/keyboard"

echo "Gerando os locales en_US.UTF-8 e pt_BR.UTF-8..."
chroot "$ROOTFS" /usr/sbin/locale-gen

GENERATED="$(chroot "$ROOTFS" /usr/bin/locale -a)"
if ! grep -Eiq '^pt_BR\.utf8$' <<<"$GENERATED"; then
    echo "ERRO: locale pt_BR.UTF-8 não foi gerado." >&2
    printf '%s\n' "$GENERATED" >&2
    exit 1
fi

LANG_VALUE="$(sed -n 's/^LANG=//p' "$ROOTFS/etc/default/locale")"
MODEL_VALUE="$(sed -n 's/^XKBMODEL=//p' "$ROOTFS/etc/default/keyboard" | tr -d '"')"
LAYOUT_VALUE="$(sed -n 's/^XKBLAYOUT=//p' "$ROOTFS/etc/default/keyboard" | tr -d '"')"
VARIANT_VALUE="$(sed -n 's/^XKBVARIANT=//p' "$ROOTFS/etc/default/keyboard" | tr -d '"')"
OPTIONS_VALUE="$(sed -n 's/^XKBOPTIONS=//p' "$ROOTFS/etc/default/keyboard" | tr -d '"')"
if [[ "$LANG_VALUE" != "pt_BR.UTF-8" ||
    "$MODEL_VALUE" != "pc105" ||
    "$LAYOUT_VALUE" != "br" ||
    "$VARIANT_VALUE" != "abnt2" ||
    "$OPTIONS_VALUE" != "lv3:alt_switch" ]]; then
    echo "ERRO: locale/teclado PT-BR foi gravado com valores inesperados." >&2
    exit 1
fi

echo "Padrões PT-BR configurados: LANG=pt_BR.UTF-8, XKB pc105/br(abnt2), lv3:alt_switch."
