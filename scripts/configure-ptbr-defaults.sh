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
grep -Fq 'xkb_symbols "thinkpad"' "$XKB_BR_SYMBOLS" || {
    echo "ERRO: a variante br(thinkpad) não está disponível no XKB." >&2
    exit 1
}

for relative in etc/locale.gen etc/locale.conf etc/default/keyboard; do
    if [[ -L "$ROOTFS/$relative" ]]; then
        echo "ERRO: caminho de configuração de localização não pode ser symlink: $relative" >&2
        exit 1
    fi
done

# Debian Trixie keeps /etc/default/locale as a compatibility symlink to
# /etc/locale.conf. Accept only that exact relative target so writes remain
# inside the target rootfs rather than escaping into the build host.
LOCALE_CONF="$ROOTFS/etc/locale.conf"
LEGACY_LOCALE_FILE="$ROOTFS/etc/default/locale"
if [[ -L "$LEGACY_LOCALE_FILE" ]]; then
    LEGACY_TARGET="$(readlink -- "$LEGACY_LOCALE_FILE")"
    if [[ "$LEGACY_TARGET" != "../locale.conf" ]]; then
        echo "ERRO: destino inesperado para o link de compatibilidade /etc/default/locale: $LEGACY_TARGET" >&2
        exit 1
    fi
elif [[ -e "$LEGACY_LOCALE_FILE" && ! -f "$LEGACY_LOCALE_FILE" ]]; then
    echo "ERRO: /etc/default/locale existe, mas não é um arquivo regular." >&2
    exit 1
fi

install -d -m 0755 "$ROOTFS/etc/default"
cat >"$ROOTFS/etc/locale.gen" <<'EOF'
en_US.UTF-8 UTF-8
pt_BR.UTF-8 UTF-8
EOF
chmod 0644 "$ROOTFS/etc/locale.gen"

cat >"$LOCALE_CONF" <<'EOF'
LANG=pt_BR.UTF-8
EOF
chmod 0644 "$LOCALE_CONF"

# Keep the legacy Debian path in sync when it is a regular file or absent.
# If it is the standard Trixie symlink, the canonical file above is its target.
if [[ ! -L "$LEGACY_LOCALE_FILE" ]]; then
    cat >"$LEGACY_LOCALE_FILE" <<'EOF'
LANG=pt_BR.UTF-8
EOF
    chmod 0644 "$LEGACY_LOCALE_FILE"
fi

cat >"$ROOTFS/etc/default/keyboard" <<'EOF'
XKBMODEL="pc105"
XKBLAYOUT="br"
XKBVARIANT="abnt2"
XKBOPTIONS=""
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

LANG_VALUE="$(sed -n 's/^LANG=//p' "$LOCALE_CONF")"
LEGACY_LANG_VALUE="$(sed -n 's/^LANG=//p' "$LEGACY_LOCALE_FILE")"
MODEL_VALUE="$(sed -n 's/^XKBMODEL=//p' "$ROOTFS/etc/default/keyboard" | tr -d '"')"
LAYOUT_VALUE="$(sed -n 's/^XKBLAYOUT=//p' "$ROOTFS/etc/default/keyboard" | tr -d '"')"
VARIANT_VALUE="$(sed -n 's/^XKBVARIANT=//p' "$ROOTFS/etc/default/keyboard" | tr -d '"')"
OPTIONS_VALUE="$(sed -n 's/^XKBOPTIONS=//p' "$ROOTFS/etc/default/keyboard" | tr -d '"')"
if [[ "$LANG_VALUE" != "pt_BR.UTF-8" ||
    "$LEGACY_LANG_VALUE" != "$LANG_VALUE" ||
    "$MODEL_VALUE" != "pc105" ||
    "$LAYOUT_VALUE" != "br" ||
    "$VARIANT_VALUE" != "abnt2" ||
    -n "$OPTIONS_VALUE" ]]; then
    echo "ERRO: locale/teclado PT-BR foi gravado com valores inesperados." >&2
    exit 1
fi

echo "Padrões PT-BR configurados: LANG=pt_BR.UTF-8 em /etc/locale.conf (com compatibilidade Debian) e XKB pc105/br(abnt2)."
