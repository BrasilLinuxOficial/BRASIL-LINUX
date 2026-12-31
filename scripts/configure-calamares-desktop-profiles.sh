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

for module in shellprocess unpackfs packages; do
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
close = modules_search_value.find("]")
trailing = modules_search_value[close + 1 :].strip()
if trailing and not trailing.startswith("#"):
    raise SystemExit("ERRO: conteúdo inesperado após a lista modules-search do Calamares.")
entries = {
    entry.strip().strip(chr(34) + chr(39))
    for entry in modules_search_value[1:close].split(",")
    if entry.strip()
}
if "local" not in entries:
    raise SystemExit(
        "ERRO: modules-search do Calamares deve preservar a entrada local."
    )

# The graphical desktop is fixed: the user is not asked to choose an environment.
if re.search(r"(?m)^\s*-\s*packagechooser@brasil-profile\s*$", content):
    content = re.sub(
        r"(?m)^\s*-\s*packagechooser@brasil-profile\s*\n", "", content
    )
instances = """instances:
  - id: prepare-target
    module: shellprocess
    config: prepare-target.conf
  - id: cleanup-target
    module: shellprocess
    config: cleanup-target.conf
  - id: configure-security-updates
    module: shellprocess
    config: security-updates.conf
"""
if re.search(r"(?m)^instances:\s*$", content):
    existing = re.search(r"(?ms)^instances:\s*\n.*?(?=^[^ \t#]|\Z)", content)
    instance_ids = ("prepare-target", "cleanup-target", "configure-security-updates")
    if not existing or any(content.count(f"id: {item}") > 1 for item in instance_ids):
        raise SystemExit("ERRO: seção instances do Calamares duplicada ou malformada.")
    for item in instance_ids:
        if f"id: {item}" not in existing.group(0):
            content = content.replace(
                existing.group(0), existing.group(0).rstrip() + f"\n  - id: {item}\n    module: shellprocess\n    config: {item}.conf\n",
                1,
            )
else:
    content = content.replace(modules_search_line, modules_search_line + "\n" + instances, 1)

# Remove the obsolete desktop chooser from the visible pages, preserving the
# normal Debian sequence and all unrelated steps.
content = re.sub(
    r"(?m)^\s*-\s*packagechooser@brasil-profile\s*\n", "", content
)

prepare_step = "  - shellprocess@prepare-target\n"
cleanup_step = "  - shellprocess@cleanup-target\n"
if content.count(prepare_step) == 0:
    if content.count("  - mount\n  - unpackfs\n") != 1:
        raise SystemExit("ERRO: sequência exec não contém mount/unpackfs adjacentes.")
    content = content.replace(
        "  - mount\n  - unpackfs\n",
        "  - mount\n" + prepare_step + "  - unpackfs\n",
        1,
    )
elif content.count(prepare_step) != 1:
    raise SystemExit("ERRO: etapa prepare-target duplicada.")

if content.count(cleanup_step) == 0:
    if content.count("  - unpackfs\n") != 1:
        raise SystemExit("ERRO: unpackfs deve aparecer exatamente uma vez.")
    content = content.replace("  - unpackfs\n", "  - unpackfs\n" + cleanup_step, 1)
elif content.count(cleanup_step) != 1:
    raise SystemExit("ERRO: etapa cleanup-target duplicada.")

security_step = "  - shellprocess@configure-security-updates\n"
if content.count(security_step) == 0:
    if content.count(cleanup_step) != 1:
        raise SystemExit("ERRO: configure-security-updates precisa suceder cleanup-target.")
    content = content.replace(cleanup_step, cleanup_step + security_step, 1)
elif content.count(security_step) != 1:
    raise SystemExit("ERRO: etapa configure-security-updates duplicada.")

# packages must execute after bootloader and before umount so that only the
# Live-only installer/runtime packages are removed from the installed system.
if content.count("  - packages\n") > 1:
    raise SystemExit("ERRO: módulo packages aparece mais de uma vez.")
content = content.replace("  - packages\n", "")
if content.count("  - bootloader\n") != 1 or content.count("  - umount\n") != 1:
    raise SystemExit("ERRO: sequência exec sem bootloader/umount únicos.")
content = content.replace("  - umount\n", "  - packages\n  - umount\n", 1)
ordered = [
    prepare_step,
    "  - unpackfs\n",
    cleanup_step,
    security_step,
    "  - bootloader\n",
    "  - packages\n",
    "  - umount\n",
]
positions = [content.find(item) for item in ordered]
if any(position < 0 for position in positions) or positions != sorted(positions):
    raise SystemExit(
        "ERRO: ordem Calamares incorreta; configure-security-updates deve ocorrer após unpackfs e antes do bootloader."
    )
for item in ("prepare-target", "cleanup-target", "configure-security-updates"):
    if content.count(f"id: {item}") != 1:
        raise SystemExit(f"ERRO: instância Calamares duplicada ou ausente: {item}")

package_content = packages_config.read_text(encoding="utf-8")
if not re.search(r"(?m)^backend:\s*apt\s*$", package_content):
    raise SystemExit("ERRO: packages.conf não utiliza o backend APT oficial.")

# No package lists are refreshed during installation: the local SquashFS is
# self-contained, and the packages module only removes the Live installer.
package_content, updates = re.subn(
    r"(?m)^update_db:\s*true\s*$", "update_db: false", package_content
)
if updates > 1:
    raise SystemExit("ERRO: packages.conf contém mais de uma definição update_db.")
if updates == 0 and not re.search(r"(?m)^update_db:\s*false\s*$", package_content):
    package_content = package_content.replace("backend: apt", "backend: apt\nupdate_db: false", 1)

