#!/usr/bin/env bash
set -Eeuo pipefail

if [[ $# -ne 2 || ! -d "$1" || ! -s "$2" ]]; then
    echo "Uso: $0 ROOTFS ARQUIVO_NETINSTALL_CONF" >&2
    exit 2
fi

ROOTFS="$(realpath -- "$1")"
SOURCE_CONFIG="$(realpath -- "$2")"
SETTINGS="$ROOTFS/etc/calamares/settings.conf"
MODULES_DIR="$ROOTFS/etc/calamares/modules"
MODULE_CONFIG="$MODULES_DIR/netinstall.conf"

[[ -s "$SETTINGS" && -f "$SETTINGS" && ! -L "$SETTINGS" ]] || {
    echo "ERRO: settings.conf do Calamares ausente, vazio ou inválido." >&2
    exit 1
}
[[ -s "$ROOTFS/etc/calamares/modules/packages.conf" ]] || {
    echo "ERRO: módulo packages do Calamares não está configurado." >&2
    exit 1
}
find "$ROOTFS/usr/lib" -type f -path '*/calamares/modules/netinstall/module.desc' -print -quit |
    grep -q . || {
    echo "ERRO: módulo netinstall não está instalado pelo pacote Calamares." >&2
    exit 1
}

python3 - "$SETTINGS" <<'PY'
import os
import sys
import tempfile
from pathlib import Path

settings = Path(sys.argv[1])
content = settings.read_text(encoding="utf-8")
expected = "  - users\n  - summary\n"
replacement = "  - users\n  - netinstall\n  - summary\n"
already_configured = "  - users\n  - netinstall\n  - summary\n"

if content.count(already_configured) == 1:
    pass
elif content.count(expected) == 1:
    content = content.replace(expected, replacement, 1)
else:
    raise SystemExit(
        "ERRO: a sequência show do Calamares não corresponde ao formato Debian esperado; "
        "a configuração não foi alterada."
    )

if content.count("  - netinstall\n") != 1:
    raise SystemExit("ERRO: netinstall deveria aparecer exatamente uma vez na sequência visual.")

mode = settings.stat().st_mode & 0o777
with tempfile.NamedTemporaryFile(
    mode="w",
    encoding="utf-8",
    dir=settings.parent,
    prefix=".settings.conf.",
    delete=False,
) as temporary:
    temporary.write(content)
    temporary_path = Path(temporary.name)

os.chmod(temporary_path, mode)
os.replace(temporary_path, settings)
PY

install -d -m 0755 "$MODULES_DIR"
install -m 0644 "$SOURCE_CONFIG" "$MODULE_CONFIG"
[[ -s "$MODULE_CONFIG" && ! -L "$MODULE_CONFIG" ]] || {
    echo "ERRO: netinstall.conf não foi instalado com segurança." >&2
    exit 1
}

echo "Calamares configurado com a página opcional de instalação Xfce via APT."
