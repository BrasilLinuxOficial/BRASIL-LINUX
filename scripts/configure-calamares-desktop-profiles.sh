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
modules_search_lines = [
    line
    for line in content.splitlines(keepends=True)
    if line.lstrip().startswith("modules-search:")
]
if len(modules_search_lines) != 1:
    raise SystemExit(
        "ERRO: settings.conf do Calamares deve conter exatamente uma lista modules-search."
    )
modules_search_line = modules_search_lines[0]
modules_search_value = modules_search_line.split(":", 1)[1].strip()
if not modules_search_value.startswith("[") or "]" not in modules_search_value:
    raise SystemExit("ERRO: a lista modules-search do Calamares está malformada.")
modules_search_close = modules_search_value.find("]")
modules_search_trailing = modules_search_value[modules_search_close + 1 :].strip()
if modules_search_trailing and not modules_search_trailing.startswith("#"):
    raise SystemExit("ERRO: conteúdo inesperado após a lista modules-search do Calamares.")
modules_search_entries = {
    entry.strip().strip(chr(34) + chr(39))
    for entry in modules_search_value[1:modules_search_close].split(",")
    if entry.strip()
}
if "local" not in modules_search_entries:
    raise SystemExit(
        "ERRO: modules-search do Calamares deve preservar a entrada local."
    )

# Debian keeps "local" and may add an explicit module directory. Preserve
# the complete vendor-supplied line instead of replacing its search paths.
modules_anchor = modules_search_line

instances = """instances:
  - id: brasil-profile
    module: packagechooser
    config: brasil-profile.conf
  - id: prepare-target
    module: shellprocess
    config: prepare-target.conf
  - id: cleanup-target
    module: shellprocess
    config: cleanup-target.conf
"""
if re.search(r"(?m)^instances:\s*$", content):
    if content.count(instances) != 1:
        raise SystemExit("ERRO: settings.conf já possui uma seção instances diferente; revisar manualmente.")
else:
    content = content.replace(modules_anchor, modules_anchor + "\n" + instances, 1)

show_anchor = "  - users\n  - summary\n"
show_replacement = "  - users\n  - packagechooser@brasil-profile\n  - summary\n"
if content.count(show_replacement) == 0:
    if content.count(show_anchor) != 1:
        raise SystemExit("ERRO: sequência show do Calamares não corresponde ao fluxo Debian esperado.")
    content = content.replace(show_anchor, show_replacement, 1)
elif content.count(show_replacement) != 1:
    raise SystemExit("ERRO: a opção de perfil aparece mais de uma vez na sequência show.")

exec_anchor = "  - mount\n  - unpackfs\n"
exec_replacement = "  - mount\n  - shellprocess@prepare-target\n  - unpackfs\n"
if content.count("  - shellprocess@prepare-target\n") == 0:
    if content.count(exec_anchor) != 1:
        raise SystemExit("ERRO: sequência exec não contém mount/unpackfs adjacentes; não será alterada.")
    content = content.replace(exec_anchor, exec_replacement, 1)
elif content.count("  - shellprocess@prepare-target\n") != 1:
    raise SystemExit("ERRO: shellprocess de preparação do destino aparece mais de uma vez.")

cleanup_step = "  - shellprocess@cleanup-target\n"
if content.count(cleanup_step) == 0:
    if content.count("  - unpackfs\n") != 1:
        raise SystemExit("ERRO: unpackfs deve aparecer exatamente uma vez antes da limpeza da imagem temporária.")
    content = content.replace("  - unpackfs\n", "  - unpackfs\n" + cleanup_step, 1)
elif content.count(cleanup_step) != 1:
    raise SystemExit("ERRO: shellprocess de limpeza do destino aparece mais de uma vez.")

# Run the packages module only after bootloader installation. Its removal
# operations are local and must not turn the offline KDE profile into an
# Internet-dependent installation.
if content.count("  - packages\n") > 1:
    raise SystemExit("ERRO: o módulo packages aparece mais de uma vez.")
content = content.replace("  - packages\n", "")
if content.count("  - bootloader\n") != 1 or content.count("  - umount\n") != 1:
    raise SystemExit("ERRO: sequência exec não contém bootloader/umount exatamente uma vez.")
content = content.replace("  - umount\n", "  - packages\n  - umount\n", 1)

if not content.index("  - shellprocess@prepare-target\n") < content.index("  - unpackfs\n") < content.index("  - shellprocess@cleanup-target\n") < content.index("  - bootloader\n") < content.index("  - packages\n") < content.index("  - umount\n"):
    raise SystemExit("ERRO: ordem Calamares incorreta; prepare-target, unpackfs, cleanup-target, bootloader, packages, umount são obrigatórios.")

for item in ("packagechooser@brasil-profile", "shellprocess@prepare-target", "shellprocess@cleanup-target"):
    if content.count(item) != 1:
        raise SystemExit(f"ERRO: instância Calamares duplicada ou ausente: {item}")

