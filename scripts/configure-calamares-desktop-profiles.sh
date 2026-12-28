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
PACKAGES_CONFIG="$MODULES_DIR/packages.conf"

[[ -s "$SETTINGS" && -f "$SETTINGS" && ! -L "$SETTINGS" ]] || {
    echo "ERRO: settings.conf do Calamares ausente, vazio ou inválido." >&2
    exit 1
}
[[ -s "$PACKAGES_CONFIG" && -f "$PACKAGES_CONFIG" && ! -L "$PACKAGES_CONFIG" ]] || {
    echo "ERRO: packages.conf Debian ausente, vazio ou inválido." >&2
    exit 1
}

for module in packagechooser shellprocess unpackfs packages; do
    find "$ROOTFS/usr/lib" -type f -path "*/calamares/modules/$module/module.desc" -print -quit |
        grep -q . || {
        echo "ERRO: módulo Calamares obrigatório ausente: $module." >&2
        exit 1
    }
done

python3 - "$SETTINGS" "$PACKAGES_CONFIG" <<'PY'
import os
import re
import sys
import tempfile
from pathlib import Path

settings = Path(sys.argv[1])
packages_config = Path(sys.argv[2])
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
  - id: prepare-target
    module: shellprocess
    config: prepare-target.conf
"""

content = content.replace(modules_anchor, instances, 1)

show_anchor = "  - users\n  - summary\n"
show_replacement = "  - users\n  - packagechooser@brasil-profile\n  - summary\n"
if content.count(show_replacement) == 0:
    if content.count(show_anchor) != 1:
        raise SystemExit("ERRO: sequência show do Calamares não corresponde ao fluxo Debian esperado.")
    content = content.replace(show_anchor, show_replacement, 1)

exec_anchor = "  - mount\n  - unpackfs\n"
exec_replacement = "  - mount\n  - shellprocess@prepare-target\n  - unpackfs\n  - packages\n"
if content.count(exec_replacement) == 0:
    if content.count(exec_anchor) != 1:
        raise SystemExit("ERRO: sequência exec não contém mount/unpackfs adjacentes; não será alterada.")
    content = content.replace(exec_anchor, exec_replacement, 1)

if content.count("  - packages\n") != 1:
    raise SystemExit("ERRO: o módulo packages precisa ser executado exatamente uma vez após unpackfs.")
if content.index("  - shellprocess@prepare-target\n") > content.index("  - unpackfs\n"):
    raise SystemExit("ERRO: o sistema de destino precisa ser preparado antes do unpackfs.")
if content.index("  - unpackfs\n") > content.index("  - packages\n"):
    raise SystemExit("ERRO: a limpeza de pacotes Live precisa ocorrer depois do unpackfs.")

for item in ("packagechooser@brasil-profile", "shellprocess@prepare-target"):
    if content.count(item) != 1:
        raise SystemExit(f"ERRO: instância Calamares duplicada ou ausente: {item}")

# Debian's packages module removes Live-only packages from the copied KDE
# filesystem. The debootstrap utility is also Live-only and must not remain
# installed in the KDE target. In the Xfce target it is never installed.
package_content = packages_config.read_text(encoding="utf-8")
if not re.search(r"(?m)^backend:\s*apt\s*$", package_content):
    raise SystemExit("ERRO: packages.conf não utiliza o backend APT oficial.")
remove_match = re.search(r"(?m)^(\s*)-\s*remove:\s*$", package_content)
if not remove_match:
    raise SystemExit("ERRO: packages.conf Debian não contém uma operação remove.")
if not re.search(r"(?m)^\s*-\s*['\"]?debootstrap['\"]?\s*$", package_content):
    indent = remove_match.group(1) + "    "
    insertion = indent + "- 'debootstrap'\n"
    package_content = package_content[:remove_match.end()] + "\n" + insertion + package_content[remove_match.end():]
    package_mode = packages_config.stat().st_mode & 0o777
    with tempfile.NamedTemporaryFile(
        mode="w", encoding="utf-8", dir=packages_config.parent,
        prefix=".packages.conf.", delete=False
    ) as temporary:
        temporary.write(package_content)
        package_temp = Path(temporary.name)
    os.chmod(package_temp, package_mode)
    os.replace(package_temp, packages_config)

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
for module_config in brasil-profile.conf prepare-target.conf unpackfs-profiles.conf; do
    [[ -s "$CONFIG_DIR/$module_config" && ! -L "$CONFIG_DIR/$module_config" ]] || {
        echo "ERRO: configuração ausente ou inválida: $CONFIG_DIR/$module_config" >&2
        exit 1
    }
done
install -m 0644 "$CONFIG_DIR/brasil-profile.conf" "$MODULES_DIR/brasil-profile.conf"
install -m 0644 "$CONFIG_DIR/prepare-target.conf" "$MODULES_DIR/prepare-target.conf"
install -m 0644 "$CONFIG_DIR/unpackfs-profiles.conf" "$MODULES_DIR/unpackfs.conf"
install -m 0644 "$CONFIG_DIR/kde-profile.svg" "$ROOTFS/usr/share/pixmaps/brasil-linux/kde-profile.svg"
install -m 0644 "$CONFIG_DIR/xfce-profile.svg" "$ROOTFS/usr/share/pixmaps/brasil-linux/xfce-profile.svg"

[[ -s "$MODULES_DIR/unpackfs.conf" && -s "$MODULES_DIR/brasil-profile.conf" ]] || {
    echo "ERRO: as configurações de perfil e unpackfs não foram instaladas." >&2
    exit 1
}
grep -Fq 'packagechooser@brasil-profile' "$SETTINGS"
grep -Fq 'shellprocess@prepare-target' "$SETTINGS"
grep -Fq '  - unpackfs' "$SETTINGS"
grep -Fq '  - packages' "$SETTINGS"
grep -Fq "'debootstrap'" "$PACKAGES_CONFIG"

echo "Calamares configurado: KDE Live preservado; Xfce preparado por debootstrap e APT sem KDE no destino."
