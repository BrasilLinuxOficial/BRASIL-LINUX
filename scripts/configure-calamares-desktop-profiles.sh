#!/usr/bin/env bash
set -Eeuo pipefail

if [[ $# -ne 2 || ! -d "$1" || ! -d "$2" ]]; then
    echo "Uso: $0 ROOTFS DIRETORIO_CONFIGURACAO" >&2
    exit 2
fi

ROOTFS="$(realpath -- "$1")"
CONFIG_DIR="$(realpath -- "$2")"
SETTINGS="$ROOTFS/etc/calamares/settings.conf"
MODULES_DIR="$ROOTFS/etc/calamares/modules"

[[ -s "$SETTINGS" && -f "$SETTINGS" && ! -L "$SETTINGS" ]] || {
    echo "ERRO: settings.conf do Calamares ausente, vazio ou inválido." >&2
    exit 1
}

for module in packagechooser shellprocess contextualprocess unpackfs; do
    find "$ROOTFS/usr/lib" -type f -path "*/calamares/modules/$module/module.desc" -print -quit |
        grep -q . || {
        echo "ERRO: módulo Calamares obrigatório ausente: $module." >&2
        exit 1
    }
done

python3 - "$SETTINGS" <<'PY'
import os
import re
import sys
import tempfile
from pathlib import Path

settings = Path(sys.argv[1])
content = settings.read_text(encoding="utf-8")

if re.search(r"(?m)^instances:\s*$", content):
    raise SystemExit("ERRO: settings.conf já possui uma seção instances ativa; revisar manualmente para evitar duplicação.")

modules_anchor = "modules-search: [ local ]\n"
if content.count(modules_anchor) != 1:
    raise SystemExit("ERRO: modules-search do Calamares não corresponde ao padrão Debian esperado.")

instances = """modules-search: [ local ]

instances:
  - id: brasil-profile
    module: packagechooser
    config: brasil-profile.conf
  - id: select-rootfs
    module: shellprocess
    config: select-rootfs.conf
  - id: install-xfce-profile
    module: contextualprocess
    config: install-xfce-profile.conf
"""

content = content.replace(modules_anchor, instances, 1)

show_anchor = "  - users\n  - summary\n"
show_replacement = "  - users\n  - packagechooser@brasil-profile\n  - summary\n"
if content.count(show_replacement) == 0:
    if content.count(show_anchor) != 1:
        raise SystemExit("ERRO: sequência show do Calamares não corresponde ao fluxo Debian esperado.")
    content = content.replace(show_anchor, show_replacement, 1)

unpack_anchor = "  - mount\n  - unpackfs\n"
unpack_replacement = "  - mount\n  - shellprocess@select-rootfs\n  - unpackfs\n"
if content.count(unpack_replacement) == 0:
    if content.count(unpack_anchor) != 1:
        raise SystemExit("ERRO: sequência exec não contém mount/unpackfs adjacentes; não será alterada.")
    content = content.replace(unpack_anchor, unpack_replacement, 1)

contextual_step = "  - contextualprocess@install-xfce-profile\n"
if contextual_step not in content:
    if content.count("  - packages\n") != 1:
        raise SystemExit("ERRO: era esperado exatamente um módulo packages na sequência exec.")
    content = content.replace("  - packages\n", "  - packages\n" + contextual_step, 1)

displaymanager_line = "  - displaymanager\n"
if content.count(displaymanager_line) != 1:
    raise SystemExit("ERRO: era esperado exatamente um módulo displaymanager na sequência exec.")
content = content.replace(displaymanager_line, "", 1)
content = content.replace(contextual_step, contextual_step + displaymanager_line, 1)

for item in (
    "packagechooser@brasil-profile",
    "shellprocess@select-rootfs",
    "contextualprocess@install-xfce-profile",
):
    if content.count(item) != 1:
        raise SystemExit(f"ERRO: instância Calamares duplicada ou ausente: {item}")

mode = settings.stat().st_mode & 0o777
with tempfile.NamedTemporaryFile(
    mode="w", encoding="utf-8", dir=settings.parent,
    prefix=".settings.conf.", delete=False
) as temporary:
    temporary.write(content)
    temporary_path = Path(temporary.name)

os.chmod(temporary_path, mode)
os.replace(temporary_path, settings)
PY

install -d -m 0755 "$MODULES_DIR" "$ROOTFS/usr/share/pixmaps/brasil-linux"
for module_config in brasil-profile.conf select-rootfs.conf install-xfce-profile.conf unpackfs-profiles.conf; do
    [[ -s "$CONFIG_DIR/$module_config" && ! -L "$CONFIG_DIR/$module_config" ]] || {
        echo "ERRO: configuração ausente ou inválida: $CONFIG_DIR/$module_config" >&2
        exit 1
    }
done
install -m 0644 "$CONFIG_DIR/brasil-profile.conf" "$MODULES_DIR/brasil-profile.conf"
install -m 0644 "$CONFIG_DIR/select-rootfs.conf" "$MODULES_DIR/select-rootfs.conf"
install -m 0644 "$CONFIG_DIR/install-xfce-profile.conf" "$MODULES_DIR/install-xfce-profile.conf"
install -m 0644 "$CONFIG_DIR/unpackfs-profiles.conf" "$MODULES_DIR/unpackfs.conf"
install -m 0644 "$CONFIG_DIR/kde-profile.svg" "$ROOTFS/usr/share/pixmaps/brasil-linux/kde-profile.svg"
install -m 0644 "$CONFIG_DIR/xfce-profile.svg" "$ROOTFS/usr/share/pixmaps/brasil-linux/xfce-profile.svg"

[[ -s "$MODULES_DIR/unpackfs.conf" && -s "$MODULES_DIR/brasil-profile.conf" ]] || {
    echo "ERRO: as configurações de perfil e unpackfs não foram instaladas." >&2
    exit 1
}
grep -Fq 'packagechooser@brasil-profile' "$SETTINGS"
grep -Fq 'shellprocess@select-rootfs' "$SETTINGS"
grep -Fq 'contextualprocess@install-xfce-profile' "$SETTINGS"
grep -Fq '  - displaymanager' "$SETTINGS"

echo "Calamares configurado: KDE Live preservado e seleção exclusiva da imagem de destino KDE/Xfce."