# Remove Live-only packages offline after unpackfs. Xfce is a prebuilt target,
# so some of these packages are intentionally absent; try_remove tolerates that.
package_content = packages_config.read_text(encoding="utf-8")
if not re.search(r"(?m)^backend:\s*apt\s*$", package_content):
    raise SystemExit("ERRO: packages.conf não utiliza o backend APT oficial.")
# Removing Live-only packages must work offline for the default KDE install.
# APT remove uses the local dpkg status database and does not need fresh lists.
package_content, update_db_replacements = re.subn(r"(?m)^update_db:\s*true\s*$", "update_db: false", package_content)
if update_db_replacements > 1:
    raise SystemExit("ERRO: packages.conf contém mais de uma definição update_db.")
if update_db_replacements == 0 and not re.search(r"(?m)^update_db:\s*false\s*$", package_content):
    package_content = package_content.replace("backend: apt", "backend: apt\nupdate_db: false", 1)
skip_internet_matches = re.findall(r"(?m)^skip_if_no_internet:\s*(?:true|false)\s*$", package_content)
if len(skip_internet_matches) > 1:
    raise SystemExit("ERRO: packages.conf contém mais de uma definição skip_if_no_internet.")
package_content = re.sub(
    r"(?m)^skip_if_no_internet:\s*(?:true|false)\s*$",
    "skip_if_no_internet: false",
    package_content,
)
if not skip_internet_matches:
    package_content = package_content.replace(
        "backend: apt",
        "backend: apt\nskip_if_no_internet: false",
        1,
    )
remove_operations = list(re.finditer(r"(?m)^(\s*)-\s*(remove|try_remove):\s*$", package_content))
if len(remove_operations) != 1:
    raise SystemExit("ERRO: packages.conf deve conter exatamente uma operação de remoção Live.")
remove_match = remove_operations[0]
if remove_match.group(2) == "remove":
    line_start = package_content.rfind("\n", 0, remove_match.start()) + 1
    line_end = package_content.find("\n", remove_match.end())
    if line_end < 0:
        line_end = len(package_content)
    package_content = package_content[:line_start] + remove_match.group(1) + "- try_remove:" + package_content[line_end:]
remove_match = re.search(r"(?m)^(\s*)-\s*try_remove:\s*$", package_content)
if not remove_match:
    raise SystemExit("ERRO: não foi possível ativar try_remove no packages.conf.")
remove_indent = remove_match.group(1) + "    "
for package in ("squashfs-tools",):
    package_pattern = rf"(?m)^\s*-\s*['\"]?{re.escape(package)}['\"]?\s*$"
    if not re.search(package_pattern, package_content):
        package_content = package_content[:remove_match.end()] + "\n" + remove_indent + f"- '{package}'\n" + package_content[remove_match.end():]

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
for module_config in brasil-profile.conf prepare-target.conf cleanup-target.conf unpackfs-profiles.conf; do
    [[ -s "$CONFIG_DIR/$module_config" && ! -L "$CONFIG_DIR/$module_config" ]] || {
        echo "ERRO: configuração ausente ou inválida: $CONFIG_DIR/$module_config" >&2
        exit 1
    }
done
install -m 0644 "$CONFIG_DIR/brasil-profile.conf" "$MODULES_DIR/brasil-profile.conf"
install -m 0644 "$CONFIG_DIR/prepare-target.conf" "$MODULES_DIR/prepare-target.conf"
install -m 0644 "$CONFIG_DIR/cleanup-target.conf" "$MODULES_DIR/cleanup-target.conf"
install -m 0644 "$CONFIG_DIR/unpackfs-profiles.conf" "$MODULES_DIR/unpackfs.conf"
install -m 0644 "$CONFIG_DIR/kde-profile.svg" "$ROOTFS/usr/share/pixmaps/brasil-linux/kde-profile.svg"
install -m 0644 "$CONFIG_DIR/xfce-profile.svg" "$ROOTFS/usr/share/pixmaps/brasil-linux/xfce-profile.svg"

[[ -s "$MODULES_DIR/unpackfs.conf" && -s "$MODULES_DIR/brasil-profile.conf" ]] || {
    echo "ERRO: as configurações de perfil e unpackfs não foram instaladas." >&2
    exit 1
}
grep -Fq 'packagechooser@brasil-profile' "$SETTINGS"
grep -Fq 'shellprocess@prepare-target' "$SETTINGS"
grep -Fq 'shellprocess@cleanup-target' "$SETTINGS"
grep -Fq '  - unpackfs' "$SETTINGS"
grep -Fq '  - packages' "$SETTINGS"
grep -Fq 'try_remove:' "$PACKAGES_CONFIG"
grep -Fq "'squashfs-tools'" "$PACKAGES_CONFIG"

echo "Calamares configurado: KDE Live offline; Xfce por SquashFS pré-construído autenticado e limpeza após unpackfs."