skip = re.findall(r"(?m)^skip_if_no_internet:\s*(?:true|false)\s*$", package_content)
if len(skip) > 1:
    raise SystemExit("ERRO: packages.conf contém mais de uma definição skip_if_no_internet.")
package_content = re.sub(
    r"(?m)^skip_if_no_internet:\s*(?:true|false)\s*$",
    "skip_if_no_internet: false",
    package_content,
)
if not skip:
    package_content = package_content.replace(
        "backend: apt", "backend: apt\nskip_if_no_internet: false", 1
    )

operations = list(
    re.finditer(r"(?m)^([ \t]*)-\s*(remove|try_remove):\s*$", package_content)
)
if len(operations) != 1:
    raise SystemExit("ERRO: packages.conf deve conter exatamente uma operação de remoção Live.")
operation = operations[0]
if operation.group(2) == "remove":
    start = package_content.rfind("\n", 0, operation.start()) + 1
    end = package_content.find("\n", operation.end())
    if end < 0:
        end = len(package_content)
    package_content = (
        package_content[:start]
        + operation.group(1)
        + "- try_remove:"
        + package_content[end:]
    )
match = re.search(r"(?m)^([ \t]*)-\s*try_remove:\s*$", package_content)
if not match:
    raise SystemExit("ERRO: não foi possível ativar try_remove no packages.conf.")
indent = match.group(1) + "    "
live_only = (
    "live-boot",
    "live-config",
    "live-config-systemd",
    "calamares",
    "calamares-settings-debian",
    "squashfs-tools",
)
for package in live_only:
    pattern = rf"(?m)^\s*-\s*['\"]?{re.escape(package)}['\"]?\s*$"
    if not re.search(pattern, package_content):
        package_content = (
            package_content[: match.end()]
            + "\n"
            + indent
            + f"- '{package}'\n"
            + package_content[match.end() :]
        )
        match = re.search(r"(?m)^([ \t]*)-\s*try_remove:\s*$", package_content)
        indent = match.group(1) + "    "

package_mode = packages_config.stat().st_mode & 0o777
with tempfile.NamedTemporaryFile(
    mode="w", encoding="utf-8", dir=packages_config.parent,
    prefix=".packages.conf.", delete=False
) as temporary:
    temporary.write(package_content)
    package_temp = Path(temporary.name)
os.chmod(package_temp, package_mode)
os.replace(package_temp, packages_config)

settings_mode = settings.stat().st_mode & 0o777
with tempfile.NamedTemporaryFile(
    mode="w", encoding="utf-8", dir=settings.parent,
    prefix=".settings.conf.", delete=False
) as temporary:
    temporary.write(content)
    settings_temp = Path(temporary.name)
os.chmod(settings_temp, settings_mode)
os.replace(settings_temp, settings)
PY

install -d -m 0755 "$MODULES_DIR"
for file in prepare-target.conf cleanup-target.conf security-updates.conf unpackfs-profiles.conf; do
    [[ -s "$CONFIG_DIR/$file" && ! -L "$CONFIG_DIR/$file" ]] || {
        echo "ERRO: configuração ausente ou inválida: $CONFIG_DIR/$file" >&2
        exit 1
    }
done
install -m 0644 "$CONFIG_DIR/prepare-target.conf" "$MODULES_DIR/prepare-target.conf"
install -m 0644 "$CONFIG_DIR/cleanup-target.conf" "$MODULES_DIR/cleanup-target.conf"
install -m 0644 "$CONFIG_DIR/security-updates.conf" "$MODULES_DIR/security-updates.conf"
install -m 0644 "$CONFIG_DIR/unpackfs-profiles.conf" "$MODULES_DIR/unpackfs.conf"

[[ -s "$MODULES_DIR/unpackfs.conf" && -s "$MODULES_DIR/prepare-target.conf" && -s "$MODULES_DIR/cleanup-target.conf" && -s "$MODULES_DIR/security-updates.conf" ]] || {
    echo "ERRO: configurações locais XFCE do Calamares não foram instaladas." >&2
    exit 1
}
if grep -Eq 'packagechooser|brasil-profile|KDE Plasma|brasil-xfce-rootfs|apt-get|curl' "$SETTINGS" "$MODULES_DIR/prepare-target.conf" "$MODULES_DIR/cleanup-target.conf" "$MODULES_DIR/security-updates.conf" "$MODULES_DIR/unpackfs.conf"; then
    echo "ERRO: a configuração Calamares ainda contém seleção de desktop, download ou dependência da antiga imagem Xfce." >&2
    exit 1
fi
grep -Fq 'shellprocess@prepare-target' "$SETTINGS"
grep -Fq 'shellprocess@cleanup-target' "$SETTINGS"
grep -Fq 'shellprocess@configure-security-updates' "$SETTINGS"
grep -Fq '  - unpackfs' "$SETTINGS"
grep -Fq '  - packages' "$SETTINGS"
grep -Fq 'update_db: false' "$PACKAGES_CONFIG"
grep -Fq 'try_remove:' "$PACKAGES_CONFIG"
for package in live-boot live-config calamares calamares-settings-debian squashfs-tools; do
    grep -Eq "^[[:space:]]*-[[:space:]]*'?${package}'?[[:space:]]*$" "$PACKAGES_CONFIG" || {
        echo "ERRO: pacote exclusivo do Live não está listado para remoção opcional: $package." >&2
        exit 1
    }
done

echo "Calamares configurado: XFCE único, SquashFS local offline e política Debian Security aplicada somente ao destino instalado."
